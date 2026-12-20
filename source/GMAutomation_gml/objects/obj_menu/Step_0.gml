if (device_mouse_check_button_pressed(0, mb_left))
{
    var _was = typing;
    typing = point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0), field[0], field[1], field[0] + field[2], field[1] + field[3]);
    if (typing && !_was) keyboard_string = global.player.title;
}
if (typing)
{
    if (string_length(keyboard_string) > 14) keyboard_string = string_copy(keyboard_string, 1, 14);
    global.player.title = keyboard_string;
    if (keyboard_check_pressed(vk_enter)) typing = false;
}
else if (keyboard_check_pressed(vk_enter) || gamepad_button_check_pressed(0, gp_start)) room_goto(rm_game);
