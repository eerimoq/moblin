import logging
import select
import socket
import threading

LOGGER = logging.getLogger(__name__)


class UdpRelay:
    def __init__(self, destination: tuple[str, int], address: tuple[str, int]) -> None:
        self._destination = destination
        self._socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self._socket.bind(address)
        self._upstream_sockets: dict[tuple[str, int], socket.socket] = {}
        self._client_addresses: dict[socket.socket, tuple[str, int]] = {}
        self._stopped = threading.Event()
        self._thread = threading.Thread(target=self._run, daemon=True)
        self.forwarded_bytes: dict[str, int] = {}

    def __enter__(self) -> "UdpRelay":
        self._thread.start()
        return self

    def __exit__(self, *_) -> None:
        self._stopped.set()
        self._thread.join()
        for upstream_socket in self._upstream_sockets.values():
            upstream_socket.close()
        self._socket.close()
        LOGGER.debug("Relay: Forwarded bytes per client IP address: %s", self.forwarded_bytes)

    def _run(self) -> None:
        while not self._stopped.is_set():
            readable, _, _ = select.select([self._socket, *self._client_addresses], [], [], 0.1)
            for sock in readable:
                if sock is self._socket:
                    self._receive_from_client()
                else:
                    self._receive_from_server(sock)

    def _receive_from_client(self) -> None:
        data, address = self._socket.recvfrom(65535)
        upstream_socket = self._upstream_sockets.get(address)
        if upstream_socket is None:
            upstream_socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            upstream_socket.connect(self._destination)
            self._upstream_sockets[address] = upstream_socket
            self._client_addresses[upstream_socket] = address
        try:
            upstream_socket.send(data)
        except OSError:
            return
        self.forwarded_bytes[address[0]] = self.forwarded_bytes.get(address[0], 0) + len(data)

    def _receive_from_server(self, upstream_socket: socket.socket) -> None:
        try:
            data = upstream_socket.recv(65535)
        except ConnectionRefusedError:
            return
        try:
            self._socket.sendto(data, self._client_addresses[upstream_socket])
        except OSError:
            return
