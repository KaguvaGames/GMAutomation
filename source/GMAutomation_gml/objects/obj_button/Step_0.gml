var _x = device_mouse_x_to_gui(0), _y = device_mouse_y_to_gui(0);
var _over = point_in_rectangle(_x, _y, place[0], place[1], place[0] + place[2], place[1] + place[3]);
if (_over && device_mouse_check_button_pressed(0, mb_left)) held = true;
if (held && device_mouse_check_button_released(0, mb_left))
{
    held = false;
    if (_over) action();
}
