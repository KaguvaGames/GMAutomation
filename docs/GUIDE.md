# The first test in 5 minutes

You need GameMaker 2024.14 (LTS 2026) or newer and Python 3.8 or newer. There is nothing else to install.

## 1. Put it into your game

1. Close your project in GameMaker and run, in this folder:

   ```
   python tools/add_to_project.py C:/MyGame/MyGame.yyp
   ```

   It copies one extension, six scripts and `obj_automation`, and adds the configuration **Automation**. That name switches everything on. In *Default* and in every other configuration none of it exists.
2. Open the project again.
3. In the Create event of the object that runs first, write

   ```gml
   automation_start();
   ```

## 2. Build it

Choose the configuration **Automation** and make an executable as usual (Windows: a .zip, then unpack it; HTML5: a .zip; Android: an .apk).

To try it on this project instead, build `source/GMAutomation_gml`: the sample game *Coin Catcher*.

## 3. Write a test

Make a file `test_menu.py` in a folder `tests`:

```python
def test_starting_a_game(game):
    game.tap(text="PLAY")
    game.expect_room("rm_game")
    game.hold("right", seconds=1)
    game.expect("obj_hero.x", ">", 700)
```

Every function that starts with `test` is a test, and every test begins with the game started again. There are no waiting times to guess: `tap` waits until the button is there, `expect` until it is true.

## 4. Run it

In the folder `python` of this project:

```
python -m gmautomation test C:/MyGame/tests --game C:/MyGame/build --junit results.xml
```

`--game` is the .exe, the folder of the web build, the .apk or the .app. The same tests run on all of them.

When a test fails it says what it expected and what was there, and `results/<test>` has a picture of the game, everything that was on the screen, the variables of all instances, the log, and the last things the test did.

```
failed  test_menu.test_starting_a_game (6.2 s)
        test_menu.py:5: game.expect("obj_hero.x", ">", 700)
        obj_hero.x is 640, not > 700 (waited 5 s)
        see results\test_menu.test_starting_a_game
```

## 5. Make your game easier to test

- **Names.** Texts change with the language. Give a button a name: `automation_name("play")` in an instance, or for something drawn with code, where you draw it: `automation_element("play", x, y, w, h, "PLAY")`. Then `game.tap("play")`.
- **Shortcuts.** `automation_register("win_level", function() { ... })` lets a test skip the long way: `game.call("win_level")`.
- **Events.** `automation_event("level_done", { stars: 3 })`, then `game.expect_event("level_done")`.

## Finding out what is there

Start your game from GameMaker with the configuration Automation, and ask in a terminal:

```
python -m gmautomation look
python -m gmautomation get obj_hero
python -m gmautomation tap play
python -m gmautomation shot now.png
```

## Record instead of writing

```
python -m gmautomation record tests/walk.recording.json --game C:/MyGame/build --room rm_game
```

Play, then press Enter in the terminal. `gmautomation test` plays every `.recording.json` again, frame by frame, with the same dice and a clock that moves the same for every frame, and fails when the instances aren't where they were. See [RECORDING.md](RECORDING.md) for what can make a replay go another way.

## An AI assistant that plays

`python -m gmautomation mcp --game C:/MyGame/build` is an MCP server. See [AI_ASSISTANTS.md](AI_ASSISTANTS.md).

## On a phone

- **Android, with a cable or an emulator:** `--game mygame.apk`. The connection goes through adb, not through the network.
- **iOS simulator:** `--game ios:MyGame.app` on the Mac, with the simulator booted.
- **A phone without a cable:** `automation_start({ host: "<address of your computer>" })`, then `python -m gmautomation test ... --lan --code XXXX-XXXX-XXXX` with the code that `automation_code()` gives. Only in a network that you trust: the connection isn't encrypted. A real iPhone also needs the option *iOS: add the local network text* of the extension.

## What can't be pretended

GameMaker gives GML no way to press a mouse button or a gamepad button. So the configuration Automation replaces, while your game is compiled, the functions that read them: `mouse_check_button`, `device_mouse_x`, `keyboard_check`, `gamepad_button_check` and 48 more ([the list](../source/GMAutomation_gml/scripts/GMAutomation_hooks/GMAutomation_hooks.gml)). Your code stays as it is. Mouse, touch and key **events** of objects are performed too.

A test can't reach what reads input in another way:

- **Extensions** that read the mouse, keys, touches or gamepads themselves (GMSDLGamepad, GMTextInput, Steam Input...).
- **Virtual keys** (`virtual_key_add`), **gesture events** and `gesture_*`, `keyboard_set_map`, and buttons made with **UI layers** that only the runner knows. A tap reaches the ordinary events.
- **Windows of the system**: `get_string`, `show_message`, logins, ads, shops. Leave them out in a test with `if (!automation_is_connected())`.
- `keyboard_virtual_show` shows the phone's keyboard as usual, but the text comes from the test.
- Code that reads the functions by name (`asset_get_index("mouse_check_button")`, `method(undefined, mouse_check_button)` is replaced, a text isn't).

Texts are found when they are drawn with `draw_text` or one of its variants, with two exceptions: `draw_text_ext_transformed` and `draw_text_ext_transformed_colour`, which GMAutomation uses itself. Text of libraries with their own drawing (Scribble) and of UI layers isn't found either: use `automation_element`.
