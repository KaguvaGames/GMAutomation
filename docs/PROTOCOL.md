# The protocol

For writing a tool in another language. The Python module in [python/gmautomation](../python/gmautomation) is the reference.

## Connection

The **tool listens** on `127.0.0.1`, port 47850 or any other, and the **game connects** to it with a WebSocket. The game never opens a port: GameMaker can only listen on all addresses of a computer at once (measured: `0.0.0.0` and `[::]`), never on 127.0.0.1 alone. It tries once a second.

The tool must refuse, before the handshake:

- an `Origin` that isn't `http(s)://localhost`, `127.0.0.1` or `[::1]` (a web page of another site). No `Origin` is a program, not a page.
- a `Host` that isn't `127.0.0.1`, `localhost` or `[::1]` (DNS rebinding).

Never answer with `Access-Control-Allow-Origin`.

## Handshake

Both sides prove that they know the code of this run. The code itself is never sent.

| | |
|---|---|
| game to tool | `{"t":"hello","protocol":1,"run":"<16 characters>","number":"<A>"}` |
| tool to game | `{"t":"prove","number":"<B, 16 characters or more>","proof":H("tool",A,B),"keep":false}` |
| game to tool | `{"t":"ready","proof":H("game",B,A),"info":{...}}` |

`H(who, first, second) = sha1(code + ":" + sha1(code + ":" + who + ":" + first + ":" + second))`, both as small hexadecimal letters. `code` has 12 characters, without the lines between them, in capitals.

The game says nothing about itself before the proof is right, and closes the connection otherwise. After three wrong proofs it waits 10 seconds between tries. With `keep` true the game stays as it is (paused, keys down) when the tool goes away.

Where the tool gets the code:

- It starts the game and gives it one: `<code>@<port>` in the environment variable `GMAUTOMATION`, in `?automation=` of the page, or as `--automation=` on the command line.
- The game made its own. It stands in `gmautomation_run.json` in the save folder (`{"run":..., "code":..., "port":..., "game":...}`), which only the same user can read, and in the game's output (on Android: logcat).

## Commands

The tool sends `{"c":"<command>","i":<number>,"a":{<arguments>}}`. The game answers `{"i":<number>,"f":<frame>,"r":<result>}` or `{"i":<number>,"f":<frame>,"e":"<why not>"}`. Answers may come in another order than the questions.

- Arguments that are lists or objects (`where`, `vars`, `value`, `values`, `steps`, `checks`, `window`) are sent as **JSON inside a text**.
- A message of the tool may have up to 64 KB. A longer one is cut into pieces that begin with `+`, and the last one doesn't; 8 MB together at most.
- An answer over 30 KB, and every picture, comes as binary pieces: `u16 0x4147, u16 number, u32 index, u32 count` (little endian), then up to 24000 bytes. Put together: `u32` length of the JSON, the JSON, then the picture. **Confirm each piece** with `{"t":"got"}`; the game keeps at most 8 on their way.
- `{"t":"error","text":"..."}` comes by itself when an error stops the game.
- The tool sends `{"t":"alive"}` every 3 seconds. A game that hears nothing for 30 seconds lets go and waits for a tool again. `{"t":"bye"}` from the tool ends the connection at once.
- `timeout` (milliseconds) is how long the game itself goes on trying, every frame, before it answers with the reason.

**Who** is said with `object` (name), `id`, `name` (`automation_name`), `where` (a list of `[variable, comparison, value]`) and `index` (0 is the first, -1 the last). Without `index`, more than one that fits is an error.
**A place to touch** is said the same way, or with `text`, or with `x`, `y` and `space` (`gui`, `room` or `window`). Comparisons: `== != < <= > >= contains exists`.

| Looking | Arguments | Result |
|---|---|---|
| `status` | | frame, room, paused, fps, instances, window, gui, seed, clock, recording, log, events, error, typed |
| `rooms` | | now, size, view, all |
| `layers` | | list of name, depth, visible, x, y, elements |
| `objects` | | how many instances each object has |
| `instances` | who, `vars`, `from`, `max` (100) | count, list |
| `get` | who or `scope:"global"`, `path`, `depth` (6), `max` (200) | the value. Without `path`: all variables |
| `globals` | `filter`, `max` | the global variables |
| `screen` | | room, things, texts |
| `find` | a thing | list of what fits now |
| `screenshot` | | size, and the PNG after the JSON |
| `log` | `since`, `max` | list of `[number, frame, text]` |
| `events` | `since` | list of number, frame, name, data |
| `stats` | | fps, frame_ms, frame_ms_max, fps_real, instances; memory where GameMaker tells it |
| `functions` | | list of name, help |
| `wait` | `for`, `timeout`, and: | |
| | `"frames"`: `count` | |
| | `"variable"`: as `get`, with `op` and `value` | value |
| | `"count"`: who, `op`, `count` | count |
| | `"thing"`: a thing; `gone:true` waits until it isn't there | the thing |
| | `"room"`: `room` | |
| | `"event"`: `event`, `since` | the event |
| | `"log"`: `text`, `since` | the line |

| Playing (refused with `read_only`) | Arguments |
|---|---|
| `tap` | a thing, `button` (1 left, 2 right, 3 middle), `hold` (4 frames), `times`, `device` (0-4), `timeout`, `hidden` |
| `drag` | from a thing to another (the same names with `to_` before them), `frames` (20), `button`, `device` |
| `pointer` | `act`: move, down or up; a thing or place, `button`, `device` |
| `wheel` | `turns`: more than 0 is up |
| `key` | `key` (number), or `keys` (a list, together), `act`: press, down or up; `hold` |
| `type` | `text`, `every` (2 frames) |
| `pad` | `pad` (0-11), `plug`, `button` (0-15: face1-4, shoulderl, shoulderr, shoulderlb, shoulderrb, select, start, stickl, stickr, padu, padd, padl, padr), `act`, `value`, `axis` (0-3: lh, lv, rh, rv) |
| `release` | all pretended input away; the real one counts again |
| `set` | who or `scope:"global"`, `path`, `value`; `kind:"asset"`: the value is the name of an asset |
| `call` | `function` (registered), `values` (up to 8) |
| `pause`, `resume` | |
| `step` | `count` frames, then pause |
| `speed` | `fps`; 0 is the normal speed. Result: fps, normal |
| `clock` | `us`: every frame counts as this many microseconds; 0 is the real clock |
| `seed` | `seed`; without it, as usual |
| `room` | `room` |
| `restart` | `what`: game or room |
| `record` | `seed`, `restart` (room, game, none), `room`, `clock` |
| `record_stop` | Result: frames, window, picture (the place of the game in the window: x, y, width, height), steps, checks |
| `replay` | what `record_stop` gave, with `seed`, `restart`, `room`, `clock`. Result: frames, compared, wrong |
| `quit` | |

There is no command that runs code, reads files or opens addresses.

## Values

JSON, and for what JSON can't hold:

| | |
|---|---|
| `{"$number":"nan"}`, `"inf"`, `"-inf"` | |
| `{"$instance":100005,"object":"obj_hero"}` | an instance |
| `{"$ref":"sprite","name":"spr_hero"}` | an asset. In a browser these are plain numbers |
| `{"$ds_map":{...}}`, `{"$ds_list":[...]}` | data structures. In a browser these are plain numbers, but a path goes into them (`map.gold`) |
| `{"$function":true}` | a function |
| `{"$more":12}` | 12 entries left out, because it is too much or too deep |
| `{"$other":"ptr"}` | anything else |

## Steps of a recording

`[frame, step]`, where a step is `["p",device,x,y]` (pointer, in pixels of the window), `["b",device,button,down]`, `["k",key,down]`, `["t",text]`, `["w",direction]`, `["c",pad,plugged]`, `["g",pad,button,value]` or `["a",pad,axis,value]`.
Checks are `[frame, hash, instances]` every 30 frames; the hash covers the room and the object, x and y (to a hundredth) of every instance.
