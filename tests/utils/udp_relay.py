import logging
import select
import socket
import threading

LOGGER = logging.getLogger(__name__)
SRTLA_REG1 = 0x9200
SRTLA_REG2 = 0x9201


class UdpRelay:
    def __init__(self, destination: tuple[str, int], address: tuple[str, int]) -> None:
        self._destination = destination
        self._socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self._socket.bind(address)
        self._upstream_sockets: dict[tuple[str, int], socket.socket] = {}
        self._client_addresses: dict[socket.socket, tuple[str, int]] = {}
        self._lock = threading.Lock()
        self._drop_uplink_ip: str | None = None
        self._rebind_requested = threading.Event()
        self._rebind_done = threading.Event()
        self._stopped = threading.Event()
        self._thread = threading.Thread(target=self._run, daemon=True)
        self.client_addresses: set[tuple[str, int]] = set()
        self.forwarded_bytes: dict[str, int] = {}
        self.forwarded_packets: dict[str, int] = {}
        self.dropped_uplink_packets: dict[str, int] = {}
        self.srtla_reg1_count = 0
        self.srtla_reg2_count = 0

    def __enter__(self) -> "UdpRelay":
        self._thread.start()
        return self

    def __exit__(self, *_) -> None:
        self._stopped.set()
        self._thread.join()
        for upstream_socket in self._upstream_sockets.values():
            upstream_socket.close()
        self._socket.close()
        LOGGER.debug(
            "Relay: Forwarded bytes per client IP address: %s, dropped uplink packets: %s",
            self.forwarded_bytes,
            self.dropped_uplink_packets,
        )

    def drop_uplink(self, ip_address: str | None) -> None:
        with self._lock:
            self._drop_uplink_ip = ip_address

    def rebind_upstream(self) -> None:
        self._rebind_done.clear()
        self._rebind_requested.set()
        self._rebind_done.wait(timeout=5)

    def _run(self) -> None:
        while not self._stopped.is_set():
            if self._rebind_requested.is_set():
                self._rebind_upstream_sockets()
                self._rebind_requested.clear()
                self._rebind_done.set()
            readable, _, _ = select.select([self._socket, *self._client_addresses], [], [], 0.05)
            for sock in readable:
                if sock is self._socket:
                    self._receive_from_client()
                else:
                    self._receive_from_server(sock)

    def _rebind_upstream_sockets(self) -> None:
        old_sockets = list(self._upstream_sockets.items())
        self._upstream_sockets.clear()
        self._client_addresses.clear()
        for client_address, old_socket in old_sockets:
            old_socket.close()
            new_socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            new_socket.connect(self._destination)
            self._upstream_sockets[client_address] = new_socket
            self._client_addresses[new_socket] = client_address

    def _receive_from_client(self) -> None:
        data, address = self._socket.recvfrom(65535)
        self.client_addresses.add(address)
        if len(data) >= 2:
            packet_type = int.from_bytes(data[:2], "big")
            if packet_type == SRTLA_REG1:
                self.srtla_reg1_count += 1
            elif packet_type == SRTLA_REG2:
                self.srtla_reg2_count += 1
        with self._lock:
            drop_uplink_ip = self._drop_uplink_ip
        if drop_uplink_ip == address[0]:
            self.dropped_uplink_packets[address[0]] = self.dropped_uplink_packets.get(address[0], 0) + 1
            return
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
        self.forwarded_packets[address[0]] = self.forwarded_packets.get(address[0], 0) + 1

    def _receive_from_server(self, upstream_socket: socket.socket) -> None:
        try:
            data = upstream_socket.recv(65535)
        except ConnectionRefusedError:
            return
        try:
            self._socket.sendto(data, self._client_addresses[upstream_socket])
        except OSError:
            return
