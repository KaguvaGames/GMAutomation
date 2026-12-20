"""Checks the command line, the recorder and the MCP server with the real sample game:
    python tests/tools/check_tools.py --game <game> [--args "..."] [--device ID] [--out folder]
A game is started for each part. Pictures and recordings are kept in the folder of --out."""
import argparse
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PYTHON = os.path.join(HERE, "..", "..", "python")
sys.path.insert(0, PYTHON)
from gmautomation import Failed, launch  # noqa: E402

bad = good = 0


def ok(what, right, more=""):
    global bad, good
    good, bad = good + bool(right), bad + (not right)
    print(("ok   " if right else "FAIL ") + what + ("" if right else "  " + str(more)[:600]), flush=True)


def recorder(a):
    walk = os.path.join(a.out, "walk.recording.json")
    with launch(a.game, a.args.split(), device=a.device, timeout=120) as g:
        g.wait(frames=5)
        g.screenshot(os.path.join(a.out, "menu.png"))
        g.tap("play")
        g.expect_room("rm_game")
        g.wait(frames=60)
        g.screenshot(os.path.join(a.out, "game.png"))
        g.record(seed=7, room="rm_game")
        g.hold("right", frames=40)
        g.hold("down", "left", frames=30)
        g.tap(x=900, y=400, hold=45)
        g.hold("up", frames=30)
        g.wait(frames=40)
        rec = g.record_stop(walk)
        ok("a recording has steps and checks", len(rec["steps"]) > 6 and len(rec["checks"]) > 2, rec["frames"])
        g.release()
        for speed in (1, 4):
            r = g.replay(walk, speed=speed)
            ok("replay at speed %d is the same" % speed, r["compared"] == len(rec["checks"]), r)
        rec["steps"] = [s for s in rec["steps"] if s[1][0] != "k"]
        try:
            g.replay(rec, speed=4)
            ok("a replay that goes another way is noticed", False)
        except Failed as e:
            ok("a replay that goes another way is noticed", True)
            print("     " + str(e).replace("\n", " ")[:300])
        g.release()
        g.go_to("rm_result")
        g.wait(frames=5)
        g.screenshot(os.path.join(a.out, "result.png"))
        g.go_to("rm_lab")
        g.wait(frames=5)
        g.screenshot(os.path.join(a.out, "lab.png"))


def tool(a, *words, **more):
    env = dict(os.environ, PYTHONPATH=PYTHON, PYTHONIOENCODING="utf-8")
    p = subprocess.run([sys.executable, "-c", "import sys; sys.path.insert(0, %r); from gmautomation.__main__ import main; sys.exit(main(sys.argv[1:]))" % PYTHON] + list(words),
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env, timeout=300, stdin=subprocess.DEVNULL)
    return p.returncode, p.stdout.decode("utf-8", "replace").strip(), p.stderr.decode("utf-8", "replace").strip()


def start_options(a):
    return ["--game", a.game] + (["--args=" + a.args] if a.args else []) + (["--device", a.device] if a.device else [])


def command_line(a):
    """The game is started by itself, as a person would; each command connects anew"""
    words = a.by_hand.split("|")
    p = subprocess.Popen(words, cwd=os.path.dirname(words[0]) or None, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        for what, words, right in (
                ("look", ["look"], lambda c, o: json.loads(o)["room"] == "rm_menu" and "play" in json.loads(o)["things"]),
                ("waiting", ["waiting"], lambda c, o: "code" in o),
                ("get", ["get", "global.player"], lambda c, o: "coins" in json.loads(o)),
                ("set", ["set", "global.player.coins", "5"], lambda c, o: c == 0),
                ("get again", ["get", "global.player.coins"], lambda c, o: json.loads(o) == 5),
                ("tap", ["tap", "play"], lambda c, o: c == 0),
                ("ask", ["ask", "wait", "for=room", "room=rm_game", "timeout=3000"], lambda c, o: c == 0),
                ("key", ["key", "right"], lambda c, o: c == 0),
                ("call", ["call"], lambda c, o: c == 0),
                ("shot", ["shot", os.path.join(a.out, "cli.png")], lambda c, o: c == 0 and os.path.getsize(os.path.join(a.out, "cli.png")) > 1000),
                ("log", ["log"], lambda c, o: c == 0),
                ("a wrong path says so", ["get", "obj_hero.nothing"], lambda c, o: c == 2 and not o)):
            r = tool(a, *words)
            try:
                fine = right(r[0], r[1])
            except (ValueError, OSError):
                fine = False
            ok("command line: " + what, fine, r)
    finally:
        p.terminate()
        p.wait(10)


def record_and_replay(a):
    f = os.path.join(a.out, "idle.recording.json")
    r = tool(a, "record", f, "--room", "rm_game", "--seconds", "4", *start_options(a))
    ok("command line: record", r[0] == 0 and "frames" in r[1], r)
    r = tool(a, "replay", f, "--speed", "4", *start_options(a))
    ok("command line: replay", r[0] == 0 and "the same" in r[1], r)


def assistant(a, read_only=False):
    p = subprocess.Popen([sys.executable, "-c", "import sys; sys.path.insert(0, %r); from gmautomation.__main__ import main; main(sys.argv[1:])" % PYTHON, "mcp"] + start_options(a) + (["--read-only"] if read_only else []),
                         stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    number = [0]

    def ask(method, **params):
        number[0] += 1
        p.stdin.write((json.dumps({"jsonrpc": "2.0", "id": number[0], "method": method, "params": params}) + "\n").encode())
        p.stdin.flush()
        return json.loads(p.stdout.readline())

    def use(tool_name, **args):
        r = ask("tools/call", name=tool_name, arguments=args)
        r = r.get("result") or {"isError": True, "content": [{"type": "text", "text": r["error"]["message"]}]}
        return bool(r.get("isError")), "\n".join(c.get("text", "<picture>") for c in r["content"])

    ok("MCP: initialize", ask("initialize", protocolVersion="2025-06-18", capabilities={}, clientInfo={"name": "t", "version": "1"})["result"]["serverInfo"]["name"] == "gmautomation")
    p.stdin.write(b'{"jsonrpc":"2.0","method":"notifications/initialized"}\n')
    p.stdin.flush()
    names = [t["name"] for t in ask("tools/list")["result"]["tools"]]
    if read_only:
        ok("MCP: --read-only has no tool that changes", not {"tap", "set", "press", "call", "time", "drag"} & set(names), names)
        ok("MCP: --read-only refuses tap", use("tap", name="play")[0])
    else:
        r = use("look")
        ok("MCP: without a game it says what to do", r[0] and "start_game" in r[1], r)
        x = 0
        for name, args, right in (
                ("start_game", {}, lambda e, t: not e and "rm_menu" in t), ("look", {"picture": True}, lambda e, t: not e and "<picture>" in t and "PLAY" in t),
                ("tap", {"name": "play"}, lambda e, t: not e), ("wait", {"room": "rm_game"}, lambda e, t: not e),
                ("time", {"do": "pause"}, lambda e, t: not e), ("instances", {"object": "obj_coin"}, lambda e, t: not e and "obj_coin" in t),
                ("time", {"do": "step", "value": 5}, lambda e, t: not e), ("time", {"do": "resume"}, lambda e, t: not e),
                ("press", {"keys": ["right"], "frames": 20}, lambda e, t: not e), ("get", {"path": "obj_hero.x"}, lambda e, t: float(t) > 0),
                ("drag", {"x": 300, "y": 300, "to": {"x": 500, "y": 400}}, lambda e, t: not e),
                ("set", {"path": "obj_game.hearts", "value": 2}, lambda e, t: not e), ("wait", {"path": "obj_game.hearts", "op": "<=", "value": 2}, lambda e, t: not e),
                ("call", {}, lambda e, t: not e), ("log", {}, lambda e, t: not e and "stats" in t),
                ("tap", {"name": "nobody", "timeout": 0.3}, lambda e, t: e and "nobody" in t), ("tap", {"nme": "play"}, lambda e, t: e and "nme" in t),
                ("stop_game", {}, lambda e, t: not e), ("get", {"path": "obj_hero.x"}, lambda e, t: e and "start_game" in t)):
            r = use(name, **args)
            ok("MCP: %s %s" % (name, json.dumps(args)), right(*r), r)
    p.stdin.close()
    ok("MCP: ends by itself", p.wait(30) == 0)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--game", required=True)
    p.add_argument("--args", default="")
    p.add_argument("--device")
    p.add_argument("--out", default="results_tools")
    p.add_argument("--by-hand", help="a program and its options, with | between them, to start the game without this tool")
    a = p.parse_args()
    os.makedirs(a.out, exist_ok=True)
    for part in (recorder, command_line if a.by_hand else None, record_and_replay, assistant, lambda a: assistant(a, True)):
        if part is None:
            continue
        try:
            part(a)
        except Exception as e:
            ok(getattr(part, "__name__", "part"), False, "%s: %s" % (type(e).__name__, e))
    print("%d ok, %d failed\nRESULT=%s" % (good, bad, "FAIL" if bad else "PASS"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
