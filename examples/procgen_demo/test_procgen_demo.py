"""Outside tests for the demo of GMProcGen, an extension with a native library that makes maps. In the demo only one line was
added: automation_start()."""
import re

PAGES = ["Noise", "Wave function collapse", "Tiles", "Points", "Shapes", "Caves and dungeons", "Self-test"]


def test_every_page_opens_and_goes_back(game):
    for i, page in enumerate(PAGES):
        game.tap(text="%d.  %s" % (i + 1, page))
        game.expect_no_text("Fast procedural generation")
        game.key("escape")
        game.expect_room("rm_pg_menu")


def test_no_page_leaves_something_behind(game):
    """The library counts what was made and not destroyed: after a visit it must be as before"""
    def handles():
        return int(re.search(r"handles: (\d+)", " ".join(game.texts())).group(1))
    game.expect_text("handles:")
    before = handles()
    for key in "123456":
        game.key(key)
        game.expect_no_text("Fast procedural generation")
        game.wait(frames=5)
        assert handles() >= before
        game.key("escape")
        game.expect_room("rm_pg_menu")
        game.wait(frames=2)
        assert handles() == before, "page %s left %d" % (key, handles() - before)


def test_the_self_test_passes(game):
    game.key("7")
    game.expect_text(" passed", timeout=60)
    assert game.get("obj_pg_tests.passed") == len(game.get("obj_pg_tests.results", max=2000))


def test_the_mouse_moves_the_ring(game):
    game.go_to("rm_pg_shapes")
    game.tap(text="turning")
    game.expect("obj_pg_shapes.turning", "==", False)
    game.pointer("move", x=30, y=80, space="gui")               # the ring hangs over the corner: nothing to cut there
    game.expect("obj_pg_shapes.mouse_px", "==", 30)
    corner = game.get("obj_pg_shapes.triangle_count")
    game.pointer("move", x=328, y=374, space="gui")
    game.expect("obj_pg_shapes.triangle_count", "!=", corner)
    game.expect_text("mouse inside")


def test_each_kind_of_combination(game):
    game.go_to("rm_pg_shapes")
    for name in ("Xor", "Union", "Intersection", "Difference"):
        game.tap(text="star and ring")
        game.expect_text("star and ring: " + name)


def test_growing(game):
    game.go_to("rm_pg_shapes")
    game.tap(text="turning")
    plus = dict(x=660 + 290 - 17, y=70 + 40 + 15, space="gui")     # every "+" looks the same: this one by its place
    for _ in range(3):
        game.tap(**plus)
    game.expect("obj_pg_shapes.delta", "==", 12)
    game.expect_text("grow: 12")
