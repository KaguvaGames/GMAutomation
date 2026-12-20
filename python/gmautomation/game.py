"""A running game: look at it, play it, wait and check.

    from gmautomation import launch

    with launch("MyGame.exe") as game:
        game.tap("play")
        game.expect_room("rm_game")
        game.hold("right", seconds=1)
        game.expect("obj_hero.x", ">", 700)

What to touch or look at is always said the same way:
    name="play"         the name the developer gave it (automation_name, automation_element); also without name=
    text="PLAY AGAIN"   a text on the screen
    object="obj_coin"   an object of the game; index=0 the first of several, -1 the last; where={"hp <": 5}
    id=100023           one instance
    x=100, y=50         a place; space="gui" (as it is drawn in Draw GUI), "room" or "window"
"""
import json
import os
import re
import time
import unittest

from . import png
from .wire import AutomationError, GameGone, Refused

KEYS = {"left": 37, "up": 38, "right": 39, "down": 40, "enter": 13, "return": 13, "escape": 27, "esc": 27, "space": 32, "shift": 16, "control": 17, "ctrl": 17, "alt": 18, "backspace": 8, "tab": 9,
        "home": 36, "end": 35, "delete": 46, "insert": 45, "pageup": 33, "pagedown": 34, "pause": 19, "printscreen": 44, "multiply": 106, "add": 107, "subtract": 109, "decimal": 110, "divide": 111}
KEYS.update({"f%d" % i: 111 + i for i in range(1, 13)})
KEYS.update({"numpad%d" % i: 96 + i for i in range(10)})
BUTTONS = {"left": 1, "right": 2, "middle": 3}
PAD = {n: i for i, n in enumerate("a b x y lb rb lt rt back start ls rs up down left right".split())}
PAD.update({"face1": 0, "face2": 1, "face3": 2, "face4": 3, "select": 8})
AXES = {"lh": 0, "lv": 1, "rh": 2, "rv": 3}
WHERE = re.compile(r"^\s*(.+?)\s*(==|!=|<=|>=|<|>|contains|exists)?\s*$")


class Ref(str):
    """A sprite, a room, an object... of the game: compares like its name. kind says what it is"""
    kind = ""


class Instance(int):
    """An instance of the game: its number. object is the name of its object"""
    object = None


class More(int):
    """How many entries were left out, because the value was too big. Ask for more with max= or a longer path"""


class Failed(AssertionError):
    """A check of a test that didn't hold"""


def decode(v):
    """The special values of the protocol as values of Python"""
    if isinstance(v, list):
        return [decode(e) for e in v]
    if isinstance(v, float) and v.is_integer() and abs(v) < 2 ** 53:
        return int(v)                   # GameMaker has only one kind of number
    if not isinstance(v, dict):
        return v
    if "$number" in v:
        return float(v["$number"])
    if "$ds_map" in v:
        return decode(v["$ds_map"])
    if "$ds_list" in v:
        return decode(v["$ds_list"])
    if "$instance" in v:
        i = Instance(v["$instance"])
        i.object = v.get("object")
        return i
    if "$ref" in v:
        r = Ref(v["name"])
        r.kind = v["$ref"]
        return r
    if "$function" in v:
        return "<function>"
    if "$other" in v:
        return "<%s>" % v["$other"]
    if "$more" in v and len(v) == 1:
        return More(v["$more"])
    return {k: decode(e) for k, e in v.items()}


def key_code(key):
    if isinstance(key, int):
        return key
    if len(key) == 1 and key.isascii() and key.isalnum():
        return ord(key.upper())
    code = KEYS.get(key.lower().replace("vk_", "").replace("_", ""))
    if code is None:
        raise ValueError("unknown key %r. Letters, digits, or: %s" % (key, ", ".join(sorted(KEYS))))
    return code


def conditions(where):
    """{"hp <": 5, "team": "red"} -> [["hp", "<", 5], ["team", "==", "red"]]"""
    if isinstance(where, (list, tuple)):
        return [list(w) for w in where]
    out = []
    for text, value in where.items():
        name, op = WHERE.match(text).groups()
        out.append([name, op or "==", value])
    return out


def target(args, name=None, text=None, object=None, id=None, index=None, where=None, x=None, y=None, space=None, hidden=None, prefix=""):
    for k, v in dict(name=name, text=text, object=object, id=id, index=index, x=x, y=y, space=space).items():
        if v is not None:
            args[prefix + k] = v
    if where:
        args[prefix + "where"] = json.dumps(conditions(where), ensure_ascii=False)
    if hidden:
        args["hidden"] = True
    return args


def split_path(path, args):
    """obj_hero.x, obj_coin[2].x, global.lives -> whose and which variable"""
    m = re.match(r"^([A-Za-z_]\w*)(?:\[(-?\d+)\])?(?:\.(.+))?$", path, re.S)
    if not m:
        raise ValueError("write it as object.variable or global.variable, not %r" % path)
    who, index, rest = m.groups()
    if who == "global":
        args["scope"] = "global"
        if index:
            raise ValueError("global has no number: %r" % path)
    else:
        args["object"] = who
        if index:
            args["index"] = int(index)
    if rest:
        args["path"] = rest
    return args


class Game:
    """Comes from launch() or attach()"""

    timeout = 5.0                       # seconds that waits and checks take when they aren't told

    def __init__(self, link, hub=None, process=None, folder=None):
        self.link, self.hub, self.process = link, hub, process
        self.folder = folder or os.getcwd()        # where expect_picture looks for its pictures
        self.actions = []               # what was done to the game, for the report of a failure
        self.update_pictures = False
        self.results = None             # where a failed picture is written
        self._since = {"event": 0, "log": 0}

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.close()

    @property
    def info(self):
        """platform, game, config, hooks, window, fps..."""
        return self.link.info

    def ask(self, command, timeout=None, **args):
        """Any command of docs/PROTOCOL.md. timeout: seconds that the game itself goes on trying"""
        return self._ask(command, args, timeout)[0]

    def _ask(self, command, args, timeout=None, slow=30.0):
        if timeout is not None:
            args["timeout"] = int(timeout * 1000)
        if command not in ("log", "events", "status"):
            self.actions.append([self.link.frame, command, args])
            del self.actions[:-200]
        answer, blob = self.link.ask(command, args, slow + (timeout or 0))
        return decode(answer), blob

    # ---- looking

    def status(self):
        """frame, room, paused, window and gui size, and numbers of the log"""
        return self.ask("status")

    @property
    def room(self):
        return self.status()["room"]

    @property
    def frame(self):
        return self.status()["frame"]

    def rooms(self):
        """now, size, view, all"""
        return self.ask("rooms")

    def layers(self):
        return self.ask("layers")

    def objects(self):
        """{object: how many instances}"""
        return self.ask("objects")

    def instances(self, object=None, name=None, where=None, vars=None, max=100, start=0):
        """A list of what each instance is: id, object, name, x, y, depth, layer, sprite, box, and the variables in vars"""
        args = target({"max": max, "from": start}, name=name, object=object, where=where)
        if vars:
            args["vars"] = json.dumps(list(vars))
        return self._ask("instances", args)[0]["list"]

    def count(self, object=None, name=None, where=None):
        return self._ask("instances", target({"max": 0}, name=name, object=object, where=where))[0]["count"]

    def get(self, path=None, depth=6, max=200, **who):
        """get("obj_hero.x"), get("global.player.best"), get("obj_coin[2].x"), get("hp", name="boss").
        Without a variable, get("obj_hero"): all of them"""
        args = target({"depth": depth, "max": max}, **who)
        if who:
            if path:
                args["path"] = path
        else:
            split_path(path, args)
        return self._ask("get", args)[0]

    def set(self, path, value, asset=False, **who):
        """Changes a variable. asset=True: the value is the name of a sprite, a room, an object..."""
        args = target({"value": json.dumps(value, ensure_ascii=False)}, **who)
        if who:
            args["path"] = path
        else:
            split_path(path, args)
        if asset:
            args["kind"] = "asset"
        self._ask("set", args)

    def globals(self, filter="", max=200):
        return self.ask("globals", filter=filter, max=max)

    def screen(self):
        """Everything with a name and every text that is on the screen now, with its place"""
        return self.ask("screen")

    def texts(self):
        return [t["text"] for t in self.screen()["texts"]]

    def find(self, name=None, **who):
        """All things with this name, text or object that are there now"""
        return self._ask("find", target({}, name=name, **who))[0]

    def log(self, since=None, max=200):
        """Lines of the log since the test began: [number, frame, text]"""
        return self.ask("log", since=self._since["log"] if since is None else since, max=max)

    def events(self, since=None):
        """What the game told with automation_event since the test began"""
        return self.ask("events", since=self._since["event"] if since is None else since)

    def mark(self):
        """From now on expect_event, expect_log, log and events only see what comes after this moment"""
        s = self.status()
        self._since = {"event": s["events"], "log": s["log"]}

    def stats(self):
        """fps and times of the last frames, instances, and memory where the platform tells it"""
        return self.ask("stats")

    def screenshot(self, path=None):
        """A picture of the game as the player sees it: the bytes of a PNG, also written to path"""
        data = self._ask("screenshot", {}, slow=60)[1]
        if not data:
            raise AutomationError("the game sent no picture")
        if path:
            os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
            with open(path, "wb") as f:
                f.write(data)
        return data

    # ---- the functions of the game

    def functions(self):
        """What can be called: automation_register"""
        return self.ask("functions")

    def call(self, function, *values):
        return self._ask("call", {"function": function, "values": json.dumps(values, ensure_ascii=False)})[0]

    # ---- playing. These wait until the target is there, and answer when the game has seen it

    def _time(self, timeout):
        return self.timeout if timeout is None else timeout

    def tap(self, name=None, button="left", hold=4, times=1, device=0, timeout=None, **who):
        """Clicks or taps. hold: how many frames. device: 0 is the mouse or the first finger, up to 4"""
        return self._ask("tap", target({"button": BUTTONS[button], "hold": hold, "times": times, "device": device}, name=name, **who), self._time(timeout), slow=30 + hold * times / 10.0)[0]

    click = tap

    def drag(self, name=None, to=None, frames=20, button="left", device=0, timeout=None, **who):
        """drag("sword", to={"name": "slot"}), drag(x=10, y=10, to=(200, 10))"""
        args = target({"frames": frames, "button": BUTTONS[button], "device": device}, name=name, **who)
        if isinstance(to, (tuple, list)):
            to = {"x": to[0], "y": to[1], "space": who.get("space")}
        target(args, prefix="to_", **(to or {}))
        self._ask("drag", args, self._time(timeout), slow=30 + frames / 10.0)

    def pointer(self, act="move", button="left", device=0, name=None, **who):
        """One part of a gesture: act is "move", "down" or "up". For several fingers, or a gesture of your own"""
        self._ask("pointer", target({"act": act, "button": BUTTONS[button], "device": device}, name=name, **who))

    def wheel(self, turns=1):
        """Turns the mouse wheel: more than 0 is up"""
        self.ask("wheel", turns=turns)

    def key(self, key, act="press", hold=4):
        """Presses a key: "a", "left", "enter", "f1"... act "down" keeps it down until act "up" """
        self._ask("key", {"key": key_code(key), "act": act, "hold": hold}, slow=30 + hold / 10.0)

    def hold(self, *keys, frames=None, seconds=None):
        """Keeps one or more keys down together for a time"""
        if frames is None:
            frames = max(1, int(round((seconds or 0) * self.status()["fps"])))
        self._ask("key", {"keys": json.dumps([key_code(k) for k in keys]), "hold": frames}, slow=30 + frames / 10.0)

    def type(self, text, every=2):
        """Types a text, one letter every few frames"""
        self._ask("type", {"text": text, "every": every}, slow=30 + len(text) * every / 10.0)

    def pad(self, button=None, act="press", value=None, axis=None, pad=0, hold=4, plug=None):
        """A pretended gamepad: pad(plug=True), pad("a"), pad(axis="lh", value=-1), pad("lt", act="down", value=0.5)"""
        args = {"pad": pad, "hold": hold, "act": act}
        if plug is not None:
            args["plug"] = bool(plug)
        if button is not None:
            args["button"] = PAD[button.lower()] if isinstance(button, str) else button
        if axis is not None:
            args["axis"] = AXES[axis.lower()] if isinstance(axis, str) else axis
        if value is not None:
            args["value"] = value
        self._ask("pad", args, slow=30 + hold / 10.0)

    def release(self):
        """Takes all pretended fingers, keys and gamepads away: the real ones count again"""
        self.ask("release")

    # ---- time and rooms

    def wait(self, frames=None, seconds=None):
        """Lets the game go on. Better: wait for what you need, with the expect functions"""
        if frames is None:
            frames = int(round((seconds or 0) * self.status()["fps"]))
        self._ask("wait", {"for": "frames", "count": frames}, slow=30 + frames / 10.0)

    def pause(self):
        """Stops steps, alarms and the game's time sources; drawing goes on"""
        self.ask("pause")

    def resume(self):
        self.ask("resume")

    def step(self, frames=1):
        """Pauses, and lets the game live for exactly this many frames"""
        self._ask("step", {"count": frames}, slow=30 + frames / 10.0)

    def speed(self, times=1.0):
        """2: twice as fast. 0.1: slow motion. 1: normal"""
        normal = self.ask("speed", fps=0)["normal"]
        if times != 1:
            self.ask("speed", fps=normal * times)

    def seed(self, seed=1):
        """Makes random() give the same numbers every time, also after randomise(). None: as usual"""
        self._ask("seed", {} if seed is None else {"seed": seed})

    def clock(self, us=None):
        """Every frame counts exactly this many microseconds for delta_time, get_timer and current_time (default: one
        frame of the game's speed). 0: the real clock"""
        self._ask("clock", {"us": 1000000.0 / self.status()["fps"] if us is None else us})

    def go_to(self, room):
        self.ask("room", room=room)

    def restart(self, room=False):
        """Starts the game again (game_restart), or only the room"""
        self.ask("restart", what="room" if room else "game")

    # ---- waits that are checks: they go on trying, and fail with the last reason

    def _check(self, kind, args, timeout):
        args["for"] = kind
        try:
            return self._ask("wait", args, self._time(timeout))[0]
        except Refused as e:
            raise Failed(str(e)) from None

    def expect(self, path, op=None, value=None, timeout=None, **who):
        """expect("obj_hero.hp", "<", 5) with ==, !=, <, <=, >, >=, contains or exists. The variable may not be there yet"""
        args = target({"op": op or "exists", "value": json.dumps(value, ensure_ascii=False)}, **who)
        if who:
            args["path"] = path
        else:
            split_path(path, args)
        return self._check("variable", args, timeout)["value"]

    def expect_count(self, object, op="==", count=1, timeout=None, **who):
        """expect_count("obj_enemy", "==", 0)"""
        return self._check("count", target({"op": op, "count": count}, object=object, **who), timeout)["count"]

    def expect_text(self, text, timeout=None):
        """Waits until a text is on the screen; a part of it is enough"""
        return self._check("thing", {"text": text}, timeout)

    def expect_no_text(self, text, timeout=None):
        self._check("thing", {"text": text, "gone": True}, timeout)

    def expect_there(self, name=None, timeout=None, **who):
        return self._check("thing", target({}, name=name, **who), timeout)

    def expect_gone(self, name=None, timeout=None, **who):
        self._check("thing", target({"gone": True}, name=name, **who), timeout)

    def expect_room(self, room, timeout=None):
        self._check("room", {"room": room}, timeout)

    def expect_event(self, event, timeout=None):
        """Waits for automation_event(event). Returns its data"""
        return self._check("event", {"event": event, "since": self._since["event"]}, timeout)["data"]

    def expect_log(self, text, timeout=None):
        return self._check("log", {"text": text, "since": self._since["log"]}, timeout)["text"]

    def expect_picture(self, file, tolerance=16, differ=0.002, ignore=(), timeout=None):
        """Compares the screen with a picture that was saved before; without one, it is saved now and the check passes.
        tolerance: how far a colour may be off. differ: share of pixels that may differ. ignore: boxes (x, y, w, h), in
        the coordinates of the GUI, so that they fit every size of the window"""
        path = os.path.join(self.folder, file)
        if self.update_pictures or not os.path.exists(path):
            self.screenshot(path)
            return 0.0
        with open(path, "rb") as f:
            old = png.read(f.read())
        w, h = self.status()["gui"] if ignore else (1, 1)
        kx, ky = old[0] / float(w), old[1] / float(h)
        ignore = [(int(b[0] * kx), int(b[1] * ky), int(b[2] * kx) + 1, int(b[3] * ky) + 1) for b in ignore]
        until = time.monotonic() + self._time(timeout)
        while True:
            data = self.screenshot()
            try:
                share, rows = png.compare(old, png.read(data), tolerance, ignore)
            except ValueError as e:
                raise Failed("%s: %s" % (file, e)) from None
            if share <= differ:
                return share
            if time.monotonic() > until:
                break
        note = ""
        if self.results:
            base = os.path.join(self.results, os.path.splitext(os.path.basename(file))[0])
            os.makedirs(self.results, exist_ok=True)
            with open(base + "-now.png", "wb") as f:
                f.write(data)
            with open(base + "-difference.png", "wb") as f:
                f.write(png.write(old[0], old[1], rows))
            note = ", see %s-difference.png" % base
        raise Failed("%s: %.2f%% of the picture is different (%.2f%% may be)%s" % (file, share * 100, differ * 100, note))

    # ---- recordings

    def record(self, seed=1, restart="room", room=None, clock=None):
        """Starts to record what the player does. restart: "room", "game" or "none"; room: begin in this one"""
        args = {"seed": seed, "restart": restart}
        if room:
            args["room"] = room
        if clock is not None:
            args["clock"] = clock
        self._ask("record", args)
        self._recording = dict(args, room=room or (self.room if restart == "room" else None))

    def record_stop(self, path=None):
        """Ends the recording. -> a dict; also written to path, for replay() and for "gmautomation test" """
        r = self._ask("record_stop", {}, slow=120)[0]
        rec = {"gmautomation": "recording", "version": 1, "game": self.info.get("game"), "platform": self.info.get("platform")}
        rec.update(self._recording)
        rec.update(r)
        if path:
            os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                head = {k: v for k, v in rec.items() if k not in ("steps", "checks")}
                f.write(json.dumps(head, ensure_ascii=False)[:-1] + ",\n\"steps\":[\n")
                f.write(",\n".join(json.dumps(s, ensure_ascii=False) for s in rec["steps"]) + "\n],\n\"checks\":[\n")
                f.write(",\n".join(json.dumps(s) for s in rec["checks"]) + "\n]}\n")
        return rec

    def replay(self, recording, check=True, speed=1.0):
        """Plays a recording (a file or a dict). Fails when the instances aren't where they were; check=False: only plays"""
        if isinstance(recording, (str, os.PathLike)):
            path = os.path.join(self.folder, recording)
            with open(path, encoding="utf-8") as f:
                recording = json.load(f)
        made_in, here = recording.get("platform", ""), self.info.get("platform", "")
        if check and made_in and (made_in == "html5") != (here == "html5"):
            raise unittest.SkipTest("made on %s, and this is %s: a browser's dice give other numbers" % (made_in, here))
        args = {"seed": recording.get("seed", 1), "restart": recording.get("restart", "room"), "frames": recording["frames"], "window": json.dumps(recording.get("window", [])), "picture": json.dumps(recording.get("picture", [])),
                "steps": json.dumps(recording["steps"], ensure_ascii=False), "checks": json.dumps(recording.get("checks", []) if check else [])}
        for k in ("room", "clock"):
            if recording.get(k) is not None:
                args[k] = recording[k]
        if speed != 1:
            self.speed(speed)
        r = self._ask("replay", args, slow=60 + recording["frames"] / 10.0)[0]
        if speed != 1:
            self.speed(1)
        if check and r["wrong"]:
            f, now, then = r["wrong"]
            raise Failed("the replay went another way: at frame %d of %d the instances aren't where they were (%d instances, %d in the recording)" % (f, r["frames"], now, then))
        return r

    # ---- the end

    def running(self):
        return not self.link.closed

    @property
    def error(self):
        """The error that stopped the game, or "" """
        return self.link.error

    def close(self):
        """Ends a game that launch() started; only lets go of one from attach()"""
        if self.process:
            if not self.link.closed:
                try:
                    self.ask("quit")
                except AutomationError:
                    pass
            self.process.stop()
        self.link.close()
        if self.hub:
            self.hub.close()
