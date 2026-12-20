# Testing two finished demos from outside

Tests for the demos of two other extensions, GMQRCode and GMProcGen. In a copy of each project `tools/add_to_project.py` was run and one line was added to the first object: `automation_start();`. Nothing else was changed.

```
python -m gmautomation test ../examples/qrcode_demo --game <the demo, built with the configuration Automation>
```

Both demos already have a self-test inside (`-autotest`): GML that calls the functions of the extension and writes PASS or FAIL. This is how the two ways compare.

## Easier from outside

- **The demo itself is tested.** The self-test calls the functions; nobody presses the demo's buttons in it. From outside, tabs are opened, a slider is dragged, text is typed.
- **No new build for a new test.** Changing a test takes a second, not a compile on each platform.
- **Shorter.** A test says what a player does, in 3 to 8 lines. Waiting is included, so there is no state machine with "step 12, after 30 frames".
- **A failure explains itself:** the picture, the variables and the last steps are there. A wrong coordinate in the first version of the slider test was clear from `done.json` and the number that didn't change.
- **The same file for every platform,** and one JUnit report.
- **The game may crash or hang,** and the test still says so. A self-test that hangs says nothing.

## Harder from outside

- **Two programs** have to find each other: a connection, Python on the testing computer, adb for Android. `-autotest` needs only the game.
- **Slower for many small checks.** Each question takes about one frame. A self-test does thousands of checks in one frame, and is the right place for the functions of an extension.
- **What isn't drawn as text or named can't be found.** The demos' sliders had to be reached by coordinates, read from the demo's code. `automation_element` would solve it, with a line in the demo.
- **Input that an extension reads itself** can't be pretended ([the list](../docs/GUIDE.md#what-cant-be-pretended)).
- **It doesn't test the release.** The build has the configuration Automation; the store's build has not.

So keep both: `-autotest` for the functions, tests from outside for what the player does. They also work together: one test here starts the demo's own self-test and waits for its result.
