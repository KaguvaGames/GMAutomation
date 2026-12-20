"""The connection: a small WebSocket server that only listens on this computer, and that a game connects to.

Who may connect: programs on this computer (no Origin), and web pages that this computer itself serves (localhost). A page
of any other site is refused before a word is said, and so is a Host name that isn't this computer (DNS rebinding).
Whoever passes must then prove that it knows the code of this run; the code itself is never sent.
"""
import base64
import hashlib
import json
import os
import re
import secrets
import socket
import struct
import threading
import time

PORT = 47850
PROTOCOL = 1
LOCAL = ("127.0.0.1", "localhost", "[::1]")
ALPHABET = "0123456789ABCDEFGHJKLMNPQRSTUVWX"
MAX_MESSAGE = 256 * 1024 * 1024
PIECE = 12000


class AutomationError(Exception):
    """Something couldn't be done. The text says why."""


class Refused(AutomationError):
    """The game answered that it can't do this."""


class GameGone(AutomationError):
    """The game isn't connected any more: it was closed, or it stopped with an error."""


def new_code():
    return "".join(secrets.choice(ALPHABET) for _ in range(12))


def clean_code(text):
    return re.sub("[^0-9A-Z]", "", text.upper()).replace("O", "0").replace("I", "1")


def proof(code, who, first, second):
    inner = hashlib.sha1(("%s:%s:%s:%s" % (code, who, first, second)).encode()).hexdigest()
    return hashlib.sha1(("%s:%s" % (code, inner)).encode()).hexdigest()


def is_local_origin(origin):
    m = re.fullmatch(r"https?://(localhost|127\.0\.0\.1|\[::1\])(:\d{1,5})?", origin.strip(), re.I)
    return m is not None


def host_name(host):
    return re.sub(r":\d+$", "", host.strip().lower())


class _Closed(Exception):
    pass


class Link:
    """One game that is connected."""

    def __init__(self, hub, sock, first):
        self.hub, self.sock, self.buffer = hub, sock, first
        self.info = {}
        self.run = ""
        self.closed = False
        self.error = ""                 # the error that stopped the game, when it told one
        self.frame = 0
        self._next = 0
        self._waiting = {}
        self._lock = threading.Lock()
        self._send_lock = threading.Lock()
        self._piece_at = -1e9
        self._pieces = {}

    # -- frames of the WebSocket

    def _read(self, n):
        while len(self.buffer) < n:
            part = self.sock.recv(65536)
            if not part:
                raise _Closed()
            self.buffer += part
        out, self.buffer = self.buffer[:n], self.buffer[n:]
        return out

    def _read_message(self, limit):
        """-> (kind, bytes) with kind 1 text, 2 binary"""
        kind, whole = 0, b""
        while True:
            a, b = self._read(2)
            op, size = a & 15, b & 127
            if size == 126:
                size = struct.unpack(">H", self._read(2))[0]
            elif size == 127:
                size = struct.unpack(">Q", self._read(8))[0]
            if not b & 128 or size + len(whole) > limit or a & 0x70:
                raise _Closed()         # a program that connects must hide its frames with a mask (RFC 6455)
            mask = self._read(4)
            data = self._read(size)
            if size:
                key = (mask * (size // 4 + 1))[:size]
                data = (int.from_bytes(data, "big") ^ int.from_bytes(key, "big")).to_bytes(size, "big")
            if op == 8:
                raise _Closed()
            if op == 9:
                self._send(10, data)
                continue
            if op == 10:
                continue
            if op:
                kind = op
            whole += data
            if a & 128:
                return kind, whole

    def _send(self, op, data):
        n = len(data)
        head = bytes([128 | op]) + (bytes([n]) if n < 126 else b"\x7e" + struct.pack(">H", n) if n < 65536 else b"\x7f" + struct.pack(">Q", n))
        try:
            with self._send_lock:
                self.sock.sendall(head + data)
        except OSError:
            raise _Closed()

    def _send_json(self, value):
        text = json.dumps(value, ensure_ascii=False, separators=(",", ":"))
        while len(text.encode("utf-8", "replace")) > PIECE:
            self._send(1, ("+" + text[:PIECE // 4]).encode("utf-8", "replace"))
            text = text[PIECE // 4:]
        self._send(1, text.encode("utf-8", "replace"))

    # -- the handshake

    def shake(self):
        self.sock.settimeout(5)
        try:
            hello = json.loads(self._read_message(4096)[1].decode())
            if hello.get("t") != "hello" or not isinstance(hello.get("number"), str):
                raise ValueError
            if hello.get("protocol") != PROTOCOL:
                self.hub.note("a game speaks protocol %s, this tool speaks %d: use the same version of GMAutomation for both" % (hello.get("protocol"), PROTOCOL))
                raise ValueError
            self.run = str(hello.get("run", ""))
            code = self.hub.code_of(self.run)
            if not code:
                self.hub.note("a game is waiting, but its code isn't known. Read it in the game's output and give it: --code XXXX-XXXX-XXXX")
                raise ValueError
            mine = secrets.token_hex(16)
            self._send_json({"t": "prove", "number": mine, "proof": proof(code, "tool", hello["number"], mine), "keep": self.hub.keep})
            ready = json.loads(self._read_message(65536)[1].decode())
            if ready.get("t") != "ready" or not secrets.compare_digest(str(ready.get("proof")), proof(code, "game", mine, hello["number"])):
                raise ValueError
            self.info = ready.get("info", {})
            self.sock.settimeout(None)
            return True
        except (_Closed, OSError, ValueError, UnicodeDecodeError, AttributeError):
            return False

    # -- commands and answers

    def loop(self):
        threading.Thread(target=self._beat, daemon=True).start()
        try:
            while True:
                kind, data = self._read_message(MAX_MESSAGE)
                blob = None
                if kind == 2:
                    if len(data) < 12 or data[:2] != b"\x47\x41":
                        raise _Closed()
                    number, index, count = struct.unpack("<HII", data[2:12])
                    self._piece_at = time.monotonic()
                    self._send(1, b'{"t":"got"}')
                    parts = self._pieces.setdefault(number, [])
                    parts.append(data[12:])
                    if index + 1 < count:
                        continue
                    whole = b"".join(self._pieces.pop(number))
                    size = struct.unpack("<I", whole[:4])[0]
                    data, blob = whole[4:4 + size], whole[4 + size:]
                message = json.loads(data.decode("utf-8", "replace"), strict=False)
                if message.get("t") == "error":
                    self.error = str(message.get("text"))
                    if self.info.get("platform") == "html5":
                        break       # the page stays, but its game has stopped
                    continue
                self.frame = message.get("f", self.frame)
                with self._lock:
                    slot = self._waiting.pop(message.get("i"), None)
                if slot:
                    slot[1] = (message, blob)
                    slot[0].set()
        except (_Closed, OSError, ValueError, struct.error, AttributeError):
            pass
        self.close()

    def _beat(self):
        """Tells the game that the tool is still there: not every platform notices a connection that has ended"""
        while not self.closed:
            try:
                self._send(1, b'{"t":"alive"}')
            except _Closed:
                return
            for _ in range(30):
                if self.closed:
                    return
                time.sleep(0.1)

    def close(self):
        if not self.closed:
            self.closed = True
            try:
                self.sock.settimeout(1)
                self._send(1, b'{"t":"bye"}')
                self._send(8, b"")
            except (_Closed, OSError):
                pass
        try:
            self.sock.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass
        self.sock.close()
        with self._lock:
            slots, self._waiting = list(self._waiting.values()), {}
        for s in slots:
            s[0].set()

    def gone(self):
        return GameGone("the game stopped with an error:\n" + self.error if self.error else "the game isn't connected any more")

    def ask(self, command, args, timeout):
        """Gives a command, waits for its answer. -> (answer, bytes or None)"""
        slot = [threading.Event(), None]
        with self._lock:
            if self.closed:
                raise self.gone()
            self._next += 1
            number = self._next
            self._waiting[number] = slot
        try:
            self._send_json({"c": command, "i": number, "a": args})
        except _Closed:
            self.close()
        until = time.monotonic() + timeout
        while not slot[0].wait(max(0.0, until - time.monotonic())) and self._piece_at + timeout > time.monotonic():
            until = self._piece_at + timeout        # a long answer is still arriving
        if not slot[0].is_set():
            with self._lock:
                self._waiting.pop(number, None)
            self.close()            # it hangs: whoever runs tests starts it again
            raise AutomationError("the game didn't answer to \"%s\" in %g s. Is it stopped in a debugger, or is its window hidden?" % (command, timeout))
        if slot[1] is None:
            raise self.gone()
        message, blob = slot[1]
        if "e" in message:
            raise Refused(message["e"])
        return message.get("r"), blob


class Hub:
    """Listens for games. code: the code of the game that was started, or None: then each game's code is looked up."""

    def __init__(self, port=PORT, code=None, host="127.0.0.1", origins=(), keep=False, find_code=None, note=None):
        self.code, self.keep, self.origins, self.lan = clean_code(code) if code else None, keep, tuple(o.rstrip("/").lower() for o in origins), host not in ("127.0.0.1", "localhost")
        self.find_code = find_code
        self.note = note or (lambda text: None)
        self.refused = []
        self._new = threading.Condition()
        self._links = []
        self._shaking = 0
        self._open = True
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        if os.name == "nt":
            self.sock.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)     # nobody else can take the same port
        else:
            self.sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            self.sock.bind((host, port))
        except OSError as e:
            self.sock.close()
            raise AutomationError("port %d of this computer is in use (%s). Is another gmautomation running?" % (port, e.strerror))
        self.sock.listen(16)
        self.port = self.sock.getsockname()[1]
        threading.Thread(target=self._accept, daemon=True).start()

    def code_of(self, run):
        return self.code or (self.find_code(run) if self.find_code else None)

    def _accept(self):
        while self._open:
            try:
                sock, _ = self.sock.accept()
            except OSError:
                return
            if self._shaking > 16:
                sock.close()
                continue
            self._shaking += 1
            threading.Thread(target=self._serve, args=(sock,), daemon=True).start()

    def _refuse(self, sock, status, why):
        self.refused.append(why)
        del self.refused[:-50]
        self.note("refused: " + why)
        try:
            sock.sendall(("HTTP/1.1 %s\r\nContent-Length: 0\r\nConnection: close\r\n\r\n" % status).encode())
        except OSError:
            pass

    def _upgrade(self, sock):
        """Reads the request and answers it. -> what came after it, or None when it was refused"""
        sock.settimeout(5)
        data = b""
        try:
            while b"\r\n\r\n" not in data:
                part = sock.recv(4096)
                if not part or len(data) > 16384:
                    return None
                data += part
        except OSError:
            return None
        head, rest = data.split(b"\r\n\r\n", 1)
        lines = head.decode("latin-1").split("\r\n")
        headers = {}
        for line in lines[1:]:
            name, _, value = line.partition(":")
            name = name.strip().lower()
            if name in headers and name in ("host", "origin"):
                self._refuse(sock, "400 Bad Request", "two %s lines" % name)
                return None
            headers[name] = value.strip()
        key = headers.get("sec-websocket-key")
        if not lines[0].startswith("GET ") or "websocket" not in headers.get("upgrade", "").lower() or not key:
            self._refuse(sock, "400 Bad Request", "not a WebSocket request")
            return None
        if not self.lan and host_name(headers.get("host", "")) not in LOCAL:
            self._refuse(sock, "403 Forbidden", "the host name %s isn't this computer" % headers.get("host", "(none)")[:100])
            return None
        origin = headers.get("origin")
        if origin is not None and not is_local_origin(origin) and origin.rstrip("/").lower() not in self.origins:
            self._refuse(sock, "403 Forbidden", "a web page of %s tried to connect" % origin[:100])
            return None
        accept = base64.b64encode(hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
        answer = "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: %s\r\n" % accept
        if headers.get("sec-websocket-protocol"):
            answer += "Sec-WebSocket-Protocol: %s\r\n" % headers["sec-websocket-protocol"].split(",")[0].strip()
        try:
            sock.sendall((answer + "\r\n").encode())
        except OSError:
            return None
        return rest

    def _serve(self, sock):
        link = None
        try:
            rest = self._upgrade(sock)
            if rest is not None:
                sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
                link = Link(self, sock, rest)
                if not link.shake():
                    link = None
        finally:
            self._shaking -= 1
        if link is None:
            sock.close()
            return
        with self._new:
            self._links.append(link)
            self._new.notify_all()
        link.loop()

    def wait(self, timeout, alive=None):
        """The next game that connects"""
        until = time.monotonic() + timeout
        with self._new:
            while True:
                self._links = [l for l in self._links if not l.closed]
                if self._links:
                    return self._links.pop(0)
                left = until - time.monotonic()
                if left <= 0 or (alive and not alive()):
                    return None
                self._new.wait(min(left, 0.5))

    def close(self):
        self._open = False
        self.sock.close()
        for l in self._links:
            l.close()
