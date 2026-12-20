"""Tests of the sample game Coin Catcher. Each reads like a short story:

    python -m gmautomation test tests/sample --game <the built game>
"""


def test_typing_a_name(game):
    game.tap("name")
    game.type("\b" * 6 + "Ann")
    game.key("enter")
    game.expect("global.player.title", "==", "Ann")
    game.expect_text("Ann")


def test_sound_button(game):
    game.expect_text("SOUND: ON")
    game.tap("sound")
    game.expect_text("SOUND: OFF")
    assert game.get("global.sound_on") is False


def test_walking_with_the_keys(game):
    game.tap("play")
    game.expect_room("rm_game")
    start = game.get("obj_hero.x")
    game.hold("right", frames=30)
    game.expect("obj_hero.x", ">", start + 150)


def test_walking_with_a_gamepad(game):
    game.pad(plug=True)
    game.pad("start")
    game.expect_room("rm_game")
    start = game.get("obj_hero.y")
    game.pad(axis="lv", value=-1)
    game.wait(frames=30)
    game.pad(axis="lv", value=0)
    game.expect("obj_hero.y", "<", start - 100)


def test_walking_with_a_finger(game):
    game.tap("play")
    game.expect_room("rm_game")
    game.tap(x=1000, y=300, hold=60)
    assert game.get("obj_hero.x") > 700


def test_a_coin_can_be_tapped(game):
    game.tap("play")
    game.expect_count("obj_coin", ">=", 4)
    game.set("obj_coin[0].x", 900)          # into the part of the room that is shown
    game.set("obj_coin[0].y", 400)
    coins = game.get("obj_game.score_now")
    game.tap(object="obj_coin", where={"x": 900, "y": 400})
    game.expect("obj_game.score_now", ">", coins)


def test_winning(game):
    game.tap("play")
    game.expect_room("rm_game")
    game.call("win")
    end = game.expect_event("game_over")
    assert end["won"] and end["points"] >= 10
    game.expect_room("rm_result")
    game.expect_text("YOU WIN!")
    game.tap("menu")
    game.expect_text("Best: 10")


def test_losing_all_hearts(game):
    game.tap("play")
    game.expect_room("rm_game")
    game.set("obj_game.hearts", 1)
    game.set("obj_hero.x", game.get("obj_bat[0].x"))
    game.set("obj_hero.y", game.get("obj_bat[0].y"))
    game.expect_text("GAME OVER")


def test_the_same_dice_twice(game):
    coins = []
    for _ in range(2):
        game.seed(7)
        game.go_to("rm_menu")
        game.go_to("rm_game")
        coins.append([(c["x"], c["y"]) for c in game.instances("obj_coin")][:4])
    assert coins[0] == coins[1]


def test_the_menu_looks_as_before(game):
    game.pause()
    game.expect_picture("pictures/menu-%s.png" % game.info["platform"], differ=0.02)
