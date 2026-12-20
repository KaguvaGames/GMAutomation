"""Outside tests for the demo of GMQRCode, an extension that draws QR codes. In the demo only one line was added:
automation_start(). Its buttons and sliders are drawn with code, so the tests find them by their texts."""


def test_every_tab_opens(game):
    for tab, room in (("Style", "rm_qrcode_style"), ("Content", "rm_qrcode_content"),
                      ("Several codes", "rm_qrcode_split"), ("Text", "rm_qrcode_text")):
        game.tap(text=tab, index=0)
        game.expect_room(room)


def test_typing_makes_another_code(game):
    game.expect_text("Version 3, 29 x 29")
    game.type("\b" * 60 + "HELLO")
    game.expect("obj_qrcode_text.text", "==", "HELLO")
    game.expect("obj_qrcode_text.code.version", "==", 1)
    game.expect_text("5 capitals")


def test_more_error_correction_makes_a_bigger_code(game):
    before = game.get("obj_qrcode_text.code.size")
    game.tap(text="High 30%")
    game.expect("obj_qrcode_text.code.size", ">", before)
    game.expect_text("level High")


def test_micro_code_for_a_short_text(game):
    game.type("\b" * 60 + "123")
    game.tap(text="Micro QR when it fits")
    game.expect("obj_qrcode_text.code.micro", "==", True)
    game.expect_text("Micro QR M")


def test_the_number_of_codes_follows_the_slider(game):
    game.go_to("rm_qrcode_split")
    game.expect("obj_qrcode_split.count", "==", 6)
    left, width, y = 70, 270, 300 + 34                      # where the demo draws its slider
    game.drag(x=left + width * (6 - 2) / 14, y=y, to=(left + width, y), space="gui")
    game.expect("obj_qrcode_split.count", "==", 16)
    game.expect_text("in 16 codes")


def test_a_bad_style_is_told(game):
    """Pale colours can't be scanned: the demo must warn"""
    game.go_to("rm_qrcode_style")
    game.tap(text="Pale")
    game.expect("obj_qrcode_style.colours", "==", 3)
    game.expect_text("contrast")


def test_the_wifi_code_looks_as_before(game):
    game.go_to("rm_qrcode_content")
    game.tap(text="Wi-Fi")
    game.expect_text("WIFI:")
    game.pointer("move", x=5, y=700, space="gui")
    game.expect_picture("wifi.png")
