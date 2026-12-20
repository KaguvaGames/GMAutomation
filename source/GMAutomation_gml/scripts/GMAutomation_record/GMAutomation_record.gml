// GMAutomation, recording: what the player does, frame by frame, and playing it again. A recording starts with a room or
// the game starting afresh, a fixed seed for random() and a clock that moves the same for every frame, so the game lives
// through the same frames again. Every half second both note where every instance is; the first difference is reported.

/// @ignore
function __gma_recorder()
{
    static _r = undefined;
    if (_r == undefined) _r = { on: false, from: 0, rooms: 0, waiting: false, steps: [], checks: [], last: undefined, playing: false, play_frames: 0, play_checks: [], wrong: undefined, compared: 0, done: false, before_clock: 0 };
    return _r;
}

/// @ignore
function __gma_record_reset()
{
    var _r = __gma_recorder();
    _r.on = false;
    _r.playing = false;
    _r.waiting = false;
    _r.done = false;
    _r.steps = [];
    _r.checks = [];
}

/// @ignore What all inputs are now
function __gma_record_state()
{
    return { px: array_create(5, 0), py: array_create(5, 0), buttons: array_create(5, 0), keys: ds_map_create(), typed: keyboard_string, pads: array_create(12, undefined) };
}

/// @ignore Gets the game to the same beginning: seed, clock, room
function __gma_begin_again(_c)
{
    var _a = __gma(), _r = __gma_recorder(), _seed = __gma_arg_number(_c, "seed", 1, 0, 4294967295), _what = __gma_arg(_c, "restart", "room"), _name = __gma_arg(_c, "room");
    if (!AUTOMATION_HOOKS) throw "recording needs the configuration Automation (see GMAutomation_hooks)";
    if (_name != undefined && asset_get_type(string(_name)) != asset_room) throw "there is no room called " + string(_name);
    __gma_pause_set(false);
    __gma_input_reset();
    _a.seed = _seed;
    random_set_seed(_seed);
    _a.fixed_clock = __gma_arg_number(_c, "clock", 1000000 / game_get_speed(gamespeed_fps), 0, 1000000);
    _a.clock_at = 1000000;
    keyboard_string = "";
    keyboard_lastchar = "";
    _r.waiting = _what != "none";
    _r.rooms = _a.rooms_started;
    _r.from = _a.frame + 1;
    if (_what == "game") game_restart();
    else if (_what == "room") { if (_name != undefined) room_goto(asset_get_index(string(_name))); else room_restart(); }
}

/// @ignore
function __gma_do_record(_c)
{
    var _r = __gma_recorder();
    if (_r.on || _r.playing) throw "a recording is already running";
    __gma_begin_again(_c);
    _r.on = true;
    _r.steps = [];
    _r.checks = [];
    _r.last = __gma_record_state();
    return true;
}

/// @ignore
function __gma_do_record_stop(_c)
{
    var _a = __gma(), _r = __gma_recorder();
    if (!_r.on) throw "no recording is running";
    _r.on = false;
    var _out = __gma_object(["frames", _a.frame - _r.from, "clock", _a.fixed_clock, "window", [window_get_width(), window_get_height()], "picture", __gma_picture(), "steps", new __GmaRaw(__gma_json(_r.steps, 4, 2000000)), "checks", new __GmaRaw(__gma_json(_r.checks, 4, 1000000))]);
    _a.fixed_clock = 0;
    _a.seed = undefined;
    _r.steps = [];
    _r.checks = [];
    return _out;
}

/// @ignore
function __gma_do_replay(_c)
{
    var _a = __gma(), _r = __gma_recorder(), _steps = json_parse(string(__gma_arg(_c, "steps", "[]"))), _list = [], _size = json_parse(string(__gma_arg(_c, "window", "[]"))), _old = json_parse(string(__gma_arg(_c, "picture", "[]"))), _new = __gma_picture();
    if (_r.on || _r.playing) throw "a recording is already running";
    if (!is_array(_steps)) throw "steps must be a list";
    var _sx = array_length(_size) == 2 && _size[0] > 0 ? window_get_width() / _size[0] : 1, _sy = array_length(_size) == 2 && _size[1] > 0 ? window_get_height() / _size[1] : 1;
    // the game's picture inside the window: a phone of another shape has bars at its sides
    if (array_length(_old) != 4 || _old[2] <= 0 || _old[3] <= 0) { _old = [0, 0, 1, 1]; _new = [0, 0, _sx, _sy]; }
    for (var _i = 0; _i < array_length(_steps); _i++)
    {
        var _s = _steps[_i];
        if (!is_array(_s) || array_length(_s) < 2 || !is_array(_s[1])) throw "step " + string(_i) + " isn't a step";
        if (_s[1][0] == "p") { _s[1][2] = _new[0] + (_s[1][2] - _old[0]) / _old[2] * _new[2]; _s[1][3] = _new[1] + (_s[1][3] - _old[1]) / _old[3] * _new[3]; }
        array_push(_list, _s);
    }
    _r.play_checks = json_parse(string(__gma_arg(_c, "checks", "[]")));
    _r.play_frames = __gma_arg_number(_c, "frames", 0, 0, 100000000);
    __gma_begin_again(_c);
    __gma_input().only = true;
    __gma_input_add(_list);
    _r.playing = true;
    _r.wrong = undefined;
    _r.compared = 0;
    __gma_later(_c, function(_w)
    {
        var _r = __gma_recorder(), _a = __gma();
        if (_a.frame - _r.from < _r.play_frames) return undefined;
        var _out = __gma_object(["frames", _r.play_frames, "compared", _r.compared, "wrong", _r.wrong]);
        _r.playing = false;
        __gma_input_reset();
        _a.fixed_clock = 0;
        _a.seed = undefined;
        return _out;
    });
}

/// @ignore Where every instance is, as one short text
function __gma_picture_of_all()
{
    var _b = buffer_create(1024, buffer_grow, 1), _n = 0;
    buffer_write(_b, buffer_text, room_get_name(room));
    with (all)
    {
        if (object_index == obj_automation) continue;
        buffer_write(_b, buffer_text, object_get_name(object_index));
        buffer_write(_b, buffer_s32, round(clamp(x, -10000000, 10000000) * 100));
        buffer_write(_b, buffer_s32, round(clamp(y, -10000000, 10000000) * 100));
        _n++;
    }
    var _h = buffer_md5(_b, 0, buffer_tell(_b));
    buffer_delete(_b);
    return [string_copy(_h, 1, 12), _n];
}

/// @ignore At the end of every frame
function __gma_record_frame()
{
    var _a = __gma(), _r = __gma_recorder(), _f = _a.frame - _r.from;
    if (!_r.on && !_r.playing) return;
    if (_f < 0) return;
    if (_f mod 30 == 0)
    {
        var _now = __gma_picture_of_all();
        if (_r.on) array_push(_r.checks, [_f, _now[0], _now[1]]);
        else if (_r.wrong == undefined)
        {
            var _k = _f div 30;
            if (_k < array_length(_r.play_checks))
            {
                _r.compared++;
                if (_r.play_checks[_k][1] != _now[0]) _r.wrong = [_f, _now[1], _r.play_checks[_k][2]];
            }
        }
    }
    if (!_r.on) return;
    if (array_length(_r.steps) > 500000) return;
    var _l = _r.last, _s = _r.steps;
    for (var _d = 0; _d < 5; _d++)
    {
        var _x = __gma_place(_d, "window", 0), _y = __gma_place(_d, "window", 1);
        if (_x != _l.px[_d] || _y != _l.py[_d])
        {
            array_push(_s, [_f, ["p", _d, _x, _y]]);
            _l.px[_d] = _x;
            _l.py[_d] = _y;
        }
        for (var _b = 1; _b <= 3; _b++)
        {
            var _is = __gma_button(_d, _b, 0) || __gma_button(_d, _b, 1), _was = (_l.buttons[_d] & (1 << _b)) != 0;
            if (_is == _was) continue;
            array_push(_s, [_f, ["b", _d, _b, _is ? 1 : 0]]);
            _l.buttons[_d] = _is ? _l.buttons[_d] | (1 << _b) : _l.buttons[_d] & ~(1 << _b);
        }
    }
    for (var _k = 8; _k < 223; _k++)
    {
        var _is = __gma_key(_k, 0) || __gma_key(_k, 1), _was = _l.keys[? _k] == true;
        if (_is == _was) continue;
        array_push(_s, [_f, ["k", _k, _is ? 1 : 0]]);
        _l.keys[? _k] = _is;
    }
    if (automation_hook_mouse_wheel_up()) array_push(_s, [_f, ["w", 1]]);
    if (automation_hook_mouse_wheel_down()) array_push(_s, [_f, ["w", -1]]);
    var _t = keyboard_string, _o = _l.typed;
    if (_t != _o)
    {
        // what was added. A game that empties keyboard_string itself empties it again when the recording is played
        if (_o != "" && string_copy(_t, 1, string_length(_o)) == _o) _t = string_delete(_t, 1, string_length(_o));
        else if (string_length(_t) == string_length(_o) - 1 && string_copy(_o, 1, string_length(_t)) == _t) _t = chr(8);
        if (_t != "") array_push(_s, [_f, ["t", _t]]);
        _l.typed = keyboard_string;
    }
    for (var _d = 0; _d < 12; _d++)
    {
        var _on = automation_hook_gamepad_is_connected(_d), _q = _l.pads[_d];
        if (_q == undefined)
        {
            if (!_on) continue;
            _q = { on: false, values: array_create(20, 0) };
            _l.pads[_d] = _q;
        }
        if (_on != _q.on) { array_push(_s, [_f, ["c", _d, _on ? 1 : 0]]); _q.on = _on; }
        if (!_on) continue;
        static _buttons = [gp_face1, gp_face2, gp_face3, gp_face4, gp_shoulderl, gp_shoulderr, gp_shoulderlb, gp_shoulderrb, gp_select, gp_start, gp_stickl, gp_stickr, gp_padu, gp_padd, gp_padl, gp_padr];
        static _axes = [gp_axislh, gp_axislv, gp_axisrh, gp_axisrv];
        for (var _b = 0; _b < 20; _b++)
        {
            var _v = _b < 16 ? automation_hook_gamepad_button_value(_d, _buttons[_b]) : automation_hook_gamepad_axis_value(_d, _axes[_b - 16]);
            if (_v == _q.values[_b]) continue;
            array_push(_s, [_f, _b < 16 ? ["g", _d, _b, _v] : ["a", _d, _b - 16, _v]]);
            _q.values[_b] = _v;
        }
    }
}
