import logging
import select
import socket
import threading

LOGGER = logging.getLogger(__name__)
SRT_HANDSHAKE_INDUCTION = 1
SRT_HANDSHAKE_CONCLUSION = 0xFFFFFFFF


def _is_srt_data(data: bytes) -> bool:
    return len(data) > 0 and (data[0] & 0x80) == 0


def _srt_handshake_type(data: bytes) -> int | None:
    if len(data) >= 40 and data[0] == 0x80 and data[1] == 0x00:
        return int.from_bytes(data[36:40], "big")
    return None


class SrtHandshakeLossRelay:
    def __init__(self, destination: tuple[str, int], address: tuple[str, int]) -> None:
        self._destination = destination
        self._socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self._socket.bind(address)
        self._upstream_sockets: dict[tuple[str, int], socket.socket] = {}
        self._client_addresses: dict[socket.socket, tuple[str, int]] = {}
        self._stopped = threading.Event()
        self._thread = threading.Thread(target=self._run, daemon=True)
        self._dropped_induction_clients: set[tuple[str, int]] = set()
        self._dropped_conclusion_clients: set[tuple[str, int]] = set()
        self._saved_induction_replies: dict[tuple[str, int], bytes] = {}
        self._replayed_induction_clients: set[tuple[str, int]] = set()
        self._clients_with_data: set[tuple[str, int]] = set()
        self.client_addresses: set[tuple[str, int]] = set()
        self.dropped_inductions = 0
        self.dropped_conclusions = 0
        self.replayed_inductions = 0
        self.handshakes_after_data = 0

    def __enter__(self) -> "SrtHandshakeLossRelay":
        self._thread.start()
        return self

    def __exit__(self, *_) -> None:
        self._stopped.set()
        self._thread.join()
        for upstream_socket in self._upstream_sockets.values():
            upstream_socket.close()
        self._socket.close()
        LOGGER.debug(
            "SRT handshake relay: %d dropped induction(s), %d dropped conclusion(s), "
            "%d replayed induction(s), %d handshake(s) after data, %d client(s)",
            self.dropped_inductions,
            self.dropped_conclusions,
            self.replayed_inductions,
            self.handshakes_after_data,
            len(self.client_addresses),
        )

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
        self.client_addresses.add(address)
        handshake_type = _srt_handshake_type(data)
        if handshake_type is not None:
            if address in self._clients_with_data:
                self.handshakes_after_data += 1
            elif handshake_type == SRT_HANDSHAKE_INDUCTION and address not in self._dropped_induction_clients:
                self._dropped_induction_clients.add(address)
                self.dropped_inductions += 1
                return
            elif (
                handshake_type == SRT_HANDSHAKE_CONCLUSION and address not in self._dropped_conclusion_clients
            ):
                self._dropped_conclusion_clients.add(address)
                self.dropped_conclusions += 1
                return
        elif _is_srt_data(data):
            self._clients_with_data.add(address)
            if address not in self._replayed_induction_clients and address in self._saved_induction_replies:
                self._replayed_induction_clients.add(address)
                try:
                    self._socket.sendto(self._saved_induction_replies[address], address)
                    self.replayed_inductions += 1
                except OSError:
                    pass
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

    def _receive_from_server(self, upstream_socket: socket.socket) -> None:
        try:
            data = upstream_socket.recv(65535)
        except ConnectionRefusedError:
            return
        address = self._client_addresses[upstream_socket]
        if (
            _srt_handshake_type(data) == SRT_HANDSHAKE_INDUCTION
            and address not in self._saved_induction_replies
        ):
            self._saved_induction_replies[address] = data
        try:
            self._socket.sendto(data, address)
        except OSError:
            return
