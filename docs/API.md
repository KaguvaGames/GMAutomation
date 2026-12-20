# Functions

## In the game (GML)

Only `automation_start()` is needed. Everything else makes tests nicer. In a build without the configuration `Automation` all of them do nothing.

| Function | |
|---|---|
| `automation_start([options])` | Looks for the tool on this computer until `automation_stop()`. Returns false, and does nothing, in other configurations. Options, all optional: `host` ("127.0.0.1"), `port` (47850), `code` (default: a new one each run), `read_only` (a tool may only look), `errors` (false: your own error handler stays), `any_config` (true: in every configuration; **never in a game you publish**) |
| `automation_stop()` | Closes the connection: keys up, normal speed, not paused |
| `automation_status()` | `AutomationStatus.Off`, `.Waiting` or `.Connected` |
| `automation_is_connected()` | true while a tool is connected: leave out what a test can't do (an ad, a login window) |
| `automation_code()` | The code of this run, to show on a phone's screen |
| `automation_name(name, [instance])` | A name for an instance: `game.tap("boss")` |
| `automation_element(name, x, y, w, h, [text])` | Something drawn with code, such as a button. Call it every frame, in the event that draws it: in Draw GUI the place is in the GUI layer, otherwise in the room |
| `automation_register(name, function, [help])` | Lets a tool call this function. Only registered functions can be called |
| `automation_unregister(name)` | |
| `automation_event(name, [data])` | Tells the tool that something happened |
| `automation_log(text)` | A line for the log. `show_debug_message` does it too |

## On the computer (Python 3.8 or newer, nothing to install)

```python
from gmautomation import launch, attach

with launch("MyGame.exe") as game:      # starts it, and ends it afterwards
    ...
game = attach()                         # the game that is running now
```

`launch(where, args=[], timeout=60, size=(1280, 720), headed=False, device=None)`

| `where` | |
|---|---|
| `MyGame.exe`, or a folder with one .exe | Windows |
| `MyGame.app` | Mac |
| the program | Linux |
| a folder with index.html, or a .zip of it | a browser without a window (Edge, Chrome, Chromium); `headed=True` shows it |
| `http://localhost:8080/` | a page that is served already |
| `game.apk`, `android:com.my.game` | the Android device or emulator of adb |
| `ios:MyGame.app`, `ios:com.my.game` | the iOS simulator that is booted |

`attach(code=None, port=47850, timeout=15, lan=False, origins=(), keep=False)`: the code is found by itself on the same computer and over adb. A browser or a phone without a cable needs it. `lan=True` listens to the whole network: only then can a phone without a cable connect, and never do it in a network you don't trust.

### What to touch or look at

Every function says it the same way: `name=` (also without `name=`), `text=`, `object=`, `id=`, or `x=, y=, space="gui"|"room"|"window"`. Several that fit are an error, until `index=` (0 the first, -1 the last) or `where={"hp <": 5, "team": "red"}` says which.

### Looking

| | |
|---|---|
| `game.get("obj_hero.x")` | Also `"global.player.best"`, `"obj_coin[2].x"`, `"obj_hero.bag[0].count"`, `get("hp", name="boss")`, and `get("obj_hero")` for everything |
| `game.set("obj_hero.hp", 1)` | `asset=True`: the value is the name of a sprite, a room... |
| `game.instances("obj_coin", where=..., vars=["hp"])`, `game.count(...)`, `game.objects()` | |
| `game.screen()`, `game.texts()`, `game.find(...)` | What has a name, and which texts are on the screen |
| `game.room`, `game.frame`, `game.status()`, `game.rooms()`, `game.layers()`, `game.globals("sound")`, `game.info` | |
| `game.log()`, `game.events()`, `game.mark()` | Since the test began, or since `mark()` |
| `game.stats()` | fps, milliseconds of a frame, instances, memory (Windows and where GameMaker tells it) |
| `game.screenshot("a.png")` | The bytes of the PNG |
| `game.functions()`, `game.call("give_gold", 100)` | What the game registered |

### Playing

These wait until the target is there (`timeout=5`), and come back when the game has seen it.

| | |
|---|---|
| `game.tap("play")` | `button="right"`, `hold=` frames, `times=2`, `device=1` for a second finger |
| `game.drag("sword", to={"name": "slot"}, frames=20)` | or `to=(x, y)` |
| `game.pointer("down", device=1, x=.., y=..)` | `"move"`, `"up"`: a gesture of your own |
| `game.wheel(-2)` | |
| `game.key("enter")`, `game.hold("left", "up", seconds=1)`, `game.key("a", "down")` | Letters, digits, arrows, `enter escape space shift control alt tab backspace delete home end pageup pagedown f1`-`f12 numpad0`-`numpad9`, or a number |
| `game.type("Ann")` | `"\b"` deletes a letter |
| `game.pad(plug=True)`, `game.pad("a")`, `game.pad(axis="lh", value=-1)` | Buttons `a b x y lb rb lt rt back start ls rs up down left right` |
| `game.release()` | The real mouse, keys and gamepads count again |

### Waiting and checking

They go on trying inside the game, every frame, for `timeout` seconds (5), and fail with what was there instead.

| | |
|---|---|
| `game.expect("obj_hero.hp", "<", 5)` | `== != < <= > >= contains exists` |
| `game.expect_count("obj_enemy", "==", 0)` | |
| `game.expect_text("YOU WIN!")`, `expect_no_text` | A part of the text is enough |
| `game.expect_there("play")`, `expect_gone` | |
| `game.expect_room("rm_game")` | |
| `game.expect_event("level_done")`, `expect_log("saved")` | Since the test began |
| `game.expect_picture("menu.png", differ=0.002, ignore=[(0, 0, 200, 50)])` | Saved beside the test the first time. The boxes to ignore are in GUI coordinates. A picture only fits a window of the same size: keep one folder of pictures for each device. On a difference: the picture now, and one with the difference in red |

### Time and rooms

`close()` ends the game (a `with` does it by itself). `pause()`, `resume()`, `step(frames)`, `wait(frames=)` or `wait(seconds=)`, `speed(2)`, `seed(1)`, `clock()` (every frame counts the same time), `go_to("rm_game")`, `restart()`, `restart(room=True)`.

### Recordings

`game.record(seed=1, room="rm_game")`, `game.record_stop("walk.recording.json")`, `game.replay("walk.recording.json", speed=4)`.

## The command line

`python -m gmautomation <command> --help` explains each.

| | |
|---|---|
| `test <files> --game <where> --junit out.xml` | Also `--only <regex>`, `--fresh`, `--speed 4`, `--update-pictures`, `--results <folder>`, `--stop`. Ends with 0 when all passed |
| `record <file> --game <where> --room rm_game` | Play, then press Enter |
| `replay <file> --game <where>` | |
| `mcp --game <where> [--read-only]` | For AI assistants |
| `waiting look shot tap key type get set call log ask` | One thing with the game that is running now |

In a test, a `raise unittest.SkipTest("why")` leaves it out.
