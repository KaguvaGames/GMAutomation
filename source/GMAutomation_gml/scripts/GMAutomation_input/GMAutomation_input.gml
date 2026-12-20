// GMAutomation, input: pretended fingers, mouse, keys and gamepads. With the configuration "Automation" the game's own
// calls (mouse_check_button, device_mouse_x, keyboard_check, gamepad_button_check...) arrive here, see GMAutomation_hooks,
// and the events of objects (Left Pressed, Key Press...) are performed as the runner would.
// Everything is kept as a list of small steps with the frame in which the game sees them:
//   ["p", device, x, y]           a pointer moves, in pixels of the window
//   ["b", device, button, down]   a mouse button or a finger goes down (1) or up (0)
//   ["k", key, down]              a key
//   ["t", text]                   text arrives in keyboard_string
//   ["w", direction]              the mouse wheel: 1 up, -1 down
//   ["c", pad, connected]         a gamepad is plugged in or out
//   ["g", pad, button, value]     a gamepad button, 0 to 1
//   ["a", pad, axis, value]       a gamepad axis, -1 to 1

/// @ignore
function __gma_input()
{
    static _s = undefined;
    if (_s == undefined)
    {
        _s = {
            only: false,                        // the real input is ignored (while a recording is played)
            steps: [],                          // [frame, step, order], sorted by frame
            pointers: [], keys: ds_map_create(), pads: [], wheel: 0, used: false, over: [],
        };
        for (var _i = 0; _i < 5; _i++) array_push(_s.pointers, __gma_pointer_new());
        for (var _i = 0; _i < 12; _i++) array_push(_s.pads, __gma_pad_new());
    }
    return _s;
}

/// @ignore now and before: the buttons of this frame and of the one before, one bit each
function __gma_pointer_new() { return { on: false, wx: 0, wy: 0, exact: "", ex: 0, ey: 0, now: 0, before: 0 }; }

/// @ignore
function __gma_pad_new() { return { on: false, plugged: false, now: array_create(32, 0), before: array_create(32, 0), axes: array_create(8, 0) }; }

/// @ignore
function __gma_input_reset()
{
    var _s = __gma_input();
    if (!AUTOMATION_HOOKS)
    {
        var _keys = ds_map_keys_to_array(_s.keys);
        for (var _i = 0; _i < array_length(_keys); _i++) if (real(_s.keys[? _keys[_i]]) > 0) __gma_native_key(_keys[_i], false);
    }
    _s.only = false;
    _s.steps = [];
    ds_map_clear(_s.keys);
    _s.wheel = 0;
    _s.used = false;
    _s.over = [];
    for (var _i = 0; _i < 5; _i++) _s.pointers[_i] = __gma_pointer_new();
    for (var _i = 0; _i < 12; _i++) _s.pads[_i] = __gma_pad_new();
}

/// @ignore Adds steps: a list of [frames from now, step]. Returns the frame of the last one
function __gma_input_add(_list)
{
    var _s = __gma_input(), _from = __gma().frame + 1, _last = _from;
    for (var _i = 0; _i < array_length(_list); _i++)
    {
        array_push(_s.steps, [_from + _list[_i][0], _list[_i][1], array_length(_s.steps)]);
        _last = max(_last, _from + _list[_i][0]);
    }
    array_sort(_s.steps, function(_p, _q) { return _p[0] == _q[0] ? _p[2] - _q[2] : _p[0] - _q[0]; });
    for (var _i = 0; _i < array_length(_s.steps); _i++) _s.steps[_i][2] = _i;
    _s.used = true;
    return _last;
}

/// @ignore At the end of a frame: gets everything ready that the game will see in the next one
function __gma_input_frame()
{
    var _a = __gma(), _s = __gma_input();
    if (__gma_web()) gmautomation_js_frame();
    if (!_s.used) return;
    if (_a.paused && _a.steps <= 0)
    {
        // a frame that the game doesn't live through: what is planned waits one frame more
        for (var _i = 0; _i < array_length(_s.steps); _i++) _s.steps[_i][0]++;
        return;
    }
    _s.wheel = 0;
    for (var _i = 0; _i < 5; _i++) _s.pointers[_i].before = _s.pointers[_i].now;
    for (var _i = 0; _i < 12; _i++) if (_s.pads[_i].on) array_copy(_s.pads[_i].before, 0, _s.pads[_i].now, 0, 32);
    if (AUTOMATION_HOOKS)
    {
        var _keys = ds_map_keys_to_array(_s.keys);
        for (var _i = 0; _i < array_length(_keys); _i++)
        {
            if (real(_s.keys[? _keys[_i]]) & 1) _s.keys[? _keys[_i]] = 3; else ds_map_delete(_s.keys, _keys[_i]);
        }
    }
    var _n = 0;
    while (_n < array_length(_s.steps) && _s.steps[_n][0] <= _a.frame) { __gma_input_do(_s.steps[_n][1]); _n++; }
    if (_n > 0) array_delete(_s.steps, 0, _n);
}

/// @ignore
function __gma_input_do(_step)
{
    var _s = __gma_input();
    switch (_step[0])
    {
        case "p":
            var _p = _s.pointers[_step[1]];
            _p.on = true;
            _p.wx = _step[2];
            _p.wy = _step[3];
            _p.exact = array_length(_step) > 6 ? _step[4] : "";
            if (_p.exact != "") { _p.ex = _step[5]; _p.ey = _step[6]; }
            break;
        case "b":
            var _q = _s.pointers[_step[1]], _bit = 1 << _step[2];
            if (!_q.on) { _q.on = true; _q.wx = __gma_native_raw(_step[1], 0); _q.wy = __gma_native_raw(_step[1], 1); }
            _q.now = _step[3] ? (_q.now | _bit) : (_q.now & ~_bit);
            break;
        case "k":
            if (AUTOMATION_HOOKS)
            {
                var _was = real(_s.keys[? _step[1]] ?? 0);
                _s.keys[? _step[1]] = real((_was & 2) + (_step[2] ? 1 : 0));      // bit 0: down now, bit 1: down the frame before
                if (_step[2]) keyboard_lastkey = _step[1];
            }
            else
            {
                _s.keys[? _step[1]] = _step[2] ? 1 : 0;
                __gma_native_key(_step[1], _step[2]);
            }
            break;
        case "t":
            var _letters = __gma_letters(_step[1]);
            for (var _i = 0; _i < array_length(_letters); _i++)
            {
                var _c = _letters[_i];
                if (ord(_c) == 8) keyboard_string = __gma_drop_letter(keyboard_string);
                else keyboard_string += _c;
                keyboard_lastchar = _c;
            }
            break;
        case "w":
            _s.wheel = _step[1];
            break;
        case "c":
            var _g = _s.pads[_step[1]];
            _g.on = true;
            if (_g.plugged != bool(_step[2]))
            {
                _g.plugged = bool(_step[2]);
                var _m = ds_map_create();
                _m[? "event_type"] = _g.plugged ? "gamepad discovered" : "gamepad lost";
                _m[? "pad_index"] = _step[1];
                event_perform_async(ev_async_system_event, _m);
            }
            break;
        case "g":
            var _g1 = __gma_pad_button(_step[2]);
            _s.pads[_step[1]].on = true;
            if (_g1 >= 0) _s.pads[_step[1]].now[_g1] = _step[3];
            break;
        case "a":
            var _g2 = __gma_pad_axis(_step[2]);
            _s.pads[_step[1]].on = true;
            if (_g2 >= 0) _s.pads[_step[1]].axes[_g2] = _step[3];
            break;
    }
}

/// @ignore In the Begin Step: performs the events that objects have for the mouse and the keys
function __gma_input_events()
{
    var _a = __gma(), _s = __gma_input();
    if (!_s.used || (_a.paused && _a.steps <= 0)) return;
    var _p = _s.pointers[0];
    if (_p.on)
    {
        var _x = __gma_pointer_x(0, "room"), _y = __gma_pointer_y(0, "room");
        var _under = __gma_instances_at(_x, _y);
        for (var _i = 0; _i < array_length(_s.over); _i++)
        {
            if (array_get_index(_under, _s.over[_i]) < 0 && instance_exists(_s.over[_i])) __gma_perform(_s.over[_i], ev_mouse, ev_mouse_leave);
        }
        for (var _i = 0; _i < array_length(_under); _i++)
        {
            if (array_get_index(_s.over, _under[_i]) < 0) __gma_perform(_under[_i], ev_mouse, ev_mouse_enter);
        }
        _s.over = _under;
        var _held = [ev_left_button, ev_right_button, ev_middle_button];
        var _press = [ev_left_press, ev_right_press, ev_middle_press];
        var _release = [ev_left_release, ev_right_release, ev_middle_release];
        var _gheld = [ev_global_left_button, ev_global_right_button, ev_global_middle_button];
        var _gpress = [ev_global_left_press, ev_global_right_press, ev_global_middle_press];
        var _grelease = [ev_global_left_release, ev_global_right_release, ev_global_middle_release];
        for (var _b = 0; _b < 3; _b++)
        {
            var _bit = 1 << (_b + 1);
            var _is = (_p.now & _bit) != 0, _was = (_p.before & _bit) != 0;
            if (!_is && !_was) continue;
            for (var _i = 0; _i < array_length(_under); _i++)
            {
                if (_is) __gma_perform(_under[_i], ev_mouse, _held[_b]);
                if (_is && !_was) __gma_perform(_under[_i], ev_mouse, _press[_b]);
                if (_was && !_is) __gma_perform(_under[_i], ev_mouse, _release[_b]);
            }
            if (_is) __gma_perform(all, ev_mouse, _gheld[_b]);
            if (_is && !_was) __gma_perform(all, ev_mouse, _gpress[_b]);
            if (_was && !_is) __gma_perform(all, ev_mouse, _grelease[_b]);
        }
        if (_s.wheel != 0)
        {
            for (var _i = 0; _i < array_length(_under); _i++) __gma_perform(_under[_i], ev_mouse, _s.wheel > 0 ? ev_mouse_wheel_up : ev_mouse_wheel_down);
        }
    }
    if (!AUTOMATION_HOOKS) return;                  // the runner performs the events of the keys it was told about
    var _anypress = false, _anyhold = false, _anyrelease = false;
    var _list = ds_map_keys_to_array(_s.keys);
    array_sort(_list, true);
    for (var _i = 0; _i < array_length(_list); _i++)
    {
        var _k = _list[_i], _v = real(_s.keys[? _k] ?? 0);
        if (_v & 1) { _anyhold = true; __gma_perform(all, ev_keyboard, _k); }
        if (_v == 1) { _anypress = true; __gma_perform(all, ev_keypress, _k); }
        if (_v == 2) { _anyrelease = true; __gma_perform(all, ev_keyrelease, _k); }
    }
    if (_anyhold) __gma_perform(all, ev_keyboard, vk_anykey);
    if (_anypress) __gma_perform(all, ev_keypress, vk_anykey);
    if (_anyrelease) __gma_perform(all, ev_keyrelease, vk_anykey);
}

/// @ignore
function __gma_perform(_who, _type, _number)
{
    with (_who) if (object_index != obj_automation) event_perform(_type, _number);
}

/// @ignore The instances whose mask is at a point of the room
function __gma_instances_at(_x, _y)
{
    var _l = ds_list_create(), _out = [];
    with (obj_automation) instance_position_list(_x, _y, all, _l, false);
    for (var _i = 0; _i < ds_list_size(_l); _i++) array_push(_out, _l[| _i].id);
    ds_list_destroy(_l);
    return _out;
}

/// @ignore A key for GameMaker itself, when its functions aren't replaced
function __gma_native_key(_key, _down)
{
    if (_down) keyboard_key_press(_key); else keyboard_key_release(_key);
}

// --------------------------------------------------------------------------------------------------------------------
// Places: the window, the GUI layer and the room
// --------------------------------------------------------------------------------------------------------------------

/// @ignore Where the event that runs now draws
function __gma_space()
{
    return event_type == ev_draw && (event_number == ev_gui || event_number == ev_gui_begin || event_number == ev_gui_end) ? "gui" : "room";
}

/// @ignore The part of the window that the picture fills: [x, y, w, h]
function __gma_picture()
{
    var _r = application_get_position(), _w = _r[2] - _r[0], _h = _r[3] - _r[1];
    return _w > 0 && _h > 0 ? [_r[0], _r[1], _w, _h] : [0, 0, max(1, window_get_width()), max(1, window_get_height())];
}

/// @ignore The part of the window that the GUI layer fills. display_set_gui_maximise makes it the whole window, and only
/// the real mouse tells: its place in both
function __gma_gui_area()
{
    static _whole = false;
    var _p = __gma_picture();
    var _ww = max(1, window_get_width()), _wh = max(1, window_get_height());
    if (!__gma_web() && (abs(_p[2] - _ww) > 1 || abs(_p[3] - _wh) > 1))
    {
        var _rx = __gma_native_raw(0, 0), _ry = __gma_native_raw(0, 1), _gx = __gma_native_gui(0, 0), _gy = __gma_native_gui(0, 1);
        var _part = abs((_rx - _p[0]) / _p[2] * display_get_gui_width() - _gx) + abs((_ry - _p[1]) / _p[3] * display_get_gui_height() - _gy);
        var _all = abs(_rx / _ww * display_get_gui_width() - _gx) + abs(_ry / _wh * display_get_gui_height() - _gy);
        if (abs(_part - _all) > 2) _whole = _all < _part;
    }
    return _whole ? [0, 0, _ww, _wh] : _p;
}

/// @ignore The first view that is shown: undefined without views
function __gma_view()
{
    if (!view_enabled) return undefined;
    var _w = 0, _h = 0, _first = -1;
    for (var _i = 0; _i < 8; _i++)
    {
        if (!view_visible[_i]) continue;
        if (view_surface_id[_i] != -1 && surface_exists(view_surface_id[_i])) continue;
        if (_first < 0) _first = _i;
        _w = max(_w, view_xport[_i] + view_wport[_i]);
        _h = max(_h, view_yport[_i] + view_hport[_i]);
    }
    if (_first < 0 || _w <= 0 || _h <= 0) return undefined;
    var _c = view_camera[_first];
    return { cx: camera_get_view_x(_c), cy: camera_get_view_y(_c), cw: camera_get_view_width(_c), ch: camera_get_view_height(_c), turn: camera_get_view_angle(_c),
             qx: view_xport[_first], qy: view_yport[_first], qw: view_wport[_first], qh: view_hport[_first], all_w: _w, all_h: _h };
}

/// @ignore From a space ("room", "gui", "window") to pixels of the window: [x, y]
function __gma_to_window(_space, _x, _y)
{
    if (_space == "window") return [_x, _y];
    if (_space == "gui")
    {
        var _g = __gma_gui_area();
        return [_g[0] + _x / max(1, display_get_gui_width()) * _g[2], _g[1] + _y / max(1, display_get_gui_height()) * _g[3]];
    }
    var _p = __gma_picture(), _v = __gma_view();
    if (_v == undefined) return [_p[0] + _x / room_width * _p[2], _p[1] + _y / room_height * _p[3]];
    var _ox = _x - _v.cx - _v.cw / 2, _oy = _y - _v.cy - _v.ch / 2;
    if (_v.turn != 0)
    {
        var _tx = _ox * dcos(_v.turn) - _oy * dsin(_v.turn);
        _oy = _ox * dsin(_v.turn) + _oy * dcos(_v.turn);
        _ox = _tx;
    }
    return [_p[0] + (_v.qx + (_ox / _v.cw + 0.5) * _v.qw) / _v.all_w * _p[2], _p[1] + (_v.qy + (_oy / _v.ch + 0.5) * _v.qh) / _v.all_h * _p[3]];
}

/// @ignore From pixels of the window to a space
function __gma_from_window(_space, _x, _y)
{
    if (_space == "window") return [_x, _y];
    if (_space == "gui")
    {
        var _g = __gma_gui_area();
        return [(_x - _g[0]) / _g[2] * display_get_gui_width(), (_y - _g[1]) / _g[3] * display_get_gui_height()];
    }
    var _p = __gma_picture(), _v = __gma_view();
    var _fx = (_x - _p[0]) / _p[2], _fy = (_y - _p[1]) / _p[3];
    if (_v == undefined) return [_fx * room_width, _fy * room_height];
    var _ox = ((_fx * _v.all_w - _v.qx) / _v.qw - 0.5) * _v.cw, _oy = ((_fy * _v.all_h - _v.qy) / _v.qh - 0.5) * _v.ch;
    if (_v.turn != 0)
    {
        var _tx = _ox * dcos(-_v.turn) - _oy * dsin(-_v.turn);
        _oy = _ox * dsin(-_v.turn) + _oy * dcos(-_v.turn);
        _ox = _tx;
    }
    return [_v.cx + _v.cw / 2 + _ox, _v.cy + _v.ch / 2 + _oy];
}

/// @ignore Where a pretended pointer is, in a space
function __gma_pointer_x(_device, _space)
{
    var _p = __gma_input().pointers[_device];
    return _p.exact == _space ? _p.ex : __gma_from_window(_space, _p.wx, _p.wy)[0];
}

/// @ignore
function __gma_pointer_y(_device, _space)
{
    var _p = __gma_input().pointers[_device];
    return _p.exact == _space ? _p.ey : __gma_from_window(_space, _p.wx, _p.wy)[1];
}

// --------------------------------------------------------------------------------------------------------------------
// GameMaker's own functions. Their names are replaced in the whole project, also here, so they are asked for by name.
// The browser's runner has no names to ask for: there GMAutomation.js listens to the page itself.
// --------------------------------------------------------------------------------------------------------------------

/// @ignore
function __gma_native()
{
    static _n = undefined;
    if (_n == undefined)
    {
        _n = {};
        if (!__gma_web())
        {
            var _names = ["get_timer", "device_mouse_x", "device_mouse_y", "device_mouse_raw_x", "device_mouse_raw_y", "device_mouse_x_to_gui", "device_mouse_y_to_gui",
                          "device_mouse_check_button", "device_mouse_check_button_pressed", "device_mouse_check_button_released", "mouse_wheel_up", "mouse_wheel_down", "mouse_clear",
                          "keyboard_check", "keyboard_check_pressed", "keyboard_check_released", "keyboard_check_direct", "keyboard_clear", "io_clear",
                          "gamepad_is_supported", "gamepad_get_device_count", "gamepad_is_connected", "gamepad_get_description", "gamepad_button_check", "gamepad_button_check_pressed",
                          "gamepad_button_check_released", "gamepad_button_value", "gamepad_axis_value", "gamepad_button_count", "gamepad_axis_count",
                          "window_has_focus", "randomise"];
            for (var _i = 0; _i < array_length(_names); _i++) _n[$ "f_" + _names[_i]] = method(undefined, asset_get_index(_names[_i]));
        }
    }
    return _n;
}

/// @ignore Microseconds of the real clock
function __gma_us()
{
    static _web = __gma_web();
    static _clock = _web ? undefined : __gma_native().f_get_timer;
    return _web ? gmautomation_js_clock() : _clock();
}

/// @ignore The real pointer, in pixels of the window. _axis 0: x, 1: y
function __gma_native_raw(_device, _axis)
{
    if (__gma_web()) return gmautomation_js_pointer(_device, _axis);
    return _axis == 0 ? __gma_native().f_device_mouse_raw_x(_device) : __gma_native().f_device_mouse_raw_y(_device);
}

/// @ignore
function __gma_native_gui(_device, _axis)
{
    if (__gma_web()) return __gma_from_window("gui", gmautomation_js_pointer(_device, 0), gmautomation_js_pointer(_device, 1))[_axis];
    return _axis == 0 ? __gma_native().f_device_mouse_x_to_gui(_device) : __gma_native().f_device_mouse_y_to_gui(_device);
}

/// @ignore _what 0: down, 1: pressed in this frame, 2: released in this frame
function __gma_native_button(_device, _button, _what)
{
    if (__gma_web()) return bool(gmautomation_js_button(_device, _button, _what));
    switch (_what)
    {
        case 0: return __gma_native().f_device_mouse_check_button(_device, _button);
        case 1: return __gma_native().f_device_mouse_check_button_pressed(_device, _button);
    }
    return __gma_native().f_device_mouse_check_button_released(_device, _button);
}

/// @ignore
function __gma_native_key_check(_key, _what)
{
    if (__gma_web()) return bool(gmautomation_js_key(_key, _what));
    switch (_what)
    {
        case 0: return __gma_native().f_keyboard_check(_key);
        case 1: return __gma_native().f_keyboard_check_pressed(_key);
    }
    return __gma_native().f_keyboard_check_released(_key);
}

// --------------------------------------------------------------------------------------------------------------------
// What the game's calls become
// --------------------------------------------------------------------------------------------------------------------

/// @ignore _b: mb_left 1, mb_right 2, mb_middle 3, mb_any -1, mb_none 0
function __gma_button(_device, _b, _what)
{
    var _s = __gma_input(), _p = _device >= 0 && _device < 5 ? _s.pointers[_device] : undefined;
    if (_p != undefined && (_p.on || _s.only))
    {
        var _now = _p.now, _was = _p.before;
        if (_b == mb_none) return _what == 0 ? _now == 0 : false;
        if (_b != mb_any)
        {
            _now = _now & (1 << _b);
            _was = _was & (1 << _b);
        }
        switch (_what)
        {
            case 0: return _now != 0;
            case 1: return _now != 0 && _was == 0;
        }
        return _now == 0 && _was != 0;
    }
    return __gma_native_button(_device, _b, _what);
}

/// @ignore
function __gma_place(_device, _space, _axis)
{
    var _s = __gma_input(), _p = _device >= 0 && _device < 5 ? _s.pointers[_device] : undefined;
    if (_p != undefined && (_p.on || _s.only)) return _axis == 0 ? __gma_pointer_x(_device, _space) : __gma_pointer_y(_device, _space);
    if (_space == "window") return __gma_native_raw(_device, _axis);
    if (_space == "gui") return __gma_native_gui(_device, _axis);
    if (__gma_web()) return __gma_from_window("room", gmautomation_js_pointer(_device, 0), gmautomation_js_pointer(_device, 1))[_axis];
    return _axis == 0 ? __gma_native().f_device_mouse_x(_device) : __gma_native().f_device_mouse_y(_device);
}

/// @ignore
function __gma_key(_key, _what)
{
    var _s = __gma_input();
    if (_s.used && ds_map_size(_s.keys) > 0)
    {
        if (_key == vk_anykey || _key == vk_nokey)
        {
            var _hit = false, _keys = ds_map_values_to_array(_s.keys);
            for (var _i = 0; _i < array_length(_keys); _i++)
            {
                var _q = real(_keys[_i]);
                if ((_what == 0 && (_q & 1) != 0) || (_what == 1 && _q == 1) || (_what == 2 && _q == 2)) _hit = true;
            }
            if (_hit) return _key == vk_anykey;
        }
        else
        {
            var _v = real(_s.keys[? _key] ?? 0);
            if ((_what == 0 && (_v & 1) != 0) || (_what == 1 && _v == 1) || (_what == 2 && _v == 2)) return true;
        }
    }
    if (_s.only) return _key == vk_nokey && _what == 0;
    return __gma_native_key_check(_key, _what);
}

/// @ignore
function __gma_drop_letter(_text)
{
    var _l = __gma_letters(_text), _out = "";        // in a browser string_length and string_copy count an emoji differently
    for (var _i = 0; _i < array_length(_l) - 1; _i++) _out += _l[_i];
    return _out;
}

/// @ignore The letters of a text. A browser's string_char_at gives an emoji in two halves
function __gma_letters(_text)
{
    var _out = [], _half = "";
    for (var _i = 1; _i <= string_length(_text); _i++)
    {
        var _c = string_char_at(_text, _i);
        if (_c == "") continue;
        if (_half != "") { _c = _half + _c; _half = ""; }
        else if (ord(_c) >= 0xD800 && ord(_c) < 0xDC00) { _half = _c; continue; }
        array_push(_out, _c);
    }
    return _out;
}

/// A game may put all instances to sleep, but the one that talks to the tool must stay awake
function automation_hook_instance_deactivate_all(_notme)
{
    var _me = __gma_caller(self);
    with (all) if (object_index != obj_automation && !(_notme && id == _me)) instance_deactivate_object(id);
}

function automation_hook_instance_deactivate_region(_x, _y, _w, _h, _inside, _notme)
{
    var _me = __gma_caller(self), _r = _x + _w, _d = _y + _h;
    with (all)
    {
        if (object_index == obj_automation || (_notme && id == _me)) continue;
        var _box = sprite_index >= 0 || mask_index >= 0;        // without a sprite the place counts
        var _in = _box ? bbox_right >= _x && bbox_left <= _r && bbox_bottom >= _y && bbox_top <= _d : x >= _x && x <= _r && y >= _y && y <= _d;
        if (_in == bool(_inside)) instance_deactivate_object(id);
    }
}

/// @ignore The instance that called, or noone for a struct
function __gma_caller(_self)
{
    if (is_struct(_self)) return noone;
    try { return _self.id; } catch (_e) { return noone; }
}

function automation_hook_mouse_x() { return __gma_place(0, "room", 0); }
function automation_hook_mouse_y() { return __gma_place(0, "room", 1); }
function automation_hook_device_mouse_x(_d) { return __gma_place(_d, "room", 0); }
function automation_hook_device_mouse_y(_d) { return __gma_place(_d, "room", 1); }
function automation_hook_device_mouse_raw_x(_d) { return __gma_place(_d, "window", 0); }
function automation_hook_device_mouse_raw_y(_d) { return __gma_place(_d, "window", 1); }
function automation_hook_device_mouse_x_to_gui(_d) { return __gma_place(_d, "gui", 0); }
function automation_hook_device_mouse_y_to_gui(_d) { return __gma_place(_d, "gui", 1); }
function automation_hook_device_mouse_check_button(_d, _b) { return __gma_button(_d, _b, 0); }
function automation_hook_device_mouse_check_button_pressed(_d, _b) { return __gma_button(_d, _b, 1); }
function automation_hook_device_mouse_check_button_released(_d, _b) { return __gma_button(_d, _b, 2); }
function automation_hook_mouse_check_button(_b) { return __gma_button(0, _b, 0); }
function automation_hook_mouse_check_button_pressed(_b) { return __gma_button(0, _b, 1); }
function automation_hook_mouse_check_button_released(_b) { return __gma_button(0, _b, 2); }
function automation_hook_window_mouse_get_x() { return __gma_place(0, "window", 0); }
function automation_hook_window_mouse_get_y() { return __gma_place(0, "window", 1); }

function automation_hook_mouse_wheel_up()
{
    var _s = __gma_input();
    if (_s.wheel > 0) return true;
    if (_s.only) return false;
    return __gma_web() ? gmautomation_js_wheel() > 0 : __gma_native().f_mouse_wheel_up();
}

function automation_hook_mouse_wheel_down()
{
    var _s = __gma_input();
    if (_s.wheel < 0) return true;
    if (_s.only) return false;
    return __gma_web() ? gmautomation_js_wheel() < 0 : __gma_native().f_mouse_wheel_down();
}

function automation_hook_mouse_clear(_b)
{
    var _p = __gma_input().pointers[0];
    _p.now = _b == mb_any ? 0 : _p.now & ~(1 << _b);
    _p.before = _b == mb_any ? 0 : _p.before & ~(1 << _b);
    if (__gma_web()) gmautomation_js_clear(0, _b); else __gma_native().f_mouse_clear(_b);
}

function automation_hook_keyboard_check(_k) { return __gma_key(_k, 0); }
function automation_hook_keyboard_check_pressed(_k) { return __gma_key(_k, 1); }
function automation_hook_keyboard_check_released(_k) { return __gma_key(_k, 2); }
function automation_hook_keyboard_check_direct(_k)
{
    if (__gma_web()) return __gma_key(_k, 0);
    var _s = __gma_input();
    return (real(_s.keys[? _k] ?? 0) & 1) != 0 || (!_s.only && __gma_native().f_keyboard_check_direct(_k));
}

function automation_hook_keyboard_clear(_k)
{
    ds_map_delete(__gma_input().keys, _k);
    if (__gma_web()) gmautomation_js_clear(1, _k); else __gma_native().f_keyboard_clear(_k);
}

function automation_hook_io_clear()
{
    var _s = __gma_input();
    ds_map_clear(_s.keys);
    for (var _i = 0; _i < 5; _i++)
    {
        _s.pointers[_i].now = 0;
        _s.pointers[_i].before = 0;
    }
    if (__gma_web()) gmautomation_js_clear(2, 0); else __gma_native().f_io_clear();
}

/// @ignore Buttons of a gamepad as 0 to 15, whatever numbers the runner gives them
function __gma_pad_button(_b)
{
    static _list = [gp_face1, gp_face2, gp_face3, gp_face4, gp_shoulderl, gp_shoulderr, gp_shoulderlb, gp_shoulderrb, gp_select, gp_start, gp_stickl, gp_stickr, gp_padu, gp_padd, gp_padl, gp_padr];
    var _i = array_get_index(_list, _b);
    return _i >= 0 ? _i : (_b >= 0 && _b < 32 ? _b : -1);
}

/// @ignore
function __gma_pad_axis(_x)
{
    switch (_x)
    {
        case gp_axislh: return 0;
        case gp_axislv: return 1;
        case gp_axisrh: return 2;
        case gp_axisrv: return 3;
    }
    return _x >= 0 && _x < 8 ? _x : -1;
}

/// @ignore The pretended gamepad in a slot, or undefined: then the real one answers
function __gma_pad(_slot)
{
    var _s = __gma_input();
    if (_slot < 0 || _slot > 11) return undefined;
    return _s.pads[_slot].on || _s.only ? _s.pads[_slot] : undefined;
}

function automation_hook_gamepad_is_supported() { return __gma_web() || __gma_input().used || __gma_native().f_gamepad_is_supported(); }
function automation_hook_gamepad_get_device_count() { return __gma_web() ? 12 : max(__gma_native().f_gamepad_get_device_count(), __gma_input().used ? 12 : 0); }
function automation_hook_gamepad_is_connected(_d)
{
    var _g = __gma_pad(_d);
    if (_g != undefined) return _g.plugged;
    return __gma_web() ? gmautomation_js_pad(_d, 0, 0) > 0 : __gma_native().f_gamepad_is_connected(_d);
}
function automation_hook_gamepad_get_description(_d)
{
    var _g = __gma_pad(_d);
    if (_g != undefined) return _g.plugged ? "GMAutomation gamepad" : "";
    return __gma_web() ? "gamepad" : __gma_native().f_gamepad_get_description(_d);
}
function automation_hook_gamepad_button_count(_d)
{
    var _g = __gma_pad(_d);
    if (_g != undefined) return _g.plugged ? 16 : 0;
    return __gma_web() ? 16 : __gma_native().f_gamepad_button_count(_d);
}
function automation_hook_gamepad_axis_count(_d)
{
    var _g = __gma_pad(_d);
    if (_g != undefined) return _g.plugged ? 4 : 0;
    return __gma_web() ? 4 : __gma_native().f_gamepad_axis_count(_d);
}
function automation_hook_gamepad_button_value(_d, _b)
{
    var _g = __gma_pad(_d), _i = __gma_pad_button(_b);
    if (_g != undefined) return _i >= 0 ? _g.now[_i] : 0;
    return __gma_web() ? gmautomation_js_pad(_d, 1, _i) : __gma_native().f_gamepad_button_value(_d, _b);
}
function automation_hook_gamepad_button_check(_d, _b)
{
    var _g = __gma_pad(_d), _i = __gma_pad_button(_b);
    if (_g != undefined) return _i >= 0 && _g.now[_i] >= 0.5;
    return __gma_web() ? gmautomation_js_pad(_d, 1, _i) >= 0.5 : __gma_native().f_gamepad_button_check(_d, _b);
}
function automation_hook_gamepad_button_check_pressed(_d, _b)
{
    var _g = __gma_pad(_d), _i = __gma_pad_button(_b);
    if (_g != undefined) return _i >= 0 && _g.now[_i] >= 0.5 && _g.before[_i] < 0.5;
    return __gma_web() ? gmautomation_js_pad(_d, 2, _i) > 0 : __gma_native().f_gamepad_button_check_pressed(_d, _b);
}
function automation_hook_gamepad_button_check_released(_d, _b)
{
    var _g = __gma_pad(_d), _i = __gma_pad_button(_b);
    if (_g != undefined) return _i >= 0 && _g.now[_i] < 0.5 && _g.before[_i] >= 0.5;
    return __gma_web() ? gmautomation_js_pad(_d, 3, _i) > 0 : __gma_native().f_gamepad_button_check_released(_d, _b);
}
function automation_hook_gamepad_axis_value(_d, _x)
{
    var _g = __gma_pad(_d), _i = __gma_pad_axis(_x);
    if (_g != undefined) return _i >= 0 ? _g.axes[_i] : 0;
    return __gma_web() ? gmautomation_js_pad(_d, 4, _i) : __gma_native().f_gamepad_axis_value(_d, _x);
}

/// While a tool is connected the game believes that its window is in front: many games stop when it isn't
function automation_hook_window_has_focus()
{
    if (automation_is_connected()) return true;
    return __gma_web() ? bool(gmautomation_js_focus()) : __gma_native().f_window_has_focus();
}

// ---- the clock: real, or exactly the same time for every frame (clock command), so that a game that uses real time plays the same twice

function automation_hook_get_timer()
{
    var _a = __gma();
    return _a.fixed_clock > 0 ? _a.clock_at : __gma_us();
}

function automation_hook_current_time() { return automation_hook_get_timer() div 1000; }

function automation_hook_delta_time()
{
    var _a = __gma();
    return _a.fixed_clock > 0 ? _a.fixed_clock : _a.frame_us;
}

/// With a fixed seed (seed command) the dice fall the same way every time, also in games that call randomise
function automation_hook_randomise()
{
    var _a = __gma();
    if (_a.seed != undefined) { random_set_seed(_a.seed); return _a.seed; }
    if (__gma_web())
    {
        var _s = floor(__gma_us()) mod 2147483647;
        random_set_seed(_s);
        return _s;
    }
    return __gma_native().f_randomise();
}

// ---- what the game writes: the log, and the text on the screen

function automation_hook_show_debug_message(_text)
{
    _text = string(_text);
    __gma_print(_text);
    automation_log(_text);
}

/// @ignore Remembers a text that the game draws, and where
function __gma_text(_x, _y, _text, _sep, _w, _xs, _ys, _angle)
{
    var _a = __gma();
    if (_a.status != AutomationStatus.Connected || array_length(_a.texts_new) >= 500) return;
    _text = string(_text);
    if (_text == "") return;
    var _tw = string_width_ext(_text, _sep, _w) * _xs, _th = string_height_ext(_text, _sep, _w) * _ys;
    var _ha = draw_get_halign(), _va = draw_get_valign();
    var _cx = _ha == fa_center ? 0 : (_ha == fa_right ? -_tw / 2 : _tw / 2);       // the middle of the text, seen from x, y
    var _cy = _va == fa_middle ? 0 : (_va == fa_bottom ? -_th / 2 : _th / 2);
    var _m = matrix_transform_vertex(matrix_get(matrix_world), _x + _cx * dcos(_angle) + _cy * dsin(_angle), _y - _cx * dsin(_angle) + _cy * dcos(_angle), 0);
    array_push(_a.texts_new, [string_copy(_text, 1, 500), __gma_space(), _m[0] - abs(_tw) / 2, _m[1] - abs(_th) / 2, abs(_tw), abs(_th), draw_get_alpha()]);
}

function automation_hook_draw_text(_x, _y, _s)
{
    __gma_text(_x, _y, _s, -1, -1, 1, 1, 0);
    draw_text_ext_transformed(_x, _y, _s, -1, -1, 1, 1, 0);
}
function automation_hook_draw_text_ext(_x, _y, _s, _sep, _w)
{
    __gma_text(_x, _y, _s, _sep, _w, 1, 1, 0);
    draw_text_ext_transformed(_x, _y, _s, _sep, _w, 1, 1, 0);
}
function automation_hook_draw_text_transformed(_x, _y, _s, _xs, _ys, _r)
{
    __gma_text(_x, _y, _s, -1, -1, _xs, _ys, _r);
    draw_text_ext_transformed(_x, _y, _s, -1, -1, _xs, _ys, _r);
}
function automation_hook_draw_text_color(_x, _y, _s, _c1, _c2, _c3, _c4, _al)
{
    __gma_text(_x, _y, _s, -1, -1, 1, 1, 0);
    draw_text_ext_transformed_color(_x, _y, _s, -1, -1, 1, 1, 0, _c1, _c2, _c3, _c4, _al);
}
function automation_hook_draw_text_ext_color(_x, _y, _s, _sep, _w, _c1, _c2, _c3, _c4, _al)
{
    __gma_text(_x, _y, _s, _sep, _w, 1, 1, 0);
    draw_text_ext_transformed_color(_x, _y, _s, _sep, _w, 1, 1, 0, _c1, _c2, _c3, _c4, _al);
}
function automation_hook_draw_text_transformed_color(_x, _y, _s, _xs, _ys, _r, _c1, _c2, _c3, _c4, _al)
{
    __gma_text(_x, _y, _s, -1, -1, _xs, _ys, _r);
    draw_text_ext_transformed_color(_x, _y, _s, -1, -1, _xs, _ys, _r, _c1, _c2, _c3, _c4, _al);
}
