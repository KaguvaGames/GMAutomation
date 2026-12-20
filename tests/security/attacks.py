"""Attacks on GMAutomation, from both sides. Ends with RESULT=PASS or RESULT=FAIL.

    python tests/security/attacks.py                          the tool alone: foreign web pages, wrong codes, broken messages
    python tests/security/attacks.py --game <built game>      also the game: a program that pretends to be the tool
    python tests/security/attacks.py --release <built game>   a build without the configuration Automation does nothing
"""
import argparse
import base64
import hashlib
import io
import json
import os
import re
import secrets
import socket
import struct
import subprocess
import sys
import threading
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "python"))
from gmautomation import launch as launch_game  # noqa: E402
from gmautomation import wire  # noqa: E402
from gmautomation.mcp import Server  # noqa: E402
launching = sys.modules["gmautomation.launch"]

results = []


def check(name, ok, more=""):
    results.append(bool(ok))
    print("%s %s%s" % ("ok  " if ok else "FAIL", name, "" if ok else "   " + str(more)), flush=True)


# ---- a small client that can do everything wrong

class Client:
    def __init__(self, port, host="127.0.0.1", headers=(), path="/", address="127.0.0.1", raw=None):
        self.s = socket.create_connection((address, port), 5)
        self.s.settimeout(5)
        key = base64.b64encode(os.urandom(16)).decode()
        lines = ["GET %s HTTP/1.1" % path, "Host: %s:%d" % (host, port), "Upgrade: websocket", "Connection: Upgrade", "Sec-WebSocket-Key: " + key, "Sec-WebSocket-Version: 13"] + list(headers)
        self.s.sendall(raw if raw is not None else ("\r\n".join(lines) + "\r\n\r\n").encode())
        data = b""
        try:
            while b"\r\n\r\n" not in data:
                part = self.s.recv(4096)
                if not part:
                    break
                data += part
        except OSError:
            pass
        head, _, self.buffer = data.partition(b"\r\n\r\n")
        self.status = int(head.split()[1]) if head else 0
        self.head = head.decode("latin-1")

    def send(self, text, op=1, mask=True, fin=True):
        data = text.encode() if isinstance(text, str) else text
        n = len(data)
        key = os.urandom(4)
        size = bytes([n | 128 * mask]) if n < 126 else bytes([126 | 128 * mask]) + struct.pack(">H", n) if n < 65536 else bytes([127 | 128 * mask]) + struct.pack(">Q", n)
        body = bytes(b ^ key[i % 4] for i, b in enumerate(data)) if mask else data
        try:
            self.s.sendall(bytes([128 * fin | op]) + size + (key if mask else b"") + body)
        except OSError:
            pass

    def read(self):
        """The next text, or None when the other side has closed"""
        def need(n):
            while len(self.buffer) < n:
                part = self.s.recv(65536)
                if not part:
                    raise OSError
                self.buffer += part
            out, self.buffer = self.buffer[:n], self.buffer[n:]
            return out
        try:
            a, b = need(2)
            n = b & 127
            n = struct.unpack(">H", need(2))[0] if n == 126 else struct.unpack(">Q", need(8))[0] if n == 127 else n
            data = need(n)
            return None if a & 15 == 8 else data.decode("utf-8", "replace")
        except OSError:
            return None

    def close(self):
        self.s.close()


HELLO = json.dumps({"t": "hello", "protocol": 1, "run": "R" * 16, "number": "N" * 20})


def attack_the_tool():
    code = wire.new_code()
    hub = wire.Hub(port=0, code=code)
    port = hub.port
    check("the tool listens on 127.0.0.1", hub.sock.getsockname()[0] == "127.0.0.1")
    others = {a[4][0] for a in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET)} - {"127.0.0.1"}
    reached = []
    for a in others:
        try:
            socket.create_connection((a, port), 1).close()
            reached.append(1)
        except OSError:
            pass
    check("it can't be reached through the addresses of the network (%d tried)" % len(others), not reached)

    def status(**more):
        c = Client(port, **more)
        c.close()
        return c.status
    for o in ("https://evil.example", "http://localhost.evil.example", "http://127.0.0.1.evil.example", "null", "file://", "http://evil.example#http://localhost", "http://localhost@evil.example", "chrome-extension://abcdef",
              "http://[::1].evil.example", "http://localhost:80:80", "", "http://127.0.0.2", "https://localhost/evil"):
        check("a page of %r is refused" % o, status(headers=["Origin: " + o]) == 403, status(headers=["Origin: " + o]))
    for o in ("http://localhost:8080", "http://127.0.0.1:51011", "https://localhost"):
        check("a page of %s may connect" % o, status(headers=["Origin: " + o]) == 101)
    for h in ("evil.example", "127.0.0.1.evil.example", "192.0.2.7", "0.0.0.0"):
        check("the host name %s is refused (DNS rebinding)" % h, status(host=h) == 403)
    check("two Origin lines are refused", status(headers=["Origin: http://localhost", "Origin: https://evil.example"]) == 400)
    c = Client(port, raw=b"POST / HTTP/1.1\r\nHost: 127.0.0.1\r\nOrigin: https://evil.example\r\nContent-Type: text/plain\r\nContent-Length: 9\r\n\r\n{\"c\":\"q\"}")
    check("a form of a web page gets nothing", c.status == 400 and "Access-Control" not in c.head, c.head)
    c = Client(port, raw=b"OPTIONS / HTTP/1.1\r\nHost: 127.0.0.1\r\nOrigin: https://evil.example\r\nAccess-Control-Request-Method: GET\r\n\r\n")
    check("no permission for other sites (CORS)", "access-control" not in c.head.lower() and c.status != 200, c.head)
    began = time.monotonic()
    c = Client(port, raw=b"GET / HTTP/1.1\r\nX: " + b"a" * 40000)
    check("a request without an end is cut off", c.status == 0 and time.monotonic() - began < 6)

    c = Client(port)
    c.send(HELLO)
    m = json.loads(c.read())
    check("the tool proves itself and doesn't send the code", m["t"] == "prove" and code not in json.dumps(m) and m["proof"] == wire.proof(code, "tool", "N" * 20, m["number"]))
    c.send(json.dumps({"t": "ready", "proof": wire.proof("0" * 12, "game", m["number"], "N" * 20), "info": {}}))
    check("a game without the code is closed", c.read() is None)
    c = Client(port)
    c.send(HELLO)
    m = json.loads(c.read())
    c.send(json.dumps({"t": "ready", "proof": m["proof"], "info": {}}))
    check("the tool's own proof sent back is refused", c.read() is None)
    for name, text, more in (("nothing that is JSON", "{broken", {}), ("a list", "[1]", {}), ("another protocol", HELLO.replace("1,", "9,", 1), {}), ("60 KB before the handshake", "x" * 60000, {}), ("a frame without a mask", HELLO, {"mask": False}),
                             ("a number instead of a text", json.dumps({"t": "hello", "protocol": 1, "run": 1, "number": 5}), {}), ("bytes that aren't UTF-8", b"\xff\xfe\xfd", {})):
        c = Client(port)
        c.send(text, **more)
        check(name + " is closed", c.read() is None)
    check("no game was let in", hub.wait(0.1) is None)
    many = [socket.create_connection(("127.0.0.1", port)) for _ in range(60)]
    time.sleep(0.3)
    check("60 silent connections don't make 60 threads", threading.active_count() < 30, threading.active_count())
    for m in many:
        m.close()
    time.sleep(6)
    # the right one
    c = Client(port)
    c.send(HELLO)
    m = json.loads(c.read())
    c.send(json.dumps({"t": "ready", "proof": wire.proof(code, "game", m["number"], "N" * 20), "info": {"game": "x"}}))
    link = hub.wait(5)
    check("the right game is let in afterwards", link is not None and link.info == {"game": "x"})
    c.send(b"\x47\x41" + struct.pack("<HII", 1, 0, 1) + b"\xff\xff\xff\xff", op=2)
    time.sleep(0.3)
    check("a broken picture ends the connection, not the tool", link.closed)
    try:
        link.ask("status", {}, 2)
        check("then every command says so", False)
    except wire.GameGone:
        check("then every command says so", True)
    try:
        second = wire.Hub(port=port)
        check("another program can't take the same port", False)
        second.close()
    except wire.AutomationError:
        check("another program can't take the same port", True)
    hub.close()


def attack_mcp():
    started = []

    def start():
        started.append(1)
        raise wire.AutomationError("not in this test")
    lines = [{"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18"}}, {"jsonrpc": "2.0", "method": "notifications/initialized"}, {"jsonrpc": "2.0", "id": 2, "method": "tools/list"},
             {"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": {"name": "start_game", "arguments": {"game": "C:\\Windows\\System32\\calc.exe"}}},
             {"jsonrpc": "2.0", "id": 4, "method": "tools/call", "params": {"name": "set", "arguments": {"path": "global.x", "value": 1}}},
             {"jsonrpc": "2.0", "id": 5, "method": "tools/call", "params": {"name": "look", "arguments": {}}}, {"jsonrpc": "2.0", "id": 6, "method": "resources/list"}]
    for read_only in (False, True):
        out = io.BytesIO()
        keep = sys.stdout
        Server(start, read_only).serve(io.BytesIO(b"\n".join(json.dumps(m).encode() for m in lines) + b"\n{broken\n[]\n"), out)
        sys.stdout = keep
        got = [json.loads(m) for m in out.getvalue().splitlines()]
        names = {t["name"] for t in got[1]["result"]["tools"]}
        check("MCP read_only=%s: one answer for each question" % read_only, [m["id"] for m in got] == [1, 2, 3, 4, 5, 6, None, None], got)
        check("the assistant can't choose another program", got[2]["result"]["isError"] and not started, got[2])
        if read_only:
            check("read-only has no tool that changes", not names & {"tap", "drag", "press", "set", "call", "time"} and "error" in got[3], names)
        else:
            check("without a game the tools say so", got[4]["result"]["isError"] and "start_game" in got[4]["result"]["content"][0]["text"])
        check("no tool runs code or opens files", not any(re.search("exec|eval|file|shell|code", n) for n in names))


# ---- a program that pretends to be the tool, against the game

class FalseTool(wire.Link):
    """Every time the game connects, the next attack. After the last one the right handshake"""
    plan = []
    said = []

    def shake(self):
        if not FalseTool.plan:
            return super().shake()
        name, attack = FalseTool.plan.pop(0)
        self.sock.settimeout(12)
        texts = []
        try:
            texts.append(self._read_message(65536)[1].decode())
            attack(self, json.loads(texts[0]))
            while True:
                texts.append(self._read_message(1 << 20)[1].decode("utf-8", "replace"))
        except socket.timeout:
            FalseTool.said.append((name, texts, False))
        except (wire._Closed, OSError):
            FalseTool.said.append((name, texts, True))
        return False


def prove(link, hello, code, number=None, **more):
    number = number or secrets.token_hex(16)
    link._send_json(dict({"t": "prove", "number": number, "proof": wire.proof(code, "tool", hello["number"], number)}, **more))


def attack_the_game(where, args=(), device=None):
    old = {}

    def remember(link, hello):
        number = secrets.token_hex(16)
        old.update(number=number, proof=wire.proof(link.hub.code, "tool", hello["number"], number))

    right = lambda link: link.hub.code or link.hub.code_of(link.run)
    FalseTool.plan = [
        ("a command before the proof", lambda l, h: (remember(l, h) if l.hub.code else None, l._send_json({"c": "globals", "i": 1, "a": {}}))),
        ("text that isn't JSON", lambda l, h: l._send(1, b"{broken")),
        ("a list", lambda l, h: l._send(1, b"[1,2]")),
        ("nothing in it", lambda l, h: l._send(1, b"{}")),
        ("90 KB before the proof", lambda l, h: l._send(1, b"x" * 90000)),
        ("a wrong code", lambda l, h: prove(l, h, "0" * 12)),
        ("a proof heard in another connection", lambda l, h: l._send_json({"t": "prove", "number": old.get("number", "1" * 20), "proof": old.get("proof", "")})),
        ("no number", lambda l, h: l._send_json({"t": "prove", "number": "", "proof": hashlib.sha1(b"").hexdigest()})),
    ]
    link_class, wire.Link = wire.Link, FalseTool
    try:
        game = launch_game(where, args=list(args), timeout=180, device=device)
    finally:
        wire.Link = link_class
    for name, texts, closed in FalseTool.said:
        check("the game closes: " + name, closed)
        hello = json.loads(texts[0])
        check("   and had only said hello", len(texts) == 1 and set(hello) == {"t", "protocol", "run", "number"}, texts)
    check("every attack was made", len(FalseTool.said) == 8, len(FalseTool.said))
    numbers = {json.loads(t[0])["number"] for _, t, _ in FalseTool.said}
    check("every connection has a new number", len(numbers) == len(FalseTool.said))
    check("then the right tool is let in", game.status()["room"] == "rm_menu")

    if game.info["platform"] in ("windows", "linux") and game.process.process:
        pid = game.process.process.pid
        out = subprocess.run(["netstat", "-ano"] if os.name == "nt" else ["ss", "-ltnp"], stdout=subprocess.PIPE).stdout.decode("utf-8", "replace")
        mine = [l for l in out.splitlines() if ("LISTEN" in l and (l.split()[-1] == str(pid) if os.name == "nt" else "pid=%d," % pid in l))]
        check("the game itself listens on no port", not mine, mine)

    g = game.link
    for name, text in (("execute_string", {"c": "execute_string", "i": 901, "a": {"code": "game_end()"}}), ("a name as long as 100000 letters", {"c": "x" * 8000, "i": 902, "a": {}})):
        g._send_json(text)
    for name, args in (("get", {"object": "obj_app", "path": "a" * 400}), ("call", {"function": "game_end"}), ("set", {"scope": "global", "path": "__gma", "value": "1"}), ("set", {"scope": "global", "path": "room_goto", "value": "1"}),
                       ("room", {"room": "obj_app"}), ("tap", {"x": "abc", "y": {}}), ("type", {"text": "x" * 5001}), ("step", {"count": "many"})):
        try:
            r = g.ask(name, args, 10)[0]
            check("refused: %s %s" % (name, str(args)[:40]), name == "set" and args["path"] == "room_goto", r)      # only makes a variable of that name
        except wire.Refused:
            check("refused: %s %s" % (name, str(args)[:40]), True)
    for i in range(3000):
        g._send_json({"c": "status", "i": 10000 + i, "a": {}})
    # Linux reads so many slowly: 33 s in a virtual machine, and none was lost
    check("3000 commands at once: still there", g.ask("status", {}, 150)[0]["room"] == "rm_menu")
    try:
        for _ in range(800):
            g._send(1, b"+" + b"y" * 12000)
        game.status()
        check("a message without an end (9 MB) is cut off", False)
    except wire.AutomationError:
        check("a message without an end (9 MB) is cut off", True)
    except wire._Closed:
        check("a message without an end (9 MB) is cut off", True)
    began = time.monotonic()
    link = game.hub.wait(60)
    room = link.ask("status", {}, 30)[0]["room"] if link else "no connection"
    check("and the game connects again and lives", room == "rm_menu", "%s after %.1f s" % (room, time.monotonic() - began))
    if link:
        game.link = link
    game.close()


def release_does_nothing(where):
    hub = wire.Hub(port=wire.PORT, code="0" * 12)
    files = len(launching.run_files())
    env = dict(os.environ, GMAUTOMATION="000000000000@%d" % wire.PORT)
    p = subprocess.Popen([os.path.abspath(where)], cwd=os.path.dirname(os.path.abspath(where)), env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    link = hub.wait(12)
    check("a build without the configuration never connects, though it is told to", link is None and p.poll() is None, p.poll())
    check("and writes no file with a code", len(launching.run_files()) == files)
    p.kill()
    p.wait()
    hub.close()


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("--game")
    a.add_argument("--args", default="", help="what the game gets on its command line")
    a.add_argument("--device", help="which one, of adb or simctl")
    a.add_argument("--release")
    a.add_argument("--not-the-tool", action="store_true")
    a = a.parse_args()
    try:
        if not a.not_the_tool:
            attack_the_tool()
            attack_mcp()
        if a.game:
            attack_the_game(a.game, a.args.split(), a.device)
        if a.release:
            release_does_nothing(a.release)
    except Exception as e:
        import traceback
        traceback.print_exc(file=sys.stdout)
        check("no surprise", False, e)
    print("%d ok, %d failed\nRESULT=%s" % (sum(results), len(results) - sum(results), "PASS" if all(results) else "FAIL"))
    sys.exit(0 if all(results) else 1)
