# GMAutomation

Test your GameMaker game from outside. A script taps the buttons, presses the keys, waits until something happens and checks
the variables, on Windows, Mac, Linux, HTML5, Android and iOS. An AI assistant can do the same.

```python
def test_winning_a_round(game):
    game.tap("play")
    game.expect_room("rm_game")
    game.hold("right", seconds=1)
    game.expect("obj_hero.x", ">", 700)
    game.call("give_coins", 10)
    game.expect_text("YOU WIN!")
```

- **Nothing to rewrite.** Add one line to the game, `automation_start();`, and build it with the configuration *Automation*.
- **No guessed waiting times.** `tap` waits for the button, `expect` for the moment it is true.
- **When a test fails** you get a picture, everything on the screen, all variables, the log and the last steps.
- **Record and replay:** play by hand, and the same game is played again, frame by frame, with the same dice.
- **For AI assistants:** a small MCP server lets one look at the game, play it and check it.
- **Pure GML** in the game (and one JavaScript file for browsers). The tool needs Python 3.8 or newer, and nothing else.

GMAutomation isn't made or endorsed by YoYo Games.

## When to use it

**A good choice for:**

- Playing through your game by script before every release: tap, wait, check a variable, take a picture.
- Giving an AI assistant a way to look at your game and play it, though we tested that part only with a script.
- Repeating a bug: play it once by hand and replay it frame by frame.

**Better with something else:**

- Small games you can play through in a few minutes: testing by hand is less work than writing and keeping scripts.
- Learning about crashes on players' devices: GMSentry reports those, and this tool stays out of your release.
- Tests on real phones: driving one from a computer was not tried, only emulators, so check phones by hand.

## Start

[docs/GUIDE.md](docs/GUIDE.md): the first test in 5 minutes. In short:

```
python tools/add_to_project.py C:/MyGame/MyGame.yyp
python -m gmautomation test tests --game C:/MyGame/build --junit results.xml      (in the folder python)
```

| | |
|---|---|
| [docs/GUIDE.md](docs/GUIDE.md) | The first test, names for buttons, phones, what can't be pretended |
| [docs/API.md](docs/API.md) | Every function, in GML and in Python, and the command line |
| [docs/RECORDING.md](docs/RECORDING.md) | Recordings, and why one may go another way |
| [docs/AI_ASSISTANTS.md](docs/AI_ASSISTANTS.md) | The MCP server |
| [docs/PROTOCOL.md](docs/PROTOCOL.md) | What goes over the connection, for tools in other languages |
| [tests/sample](tests/sample/test_coin_catcher.py) | Tests of the sample game *Coin Catcher* |
| [docs/HANDOFF.md](docs/HANDOFF.md) | For whoever changes GMAutomation |
| [examples](examples) | Outside tests for the demos of two other extensions |

## Is it safe?

A tool that can press buttons and change variables must not be in the hands of others.

- **Not in your release.** Everything is behind the configuration *Automation*. In every other one `automation_start()` does nothing and the input functions are GameMaker's own.
- **The game opens no port.** It connects to the tool, not the other way round, because a server made with GML always listens to the whole network and can't be told to listen to this computer only. The tool listens on 127.0.0.1.
- **A new code for each run.** Both sides prove that they know it, without sending it. A tool without the code gets nothing, and a game that isn't the one you started can't pretend to be it.
- **Web pages are refused.** The tool checks the `Origin` of a browser's connection and sends no CORS permission.
- **No code is run.** A tool can read and change variables and call only the functions that the game registered by name.

`tests/security/attacks.py` tries these attacks.

**Not protected:** the connection isn't encrypted. With `--lan`, for a phone without a cable, someone in the same network can read what is sent. And a program that runs as you on your computer can read the code, as it can read all your files.

## What was tested

On 2026-12-19 (real phones 2026-12-22), with GameMaker runtime 2024.14.4.268, VM builds. The numbers are passed / failed.

| | Tests from outside | Attacks | Recorder, command line, MCP | Self-test in the game |
|---|---|---|---|---|
| Windows 11 | 40 / 0 | 83 / 0 (with a release build) | 44 / 0 | 32 / 0, release build 6 / 0 |
| macOS (Apple silicon) | 40 / 0 | 80 / 0 | 44 / 0 | 32 / 0 |
| Linux (Ubuntu 24.04, in a virtual machine) | 40 / 0 | 81 / 0 | 44 / 0 | 32 / 0 |
| HTML5 (Edge without a window) | 39 / 0, 1 skipped | 30 / 0 | 32 / 0 | 32 / 0 |
| Android 15 (emulator) | 40 / 0 | 30 / 0 | 32 / 0 | not run |
| Pixel 9 (Android 17, real phone) | not tried | not tried | not tried | 32 / 0 |
| iOS (simulator, iPhone 17e) | 40 / 0 | 30 / 0 | 32 / 0 | 32 / 0 |
| iPhone 13 (real phone) | not tried | not tried | not tried | 32 / 0 |

- Phones and browsers have fewer attacks: those on the tool itself and on the program of the game are only for desktops.
- One recording, made on Windows, is replayed on every platform but HTML5, where the same seed gives other dice.
- Two extensions' demos were tested from outside on Windows: GMProcGen 6 / 0 and GMQRCode 7 / 0. What was easier and harder: [examples](examples).

## Not tried

- **A tool on a computer driving a real phone.** On the Pixel 9 and the iPhone 13 only the self-test inside the game ran: it gives the commands itself, inside the phone. The tests from outside ran on the Android emulator and the iOS simulator. A real Android phone should work the same way through USB. A real iPhone has to connect over Wi-Fi with `--lan`, which no phone has tried.
- **YYC builds.** All tests used VM builds.
- **Firefox and Safari.** The browser tests ran in Edge without a window.
- **A real gamepad** plugged in during a test. Only pretended ones were used.
- **An AI assistant playing by itself.** The MCP server was tested with a script that speaks MCP.
- **Other GameMaker versions** than runtime 2024.14.4.268.
- **The self-test inside the game on the Android emulator.** It ran on the real Pixel 9, from an APK built with `tools/windows/apk.ps1 -SelfTest`.
- `tools/windows/build.ps1` and `tools/mac/build_mac.sh`: the same steps ran from other scripts.

## Support

GMAutomation is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

Free to use, also for games you sell, with the credit line **"Uses GMAutomation by Kaguva Games"**: see [LICENSE](LICENSE). The sample game uses the font Aileron (CC0): [LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt).
