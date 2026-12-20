"""Writes scripts/GMAutomation_hooks: the macros of the configuration "Automation".

    python tools/make_hooks.py [configuration name]
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONFIG = sys.argv[1] if len(sys.argv) > 1 else "Automation"

# "()" after a name: a variable of GameMaker, not a function
NAMES = """
mouse_x() mouse_y() device_mouse_x device_mouse_y device_mouse_raw_x device_mouse_raw_y device_mouse_x_to_gui device_mouse_y_to_gui
device_mouse_check_button device_mouse_check_button_pressed device_mouse_check_button_released
mouse_check_button mouse_check_button_pressed mouse_check_button_released mouse_wheel_up mouse_wheel_down mouse_clear
window_mouse_get_x window_mouse_get_y
keyboard_check keyboard_check_pressed keyboard_check_released keyboard_check_direct keyboard_clear io_clear
gamepad_is_supported gamepad_get_device_count gamepad_is_connected gamepad_get_description gamepad_button_count gamepad_axis_count
gamepad_button_check gamepad_button_check_pressed gamepad_button_check_released gamepad_button_value gamepad_axis_value
window_has_focus
get_timer current_time() delta_time() randomise randomize
show_debug_message
instance_deactivate_all instance_deactivate_region
draw_text draw_text_ext draw_text_transformed draw_text_color draw_text_colour draw_text_ext_color draw_text_ext_colour
draw_text_transformed_color draw_text_transformed_colour
"""

text = '''// GMAutomation: what belongs to the configuration "%s" and to no other. Make a configuration with this name in
// GameMaker (top right, the name of the target, then Configurations). In every other configuration the lines below don't
// exist, and your game is compiled as if this file weren't there.
//
// The macros send the game's own calls through GMAutomation, so that a test can press, type and play without a change in
// your code. To leave a function alone, put // before its line. Another name for the configuration:
//     python tools/make_hooks.py <name>

#macro AUTOMATION_ENABLED false
#macro %s:AUTOMATION_ENABLED true
#macro AUTOMATION_HOOKS false
#macro %s:AUTOMATION_HOOKS true
''' % (CONFIG, CONFIG, CONFIG)

for line in NAMES.strip().split("\n"):
    text += "\n"
    for name in line.split():
        plain = name.replace("()", "")
        target = plain.replace("colour", "color").replace("randomize", "randomise")
        text += "#macro %s:%s automation_hook_%s%s\n" % (CONFIG, plain, target, "()" if name.endswith("()") else "")

path = os.path.join(ROOT, "source", "GMAutomation_gml", "scripts", "GMAutomation_hooks", "GMAutomation_hooks.gml")
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path, "w", encoding="utf-8", newline="\n") as f:
    f.write(text)
print("ok: %d functions" % len(NAMES.split()))
