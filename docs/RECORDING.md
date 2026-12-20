# Recording and replaying

```
python -m gmautomation record tests/walk.recording.json --game <your game> --room rm_game
python -m gmautomation replay tests/walk.recording.json --game <your game>
python -m gmautomation test tests --game <your game>          plays all recordings, and all test_*.py
```

In a test: `game.record(room="rm_game")`, play, `game.record_stop("walk.recording.json")`, and later `game.replay("walk.recording.json", speed=4)`.

## How it plays the same

A recording and its replay both begin with

- the room (or with `--restart game` the whole game) started again,
- a fixed seed: `random()` gives the same numbers, and `randomise()` sets the same seed again,
- a fixed clock: `delta_time`, `get_timer()` and `current_time` move by exactly one frame's time for every frame, however slow the computer is. So a replay can run faster than the game (`--speed 4`).

Then every press, key, letter, wheel turn and gamepad value is given in the frame in which the player gave it. While a replay runs, the real mouse and keyboard don't count.

Every 30 frames both note where all instances are. The first difference ends the test:

```
the replay went another way: at frame 420 of 900 the instances aren't where they were (12 instances, 11 in the recording)
```

## When it goes another way

That is the test doing its work, if you changed how the game moves. Without a change, look for something that isn't the same twice:

- **Things from outside:** answers of a server, the date, files and settings of the save folder. A game that was won before may open another room.
- **The room's state:** `--restart room` only starts the room again. Global variables stay as they are: use `--restart game`, or set them in a test before `replay`.
- **Time that doesn't go through GameMaker's functions:** `date_current_datetime()`, the clock of an extension, videos, sounds (`audio_sound_get_track_position`).
- **Waiting for something:** asynchronous loading, `call_later` with seconds and time sources in seconds use the real clock. Those in frames are fine.
- **Physics worlds** repeat on the same platform with the same speed of the game; between different platforms they may not.
- **Another size of the window:** places are scaled to the game's picture in the window of the replay. A game that shows more of the room on a wider screen still goes another way.
- **A browser and the other platforms:** `random()` gives other numbers in a browser for the same seed. `gmautomation test` skips a recording from the other side. Between Windows, Mac, Linux, Android and iOS the numbers are the same.

`--no-check` only plays, for a demonstration or to reach a place in the game.

A recording is text with one step in each line ([PROTOCOL.md](PROTOCOL.md#steps-of-a-recording)), so a change is easy to see in version control. A long recording breaks with every change of the game: several short ones, each from its own room, last longer.
