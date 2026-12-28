import logging
import random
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
        self._random = random.Random(0)
        self._loss_percents: dict[str, float] = {}
        self.received_bytes: dict[str, int] = {}
        self.forwarded_bytes: dict[str, int] = {}
        self.dropped: dict[str, int] = {}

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
        LOGGER.debug("Relay: Dropped packets per client IP address: %s", self.dropped)

    def set_loss_percent(self, client_ip_address: str, loss_percent: float) -> None:
        self._loss_percents[client_ip_address] = loss_percent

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
        self.received_bytes[address[0]] = self.received_bytes.get(address[0], 0) + len(data)
        if self._drop(address[0]):
            return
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
        address = self._client_addresses[upstream_socket]
        if self._drop(address[0]):
            return
        try:
            self._socket.sendto(data, address)
        except OSError:
            return

    def _drop(self, client_ip_address: str) -> bool:
        if self._random.random() * 100 < self._loss_percents.get(client_ip_address, 0):
            self.dropped[client_ip_address] = self.dropped.get(client_ip_address, 0) + 1
            return True
        return False
