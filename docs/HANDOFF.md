# Handoff

For whoever goes on with this project. [PROTOCOL.md](PROTOCOL.md) has the connection, [API.md](API.md) the functions.

## Where things are

| | |
|---|---|
| `source/GMAutomation_gml` | The project: the extension, the sample game *Coin Catcher*, the lab (`rm_lab`, one of everything a test can touch) and the self-test |
| `scripts/GMAutomation_api` | Start, stop, the connection, the handshake, the frame |
| `scripts/GMAutomation_input` | Pretended mouse, touches, keys, text and gamepads, as a list of steps with their frame |
| `scripts/GMAutomation_inspect` | Values to JSON, paths such as `obj_hero.bag[0].count` |
| `scripts/GMAutomation_commands` | Every command of the protocol |
| `scripts/GMAutomation_record` | Recording and replay |
| `scripts/GMAutomation_hooks` | **Generated** by `tools/make_hooks.py`: the functions that are replaced in the configuration Automation |
| `extensions/GMAutomation/GMAutomation.js` | What a browser needs. Other platforms use no native code |
| `python/gmautomation` | `wire` (connection), `game` (functions of a test), `launch` (starts games), `runner` (tests, JUnit), `mcp`, `__main__` |
| `tests/lab`, `tests/sample`, `tests/security`, `tests/tools` | Outside tests, the attacks, and a check of the command line, the recorder and MCP |

Objects, rooms and the .yyp are **generated** too: edit the .gml files and `source/GMAutomation_gml/project.json`, then

```
python tools/make_hooks.py
python tools/make_resources.py          (with a path to aileron.otf: the font too)
python tools/gen_project.py
```

## Running everything

```
python -m gmautomation test ../tests/lab ../tests/sample ../tests/recordings --game <build>              (in python/)
python tests/security/attacks.py --game <build> --release <exe of the configuration Default>
python tests/tools/check_tools.py --game <build>
```

The self-test inside the game: `-autotest`, the environment variable `GMAUTOMATION_AUTOTEST=1`, `?autotest=1` in a browser, or an APK built with `tools/windows/apk.ps1 -SelfTest` (Android). The log `gmautomation_autotest_log.txt` ends with `RESULT=PASS` or `RESULT=FAIL`.

Building: `tools/windows/build.ps1`, `tools/windows/apk.ps1`, `tools/mac/build_mac.sh`, `tools/mac/build_simulator.sh`. They build a copy. Never run `gm-cli resourcetool` on the project: it rewrites all of it.

## Why it is as it is

- **The game connects to the tool.** A server made with `network_create_server_raw` listens to the whole network; GML can't limit it to 127.0.0.1 (measured). A browser and an iPhone can't be a server at all. One way for all platforms was also less to get wrong.
- **Macros in one configuration** replace the input functions. In GML nothing can press a mouse or a gamepad button. Functions with other names would have meant changing each game. In other configurations the macros don't exist.
- **Waiting happens in the game**, every frame. Asking again and again from outside would miss short moments.
- **The answer to `tap` comes after the game has seen the press**, so the next line of a test sees what it did.

## Traps that cost time

GameMaker, everywhere:

- Instances that are activated again come back into their layer newest first, whatever the order of activating, and only after the event that woke them. The picture changes when things overlap. Pause puts them back in their order in Pre-Draw (`__gma_layers_restore`).
- `layer_add_instance` puts an instance at the front of the layer's list.
- A game that deactivates everything also puts `obj_automation` to sleep, and messages get lost: so `instance_deactivate_all` and `instance_deactivate_region` are replaced too.
- `game_restart` removes global time sources on Windows, Mac and Linux, not on HTML5, and there it doesn't run Clean Up either.
- `{ link: self }` inside a struct literal gives the new struct.

- Linux takes in a flood of messages slowly: 2000 at once were answered in 5 s, 3000 in 33 s, none lost. The other platforms need a few seconds.
- A connection to a port where nobody listens isn't always reported as failed on Linux. The game gives up after 3 s and tries again.

HTML5:

- `buffer_base64_encode` of a part that doesn't begin at 0 gives wrong bytes.
- Buffers write and measure emoji wrongly, and `string_char_at` gives an emoji in two halves. Everything is sent as ASCII with `\uXXXX`.
- A struct field called like a built-in variable (`visible`, `layer`...) is missed by `struct_get`, and `variable_instance_get` doesn't know `visible`. GMAutomation.js reads them.
- Instances have the `typeof` "struct", but `is_struct` says false.
- The error that GameMaker gives to `exception_unhandled_handler` has no text in it. The browser's own `error` event comes just after and has it: GMAutomation.js sends that.
- `random()` gives other numbers than on the other platforms for the same seed, so recordings don't cross over.
- An error shows an `alert`, which stops the page: GMAutomation.js sends the text to the tool instead.

iOS simulator: apps linked with the SDK of iOS 27 need UIScene, which GameMaker 2024.14 doesn't have. `build_simulator.sh` marks the program as built with SDK 18.
