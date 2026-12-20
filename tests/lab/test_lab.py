"""The self-test of GMAutomation from outside: every command, in the room rm_lab that watches what arrives.

    python -m gmautomation test tests/lab --game <the built sample game>
"""
import json
import math
import os
import tempfile
import time

from gmautomation import AutomationError, Failed, GameGone, Refused, png


def lab(game):
    game.go_to("rm_lab")
    game.wait(frames=3)


def refused(what, *says):
    """The call must be refused, with a reason that says this"""
    try:
        what()
    except (Refused, Failed) as e:
        for s in says:
            assert s in str(e), "the reason is %r, without %r" % (str(e), s)
        return str(e)
    raise AssertionError("this should have been refused")


def seen(game, what=None):
    s = game.get("obj_lab.seen")
    return s if what is None else s.get(what, 0)


# ---- values

def test_values(game):
    lab(game)
    g = lambda n: game.get("obj_lab." + n)
    assert g("whole") == 42 and g("part") == 0.125 and g("negative") == -7.5
    assert g("big") == 9007199254740993 or game.info["platform"] == "html5", g("big")
    assert g("words") == "h\u00e9llo \"w\u00f6rld\" \u2713 \\ \n\t end"
    assert g("yes") is True and g("nothing") is None
    assert g("list") == [1, "two", [3, 4, {"deep": "yes"}], None]
    assert g("bag.inner.numbers[1]") == 20 and g('bag["inner"].tag') == "core"
    assert g("odd") == {"x": 1, "y": 2, "speed": 5, "depth": 6, "visible": True, "layer": "seven", "direction": 8, "name": "nine", "id_number": 10}
    for n, v in {"x": 1, "speed": 5, "depth": 6, "visible": True, "layer": "seven", "name": "nine"}.items():
        assert g("odd." + n) == v, n
    assert math.isnan(g("not_a_number")) and g("endless") == math.inf
    assert len(g("long_list")) == 201 and g("long_list")[200] == 800
    assert len(game.get("obj_lab.long_list", max=5000)) == 1000
    assert "me" in str(g("loop"))                       # a struct that holds itself ends


def test_references(game):
    lab(game)
    web = game.info["platform"] == "html5"
    if not web:
        assert game.get("obj_lab.picture") == "spr_coin" and game.get("obj_lab.picture").kind == "sprite"
        assert game.get("obj_lab.place_in") == "rm_game"
        assert game.get("obj_lab.map") == {"gold": 12}
        assert game.get("obj_lab.dlist") == [5, "six"]
        assert game.get("obj_lab.someone").object == "obj_lab_target"
    assert game.get("obj_lab.do_it") == "<function>"
    assert game.get("obj_lab.map.gold") == 12
    assert game.get("obj_lab.dlist[1]") == "six"
    assert game.get("obj_lab.someone.number") == 0


def test_setting(game):
    lab(game)
    for path, v in (("whole", -3.25), ("words", "\U0001f600 \u65e5\u672c\u8a9e \"'\\ \n x"), ("list[2][0]", [1, {"a": None}]), ("bag.inner.tag", True), ("list[4]", "new"), ("odd.x", 99), ("fresh", {"x": 1, "depth": 2}), ("map.gold", 13)):
        game.set("obj_lab." + path, v)
        assert game.get("obj_lab." + path) == v, path
    game.set("global.player.coins", 77)
    assert game.get("global.player.coins") == 77 and game.globals("play")["player"]["coins"] == 77
    game.set("obj_lab_target[0].sprite_index", "spr_hero", asset=True)
    assert game.instances("obj_lab_target")[0]["sprite"] == "spr_hero"


def test_wrong_paths(game):
    lab(game)
    refused(lambda: game.get("obj_lab.not_there"), "not_there")
    refused(lambda: game.get("obj_lab.list[99]"), "entries")
    refused(lambda: game.get("obj_lab.bag.nope"), "nope")
    refused(lambda: game.get("obj_lab.whole.part"), "no parts")
    refused(lambda: game.get("obj_lab.list[one]"), "[")
    refused(lambda: game.get("obj_lab.list[1"), "]")
    refused(lambda: game.get("obj_nobody.x"), "obj_nobody")
    refused(lambda: game.get("obj_coin.x"), "no such instance")
    refused(lambda: game.get("obj_lab_target.x"), "instances fit")
    refused(lambda: game.get("obj_lab_target[7].x"), "only")
    refused(lambda: game.get("global.not_there"), "not_there")
    refused(lambda: game.set("obj_lab.do_it", 1), "function")
    refused(lambda: game.set("obj_lab.list[9999999999]", 1))
    refused(lambda: game.set("obj_lab.whole.deeper", 1))
    refused(lambda: game.get("x" * 600, name="lab"), "long")


# ---- instances and things

def test_instances(game):
    lab(game)
    all_ = game.instances("obj_lab_target", vars=["number", "nope"])
    assert len(all_) == 2 and {a["number"] for a in all_} == {0, 1} and all_[0]["nope"] is None
    a = game.instances("obj_lab_target", where={"x >": 1000})
    assert len(a) == 1 and a[0]["x"] == 1050 and a[0]["name"] == "coin" and a[0]["sprite"] == "spr_coin" and a[0]["layer"] == "Instances" and a[0]["visible"] is True
    assert game.count("obj_lab_target", where={"number": 1}) == 1 and game.count(name="coin") == 2 and game.count("obj_bat") == 0
    assert game.count("obj_lab_target", where={"not_there": 1}) == 0
    assert game.objects()["obj_lab_target"] == 2 and "obj_automation" not in game.objects()
    refused(lambda: game.count("obj_lab", where=[["x", "~~", 1]]), "comparison")
    refused(lambda: game.instances("spr_coin"), "no object")
    refused(lambda: game.ask("instances", id=5), "no instance")
    assert game.rooms()["now"] == "rm_lab" and game.rooms()["size"] == [1280, 720] and "rm_game" in game.rooms()["all"]
    assert "Instances" in [l["name"] for l in game.layers()]
    assert game.call("lab_fill", 1500) == 1500
    assert game.count("obj_lab_dust") == 1500 and len(game.instances("obj_lab_dust", max=1200)) == 1200 and len(game.instances("obj_lab_dust", start=1490)) == 10


def test_things_on_the_screen(game):
    lab(game)
    texts = game.texts()
    for t in ("LAB", "in the room", "coloured", "right and wrapped in two lines"):
        assert t in texts, (t, texts)
    t = game.expect_text("coloured")
    assert abs(t["x"] - 40) < 1 and abs(t["y"] - 160) < 1 and t["w"] > 50 and t["space"] == "gui", t
    r = game.expect_text("right and")
    assert abs(r["x"] + r["w"] - 600) < 2, r
    assert game.expect_text("in the room")["space"] == "room"
    assert game.find("menu")[0]["text"] == "MENU" and len(game.find("coin")) == 2 and game.find(text="nothing like this") == []
    game.expect_no_text("YOU WIN")
    refused(lambda: game.expect_text("YOU WIN", timeout=0.3), "YOU WIN", "0.3 s")
    refused(lambda: game.expect_gone("menu", timeout=0.2), "still there")


# ---- pressing

def test_tap_room_and_gui(game):
    lab(game)
    game.tap("coin", index=0)
    s = seen(game)
    assert s.get("target_left_press") == 1 and s.get("target_left_release") == 1 and s.get("target_left_held") == 4 and s.get("target_enter") == 1, s
    assert not s.get("other_left_press") and s.get("global_press") == 1 and s.get("global_release") == 1 and s.get("release") == 1, s
    assert game.get("obj_lab.taps") == 1 and game.get("obj_lab.held_frames") == 4
    game.tap(object="obj_lab_target", where={"number": 1}, button="right")
    s = seen(game)
    assert s.get("other_right_press") == 1 and s.get("right") == 1 and s.get("target_leave") == 1, s
    for space, name in (("gui", "gui_at"), ("room", "room_at")):
        r = game.tap(x=333, y=222, space=space)
        assert game.get("obj_lab." + name) == [333, 222] and r["space"] == space, (name, game.get("obj_lab." + name))
    r = game.tap(x=100, y=90, space="window")
    assert game.get("obj_lab.raw_at") == [100, 90], game.get("obj_lab.raw_at")
    game.tap(x=10, y=10, times=3)
    assert game.get("obj_lab.taps") == 7
    refused(lambda: game.tap("coin", timeout=0.2), "2 things")
    refused(lambda: game.tap("nobody", timeout=0.2), "isn't there", "0.2 s")
    refused(lambda: game.tap(timeout=0.2), "touched")
    game.set("obj_lab_target[1].x", 5000)
    refused(lambda: game.tap("coin", index=1, timeout=0.2), "outside")
    game.set("obj_lab_target[0].visible", False)
    refused(lambda: game.tap("coin", index=0, timeout=0.2), "visible")
    game.tap("menu")
    game.expect_room("rm_menu")


def test_tap_waits_for_the_target(game):
    lab(game)
    game.set("obj_lab_target[0].automation_tag", "late")
    game.call("lab_sleep_all")                              # everything comes back after 5 frames
    game.tap("late")
    assert seen(game, "target_left_press") == 1


def test_drag_and_fingers(game):
    lab(game)
    game.drag(x=100, y=500, to=(700, 500), frames=30, space="room")
    p = game.get("obj_lab.path_seen")
    assert 28 <= len(p) <= 33 and p[0] == 100 and p[-1] == 700 and p == sorted(p), p
    game.drag("coin", index=0, to={"name": "coin", "index": 1})
    assert game.get("obj_lab.room_at[0]") > 1040
    game.pointer("down", device=0, x=200, y=200, space="room")
    game.pointer("down", device=1, x=400, y=210, space="room")
    assert game.get("obj_lab.second") == [1, 400, 210] and seen(game, "two_fingers") > 0
    game.pointer("move", device=1, x=500, y=210, space="room")
    assert game.get("obj_lab.second") == [1, 500, 210]
    game.pointer("up", device=1)
    game.pointer("up", device=0)
    assert game.get("obj_lab.second[0]") == 0
    refused(lambda: game.pointer("jump", x=1, y=1), "act")


def test_wheel(game):
    lab(game)
    game.pointer("move", x=900, y=300, space="room")
    game.wheel(3)
    game.wheel(-1)
    assert game.get("obj_lab.wheel") == 2 and seen(game, "target_wheel_up") == 3


def test_keys_and_typing(game):
    lab(game)
    game.key("a")
    s = seen(game)
    assert s.get("key_a") == 1 and s.get("key_a_up") == 1 and s.get("key_a_held") == 4 and s.get("key_any") == 1 and s.get("any_pressed") == 1, s
    game.hold("left", frames=20)
    assert seen(game, "left_held") == 20 and seen(game, "left_released") == 1, seen(game)
    game.set("obj_lab.lab_keys", "")
    game.type("ab 12\n")
    assert game.get("obj_lab.lab_keys") == "AB 12!", game.get("obj_lab.lab_keys")
    before = game.get("obj_lab.typed")
    game.type("\u00e9\U0001f600\u65e5?x")
    assert game.get("obj_lab.typed") == before + "\u00e9\U0001f600\u65e5?x", game.get("obj_lab.typed")
    game.type("\b\b")
    assert game.get("obj_lab.typed") == before + "\u00e9\U0001f600\u65e5", game.get("obj_lab.typed")
    refused(lambda: game.type("x" * 6000), "too long")


def test_gamepad(game):
    lab(game)
    game.pad(pad=2, plug=True)
    game.wait(frames=2)
    assert game.get("obj_lab.pads") > 0 and seen(game, "pad_found") == 1
    game.pad("a", pad=2)
    assert seen(game, "pad_pressed") == 1 and seen(game, "pad_released") == 1
    game.pad(axis="lh", value=-0.5, pad=2)
    assert game.get("obj_lab.pad_value") == -0.5
    game.pad(pad=2, plug=False)
    n = game.get("obj_lab.pads")
    game.wait(frames=5)
    assert game.get("obj_lab.pads") <= n + 1


# ---- time

def test_pause_and_step(game):
    lab(game)
    game.pause()
    a = [game.get("obj_lab." + n) for n in ("frames", "alarm_game", "timer_ticks")]
    f = game.frame
    time.sleep(0.3)
    assert [game.get("obj_lab." + n) for n in ("frames", "alarm_game", "timer_ticks")] == a and game.frame > f
    assert "LAB" in game.texts() and game.count("obj_lab_target") == 2 and game.status()["paused"] is True
    game.step(7)
    b = [game.get("obj_lab." + n) for n in ("frames", "alarm_game", "timer_ticks")]
    assert b[0] == a[0] + 7 and abs(b[1] - a[1] - 7) <= 1 and abs(b[2] - a[2] - 7) <= 1, (a, b)
    game.key("a", "down")
    game.step(3)
    assert seen(game, "key_a_held") == 3, seen(game)
    game.resume()
    game.key("a", "up")
    game.expect("obj_lab.frames", ">", a[0] + 20)


def test_pause_keeps_the_picture(game):
    """Instances that lie over each other in one layer stay in their order"""
    lab(game)
    game.set("obj_lab_target[0].sprite_index", "spr_hero", asset=True)
    game.set("obj_lab_target[0].x", 900)
    game.set("obj_lab_target[1].x", 920)
    game.folder = tempfile.mkdtemp()
    counter = [(30, 110, 200, 30)]
    game.wait(frames=2)
    w, h, rows = png.read(game.screenshot())                # the two are seen, the second one in front
    at = lambda x, y: tuple(rows[y * h // 720][x * w // 1280 * 3:x * w // 1280 * 3 + 3])
    assert at(890, 320) != at(1200, 320) and at(935, 300) != at(1200, 320) and at(890, 320) != at(935, 300)
    game.expect_picture("awake.png", ignore=counter)
    game.pause()
    for frames in (1, 2):
        game.wait(frames=frames)
        game.expect_picture("awake.png", ignore=counter, differ=0, timeout=0)
    game.step(3)
    game.resume()
    game.wait(frames=2)
    game.expect_picture("awake.png", ignore=counter, differ=0, timeout=0)


def test_pause_keeps_sleeping_instances(game):
    lab(game)
    game.call("lab_fill", 20)
    game.call("lab_hide")
    game.pause()
    game.step(2)
    game.resume()
    game.wait(frames=3)
    assert game.call("lab_count") == 0 and game.count("obj_lab_target") == 2


def test_a_game_that_puts_most_to_sleep_every_frame(game):
    lab(game)
    game.call("lab_nap", True)
    game.wait(frames=5)
    assert game.count("obj_lab_target") == 1 and game.count("obj_lab") == 1
    game.tap("coin")
    assert seen(game, "target_left_press") == 1 and "LAB" in game.texts()
    game.screenshot()
    game.call("lab_nap", False)


def test_speed(game):
    lab(game)
    n = game.status()["fps"]
    game.speed(2)
    assert game.status()["fps"] == n * 2
    game.speed(0.5)
    assert game.status()["fps"] == n / 2
    game.speed(1)
    assert game.status()["fps"] == n


def test_clock_and_seed(game):
    dice = []
    for _ in range(2):
        game.seed(5)
        game.clock(10000)
        game.go_to("rm_menu")
        game.go_to("rm_lab")
        game.expect("obj_lab.frames", ">=", 22)
        dice.append(game.get("obj_lab.dice"))
        assert game.get("obj_lab.step_us") == 10000
    assert dice[0] == dice[1] and len(set(dice[0])) > 10
    a = game.get("obj_lab")["variables"]
    game.pause()
    game.step(10)
    b = game.get("obj_lab")["variables"]
    assert b["time_a"] - a["time_a"] == (b["frames"] - a["frames"]) * 10000, (a["time_a"], b["time_a"], a["frames"], b["frames"])
    game.resume()
    game.clock(0)
    game.seed(None)
    game.wait(frames=3)
    assert game.get("obj_lab.step_us") != 10000


def test_rooms_and_restart(game):
    game.go_to("rm_result")
    game.expect_room("rm_result")
    game.restart(room=True)
    assert game.room == "rm_result"
    game.set("global.last_score", 5)
    game.restart()
    assert game.room == "rm_menu" and game.get("global.last_score") == 0
    refused(lambda: game.go_to("rm_nowhere"), "rm_nowhere")
    refused(lambda: game.expect_room("rm_lab", timeout=0.2), "rm_menu")


# ---- the game tells

def test_functions(game):
    lab(game)
    assert game.call("lab_add", 2, 3) == 5 and game.call("lab_add", "a", "b") == "ab"
    assert {"name": "lab_add", "help": "adds two numbers"} in game.functions()
    refused(lambda: game.call("lab_crash"), "undefined value" if game.info["platform"] == "html5" else "missing")
    refused(lambda: game.call("game_end"), "no function is registered")
    refused(lambda: game.call("lab_add", *range(9)), "8")
    assert game.call("lab_big", 20000) == "0123456789" * 20000          # 200 KB, in pieces
    assert len(game.call("lab_big", 300000)) == 3000000


def test_log_and_events(game):
    lab(game)
    game.go_to("rm_game")
    game.expect_event("game_started")
    refused(lambda: game.expect_event("never", timeout=0.2), "never")
    game.call("win")
    assert "game over" in game.expect_log("game over with")
    assert game.events()[-1]["data"]["won"] is True
    game.mark()
    refused(lambda: game.expect_event("game_over", timeout=0.2))
    assert game.log() == [] or game.log()[0][2]


def test_expect(game):
    lab(game)
    assert game.expect("obj_lab.frames", ">=", 10) >= 10
    game.expect("obj_lab.bag.inner.numbers", "contains", 20)
    game.expect("obj_lab.words", "contains", "end")
    game.expect("obj_lab.whole", "!=", "42")
    game.expect("obj_lab.list", "==", [1, "two", [3, 4, {"deep": "yes"}], None])
    game.expect("number", "==", 1, object="obj_lab_target", index=1)
    said = refused(lambda: game.expect("obj_lab.whole", "==", 43, timeout=0.3), "whole is 42", "43")
    assert "0.3 s" in said
    refused(lambda: game.expect("obj_lab.whole", "like", 43, timeout=0.1), "comparison")
    game.expect_count("obj_lab_target", "==", 2)
    refused(lambda: game.expect_count("obj_lab_target", ">", 2, timeout=0.2), "2 instances")


def test_stats(game):
    lab(game)
    game.wait(frames=60)
    s = game.stats()
    assert s["fps"] > 5 and s["frame_ms"] > 0 and s["instances"] > 3, s
    if game.info["platform"] == "windows":
        assert s["memory"] > 1000000, s


# ---- pictures

def test_screenshot(game):
    lab(game)
    w, h, rows = png.read(game.screenshot())
    gw, gh = game.status()["gui"]
    at = lambda x, y: tuple(rows[int(y * h / gh)][int(x * w / gw) * 3:int(x * w / gw) * 3 + 3])
    for x, colour in ((40, (255, 0, 0)), (120, (0, 255, 0)), (200, (0, 0, 255))):
        assert all(abs(a - b) < 12 for a, b in zip(at(x, 680), colour)), (x, at(x, 680))


def test_picture_compare(game):
    lab(game)
    game.pause()
    folder = tempfile.mkdtemp()
    game.folder, game.results = folder, os.path.join(folder, "results")
    game.expect_picture("a.png")                            # saved now
    game.expect_picture("a.png")
    game.set("obj_lab_target[0].x", 500)
    said = refused(lambda: game.expect_picture("a.png", timeout=0.1, differ=0.0001), "different")
    assert "a-difference.png" in said and os.path.exists(os.path.join(folder, "results", "a-difference.png"))
    share = game.expect_picture("a.png", ignore=[(0, 0, 100000, 100000)])
    assert share == 0


# ---- recordings

def test_record_and_replay(game):
    game.record(seed=3, room="rm_game")
    game.wait(frames=10)
    game.hold("right", frames=25)
    game.hold("down", "left", frames=20)
    game.tap(x=900, y=300, hold=30)
    game.pad(plug=True)
    game.pad(axis="lh", value=0.75)
    game.wait(frames=20)
    game.pad(axis="lh", value=0)
    game.wait(frames=70)
    end = [(i["object"], i["x"], i["y"]) for i in game.instances() if i["object"] != "obj_app"]
    r = game.record_stop()
    game.release()
    assert r["frames"] > 150 and len(r["checks"]) >= 5 and any(s[1][0] == "a" for s in r["steps"]), r
    for speed in (1, 4):
        done = game.replay(r, speed=speed)
        assert done["wrong"] is None and done["compared"] >= len(r["checks"]) - 1, done
    other = json.loads(json.dumps(r))
    other["steps"] = [s for s in other["steps"] if s[1][0] != "k"]
    refused(lambda: game.replay(other), "another way")
    other = dict(r, seed=4)
    refused(lambda: game.replay(other), "another way")
    assert end
    refused(lambda: game.record_stop(), "no recording")
    refused(lambda: game.replay(dict(r, steps=[[1, 2]])), "step")


# ---- a game that misbehaves

def test_game_destroys_everything(game):
    lab(game)
    game.call("lab_destroy_all")
    game.wait(frames=5)
    assert game.objects() == {} or "obj_lab" not in game.objects()
    game.go_to("rm_menu")
    game.go_to("rm_lab")
    assert game.count("obj_lab") == 1
    game.restart()


def test_unknown_commands_and_values(game):
    lab(game)
    refused(lambda: game.ask("explode"), "unknown command")
    refused(lambda: game.ask("execute_string", code="game_end()"), "unknown command")
    refused(lambda: game.ask("wait"), "wait for what")
    refused(lambda: game.ask("key", key="a"), "number")
    refused(lambda: game.ask("set", object="obj_lab", path="whole", value="{broken"))
    refused(lambda: game.ask("instances", where="[[1]]"))
    refused(lambda: game.ask("replay", steps="7"), "list")
    game.ask("tap", x=1, y=1, device=99, hold=-5)           # put into its limits
    assert game.status()["room"] == "rm_lab"


def test_an_error_is_told(game):
    """The last one: the game stops"""
    lab(game)
    game.call("lab_die")
    try:
        for _ in range(100):
            game.status()
            time.sleep(0.05)
    except (GameGone, AutomationError) as e:
        assert ("undefined value" if game.info["platform"] == "html5" else "this_is_missing") in str(e), str(e)
        game.link.error = ""                                # as expected
        return
    raise AssertionError("the game lives on")
