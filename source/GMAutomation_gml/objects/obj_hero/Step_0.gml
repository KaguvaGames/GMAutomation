var _dx = keyboard_check(vk_right) - keyboard_check(vk_left) + gamepad_axis_value(0, gp_axislh);
var _dy = keyboard_check(vk_down) - keyboard_check(vk_up) + gamepad_axis_value(0, gp_axislv);
if (mouse_check_button(mb_left) && device_mouse_y_to_gui(0) > 84 && point_distance(x, y, mouse_x, mouse_y) > 12)
{
    _dx = lengthdir_x(1, point_direction(x, y, mouse_x, mouse_y));
    _dy = lengthdir_y(1, point_direction(x, y, mouse_x, mouse_y));
}
x = clamp(x + clamp(_dx, -1, 1) * speed_now, 50, room_width - 50);
y = clamp(y + clamp(_dy, -1, 1) * speed_now, 60, room_height - 50);
if (safe > 0) safe--;
var _coin = instance_place(x, y, obj_coin);
if (_coin != noone) with (_coin) collect();
if (safe <= 0 && place_meeting(x, y, obj_enemy)) { safe = 90; obj_game.hearts--; automation_event("hurt", obj_game.hearts); }
camera_set_view_pos(view_camera[0], clamp(x - 640, 0, room_width - 1280), clamp(y - 360, 0, room_height - 720));
