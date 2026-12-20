# For AI assistants (MCP)

`gmautomation mcp` is a server for the Model Context Protocol, on standard input and output. An assistant can then start your game, look at it, play it and check it.

## Set it up

Give your assistant's program this command, with your own paths. For Claude Code:

```
claude mcp add mygame --env PYTHONPATH=C:/GMAutomation/python -- python -m gmautomation mcp --game C:/MyGame/build
```

Programs with a settings file:

```json
{
  "mcpServers": {
    "mygame": {
      "command": "python",
      "args": ["-m", "gmautomation", "mcp", "--game", "C:/MyGame/build"],
      "env": { "PYTHONPATH": "C:/GMAutomation/python" }
    }
  }
}
```

Then ask, for example: *"Start the game, play a round, and tell me what is confusing for a new player."*

Without `--game` the server uses the game that you started yourself from GameMaker.

## What it can do

| | |
|---|---|
| `start_game`, `stop_game` | The game on the command line, and no other |
| `look` | Room, named things, texts, how many of each object; with `picture` a screenshot |
| `instances`, `get`, `log` | Places and variables, the log, events, speed |
| `wait` | Until a variable, text, name, room or event is there |
| `tap`, `drag`, `press` | Mouse and fingers, keys, text, gamepad |
| `set`, `call` | Variables, and the functions that the game registered |
| `time` | Pause, single frames, speed, restart, go to a room |

With `--read-only` the last three lines are missing: the assistant looks on while you play.

## Good to know

- The game goes on while the assistant thinks. It is told to pause first; for a fast game, say so too.
- `automation_name`, `automation_element` and the help text of `automation_register` are what the assistant reads. Names such as `play` and `shop` help it more than a picture.
- It can't run code, open files or start another program through this server. It can do to your game what the functions you registered do: don't register one that deletes the player's saves.
- Texts in a game, such as names of other players, may try to give the assistant orders. The server tells it that they are only data. Don't let it play unattended in a game where strangers write texts while it also has other powerful tools.
