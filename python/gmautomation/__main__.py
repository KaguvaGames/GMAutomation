"""gmautomation: the command line. python -m gmautomation --help"""
import argparse
import json
import sys
import time
import unittest

from . import __version__
from .game import Failed
from .launch import attach, launch, run_files
from .wire import PORT, AutomationError


def value(text):
    """5, true, [1,2] as JSON; anything else is a text"""
    try:
        return json.loads(text)
    except ValueError:
        return text


def show(v):
    print(v if isinstance(v, str) else json.dumps(v, indent=1, ensure_ascii=False, default=str))


def parser():
    p = argparse.ArgumentParser(prog="gmautomation", description="Looks into a running GameMaker game, plays it and tests it. The game must be built with the configuration Automation.",
                                epilog="Commands without --game use the game that is running now on this computer (or on a device of adb).")
    p.add_argument("--version", action="version", version=__version__)
    s = p.add_subparsers(dest="command", metavar="command", required=True)

    def add(name, about, game=False):
        c = s.add_parser(name, help=about, description=about)
        if game:
            c.add_argument("--game", metavar="WHERE", help="what to start: an .exe, .app, .apk, a program, a folder with index.html, http://localhost..., android:com.my.game or ios:com.my.game")
            c.add_argument("--args", default="", help="what the game gets on its command line")
            c.add_argument("--size", default="1280x720", help="window of the browser (default 1280x720)")
            c.add_argument("--headed", action="store_true", help="show the browser")
            c.add_argument("--start-seconds", type=float, default=60, help="how long the game may need to start (default 60)")
            c.add_argument("--device", help="which device of adb or simctl")
        c.add_argument("--code", help="the code of the running game, when it isn't found by itself")
        c.add_argument("--port", type=int, default=PORT)
        c.add_argument("--lan", action="store_true", help="also listen to a phone in the same network; needs --code")
        c.add_argument("--origin", action="append", default=[], help="also let a web page of this address connect")
        c.add_argument("--verbose", action="store_true", help="say who was refused, and why")
        return c

    c = add("test", "runs tests: test_*.py and *.recording.json", True)
    c.add_argument("files", nargs="*", default=["."], help="files or folders (default: this folder)")
    c.add_argument("--junit", metavar="FILE", help="write the results as JUnit XML")
    c.add_argument("--results", default="results", help="folder for what a failure leaves (default: results)")
    c.add_argument("--only", metavar="REGEX", help="only tests whose name fits")
    c.add_argument("--fresh", action="store_true", help="start the program again for every test")
    c.add_argument("--speed", type=float, default=1.0, help="play this many times as fast")
    c.add_argument("--update-pictures", action="store_true", help="save the pictures of expect_picture again")
    c.add_argument("--stop", action="store_true", help="stop at the first failure")
    c = add("record", "records what you play, until you press Enter here", True)
    c.add_argument("file", help="ends in .recording.json, so that \"test\" finds it")
    c.add_argument("--room", help="begin in this room")
    c.add_argument("--restart", choices=["room", "game", "none"], default="room")
    c.add_argument("--seed", type=int, default=1)
    c.add_argument("--seconds", type=float, help="stop by itself after this time")
    c = add("replay", "plays a recording and checks that the game goes the same way", True)
    c.add_argument("file")
    c.add_argument("--speed", type=float, default=1.0)
    c.add_argument("--no-check", action="store_true", help="only play")
    c = add("mcp", "a server for AI assistants (MCP, on standard input and output)", True)
    c.add_argument("--read-only", action="store_true", help="the assistant may look, but not play or change")
    add("waiting", "lists the games that wait for a tool on this computer")
    add("look", "room, named things, texts and objects")
    add("shot", "saves a picture").add_argument("file")
    c = add("tap", "taps a name; --text a text; --at x,y a place")
    c.add_argument("name", nargs="?")
    c.add_argument("--text")
    c.add_argument("--object")
    c.add_argument("--at")
    c.add_argument("--space", default="gui", choices=["gui", "room", "window"])
    add("key", "presses keys, one after another").add_argument("keys", nargs="+")
    add("type", "types a text").add_argument("text")
    add("get", "reads a variable: obj_hero.x, global.lives").add_argument("path")
    c = add("set", "changes a variable")
    c.add_argument("path")
    c.add_argument("value")
    c = add("call", "calls a function that the game registered; without a name: lists them")
    c.add_argument("function", nargs="?")
    c.add_argument("values", nargs="*")
    add("log", "what the game wrote")
    c = add("ask", "any command of docs/PROTOCOL.md: ask wait for=room room=rm_game timeout=3000")
    c.add_argument("name")
    c.add_argument("values", nargs="*", help="name=value")
    return p


def once(game, a):
    """The commands that do one thing with a running game"""
    if a.command == "look":
        s = game.screen()
        show({"room": s["room"], "things": {t["name"]: t["text"] or t.get("object", "") for t in s["things"]}, "texts": [t["text"] for t in s["texts"]], "objects": game.objects()})
    elif a.command == "shot":
        game.screenshot(a.file)
    elif a.command == "tap":
        if a.at:
            x, _, y = a.at.partition(",")
            game.tap(x=float(x), y=float(y), space=a.space)
        else:
            game.tap(a.name, text=a.text, object=a.object)
    elif a.command == "key":
        for k in a.keys:
            game.key(k)
    elif a.command == "type":
        game.type(a.text)
    elif a.command == "get":
        show(game.get(a.path))
    elif a.command == "set":
        game.set(a.path, value(a.value))
    elif a.command == "call":
        show(game.call(a.function, *[value(v) for v in a.values]) if a.function else {f["name"]: f["help"] for f in game.functions()})
    elif a.command == "log":
        for n, frame, line in game.log(since=0, max=2000):
            print("%7d  %s" % (frame, line))
    elif a.command == "ask":
        args = {k: value(v) for k, _, v in (e.partition("=") for e in a.values)}
        show(game.link.ask(a.name, args, 60 + args.get("timeout", 0) / 1000.0)[0])


def main(argv=None):
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    a = parser().parse_args(argv)
    note = (lambda t: print("[gmautomation] " + t, file=sys.stderr)) if a.verbose or a.command in ("record", "mcp") else None

    def start(keep=False):
        if getattr(a, "game", None):
            w, _, h = a.size.partition("x")
            return launch(a.game, a.args.split(), a.start_seconds, (int(w), int(h or 720)), a.headed, a.device, note)
        return attach(a.code, a.port, 15, a.lan, a.origin, keep, note)

    try:
        if a.command == "test":
            from .runner import run_tests
            tests = run_tests(a.files, start, a.results, a.junit, a.only, a.fresh, a.update_pictures, a.speed, a.stop)
            return 0 if all(t.result in ("passed", "skipped") for t in tests) else 1
        if a.command == "mcp":
            from .mcp import Server
            Server(start, a.read_only).serve()
        elif a.command == "waiting":
            for r in run_files():
                print("%s: port %s, code %s" % (r.get("game"), r.get("port"), r.get("code")))
        elif a.command == "record":
            with start() as game:
                game.record(a.seed, a.restart, a.room)
                print("recording: play now" + ("" if a.seconds else ", and press Enter here when you are done"), flush=True)
                if a.seconds:
                    time.sleep(a.seconds)
                else:
                    input()
                r = game.record_stop(a.file)
                print("%s: %d frames, %d steps" % (a.file, r["frames"], len(r["steps"])))
        elif a.command == "replay":
            with start() as game:
                r = game.replay(a.file, not a.no_check, a.speed)
                print("played %d frames" % r["frames"] if a.no_check else "the same: %d frames, compared %d times" % (r["frames"], r["compared"]))
        else:
            with start(keep=True) as game:
                once(game, a)
        return 0
    except unittest.SkipTest as e:
        print("not played: %s (--no-check plays it all the same)" % e, file=sys.stderr)
        return 2
    except Failed as e:
        print("FAILED: %s" % e, file=sys.stderr)
        return 1
    except (AutomationError, ValueError, OSError) as e:
        print("gmautomation: %s" % e, file=sys.stderr)
        return 2
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    sys.exit(main())
