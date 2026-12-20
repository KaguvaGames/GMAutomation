frames++;
gui_at = [device_mouse_x_to_gui(0), device_mouse_y_to_gui(0)]; room_at = [mouse_x, mouse_y]; raw_at = [window_mouse_get_x(), window_mouse_get_y()];
if (mouse_check_button_pressed(mb_left)) { taps++; tap_at = [mouse_x, mouse_y]; held_frames = 0; path_seen = []; }
if (mouse_check_button(mb_left)) { held_frames++; array_push(path_seen, mouse_x); }
if (mouse_check_button_released(mb_left)) lab_count("release");
if (mouse_check_button_pressed(mb_right)) lab_count("right");
if (mouse_wheel_up()) wheel++;
if (mouse_wheel_down()) wheel--;
second = [device_mouse_check_button(1, mb_left) ? 1 : 0, device_mouse_x(1), device_mouse_y(1)];
if (device_mouse_check_button(0, mb_left) && device_mouse_check_button(1, mb_left)) lab_count("two_fingers");
for (var _k = 32; _k < 91; _k++) if (keyboard_check_pressed(_k)) lab_keys += chr(_k);
if (keyboard_check_pressed(vk_enter)) lab_keys += "!";
if (keyboard_check(vk_left)) lab_count("left_held");
if (keyboard_check_released(vk_left)) lab_count("left_released");
if (keyboard_check_pressed(vk_anykey)) lab_count("any_pressed");
typed = keyboard_string;
if (gamepad_is_connected(2)) pads++;
if (gamepad_button_check_pressed(2, gp_face1)) lab_count("pad_pressed");
if (gamepad_button_check_released(2, gp_face1)) lab_count("pad_released");
pad_value = gamepad_axis_value(2, gp_axislh);
time_a = get_timer(); time_b = current_time; step_us = delta_time; focus = window_has_focus();
if (array_length(dice) < 20) array_push(dice, irandom(1000000));
if (die_soon) { var _s = { }; show_debug_message(_s.this_is_missing + 1); }
if (nap) { instance_deactivate_region(0, 0, 1000, 720, false, true); instance_deactivate_all(true); instance_activate_region(0, 0, 1000, 720, true); }
