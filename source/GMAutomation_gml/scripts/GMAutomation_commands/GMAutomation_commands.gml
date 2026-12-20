// GMAutomation, the commands that a tool can give: docs/PROTOCOL.md describes each. There is no command that runs code:
// only what stands here, and the functions that the developer registered.

/// @ignore What a tool sent with a command
function __gma_arg(_c, _name, _default = undefined)
{
    if (_c.args == undefined || !ds_exists(_c.args, ds_type_map)) return _default;
    var _v = _c.args[? _name];
    return _v == undefined ? _default : _v;
}

/// @ignore A number that a tool sent, inside its limits
function __gma_arg_number(_c, _name, _default, _low, _high)
{
    var _v = __gma_arg(_c, _name, _default);
    if (!is_numeric(_v) || is_nan(_v)) throw _name + " must be a number";
    return clamp(real(_v), _low, _high);
}

/// @ignore Answers later: _try is called every frame until it returns something (or true). What it throws is the reason
/// why it isn't so yet, and becomes the answer when the time is over
function __gma_later(_c, _try, _extra = undefined)
{
    _c.later = true;
    var _ms = __gma_arg_number(_c, "timeout", 0, 0, 3600000);
    // the arguments are kept: their map is destroyed after this command
    var _args = ds_map_create();
    if (_c.args != undefined && ds_exists(_c.args, ds_type_map)) ds_map_copy(_args, _c.args);
    var _w = { c: { number: _c.number, args: _args, later: true, link: _c.link }, try_it: _try, until: __gma_us() + _ms * 1000, ms: _ms, extra: _extra, phase: 0, over: false };
    array_push(__gma().waits, _w);
    __gma_wait_check(_w);
}

/// @ignore
function __gma_wait_check(_w)
{
    if (_w.over) return;
    var _answer = undefined, _why = "";
    try { _answer = _w.try_it(_w); }
    catch (_e) { _why = __gma_error_text(_e); }
    if (_answer == undefined)
    {
        if (_why == "" || __gma_us() < _w.until) return;
        _w.over = true;
        _w.c.link.refuse(_w.c.number, _why + (_w.ms > 0 ? " (waited " + string_replace(string_format(_w.ms / 1000, 0, 1), ".0", "") + " s)" : ""));
    }
    else
    {
        _w.over = true;
        _w.c.link.reply(_w.c.number, _answer);
    }
    ds_map_destroy(_w.c.args);
}

/// @ignore Every frame
function __gma_waits_check()
{
    var _a = __gma(), _list = _a.waits;
    for (var _i = 0; _i < array_length(_list); _i++) if (_list[_i].c.link.ready) __gma_wait_check(_list[_i]);
    var _left = [];
    for (var _i = 0; _i < array_length(_a.waits); _i++) if (!_a.waits[_i].over) array_push(_left, _a.waits[_i]);
    _a.waits = _left;
}

/// @ignore Waits until the game has lived through everything that was planned
function __gma_until_done(_w)
{
    if (__gma().frame < _w.extra) return undefined;
    return true;
}

/// @ignore
function __gma_point_step(_device, _t) { return ["p", _device, _t[0], _t[1], _t[2], _t[3], _t[4]]; }

/// @ignore Does a command. Returns the answer, or throws the reason why not
function __gma_command(_name, _c)
{
    static _list = undefined;
    if (_list == undefined)
    {
        // name -> [function, true when it changes something]
        _list = ds_map_create();
        _list[? "status"] = [__gma_do_status, false];
        _list[? "rooms"] = [__gma_do_rooms, false];
        _list[? "layers"] = [__gma_do_layers, false];
        _list[? "objects"] = [__gma_do_objects, false];
        _list[? "instances"] = [__gma_do_instances, false];
        _list[? "get"] = [__gma_do_get, false];
        _list[? "set"] = [__gma_do_set, true];
        _list[? "globals"] = [__gma_do_globals, false];
        _list[? "screen"] = [__gma_do_screen, false];
        _list[? "find"] = [__gma_do_find, false];
        _list[? "wait"] = [__gma_do_wait, false];
        _list[? "screenshot"] = [__gma_do_screenshot, false];
        _list[? "log"] = [__gma_do_log, false];
        _list[? "events"] = [__gma_do_events, false];
        _list[? "stats"] = [__gma_do_stats, false];
        _list[? "functions"] = [__gma_do_functions, false];
        _list[? "call"] = [__gma_do_call, true];
        _list[? "tap"] = [__gma_do_tap, true];
        _list[? "drag"] = [__gma_do_drag, true];
        _list[? "pointer"] = [__gma_do_pointer, true];
        _list[? "wheel"] = [__gma_do_wheel, true];
        _list[? "key"] = [__gma_do_key, true];
        _list[? "type"] = [__gma_do_type, true];
        _list[? "pad"] = [__gma_do_pad, true];
        _list[? "release"] = [__gma_do_release, true];
        _list[? "pause"] = [__gma_do_pause, true];
        _list[? "resume"] = [__gma_do_resume, true];
        _list[? "step"] = [__gma_do_step, true];
        _list[? "speed"] = [__gma_do_speed, true];
        _list[? "clock"] = [__gma_do_clock, true];
        _list[? "seed"] = [__gma_do_seed, true];
        _list[? "room"] = [__gma_do_room, true];
        _list[? "restart"] = [__gma_do_restart, true];
        _list[? "record"] = [__gma_do_record, true];
        _list[? "record_stop"] = [__gma_do_record_stop, true];
        _list[? "replay"] = [__gma_do_replay, true];
        _list[? "quit"] = [__gma_do_quit, true];
    }
    var _entry = _list[? _name];
    if (_entry == undefined) throw "unknown command " + string_copy(_name, 1, 60);
    if (_entry[1] && __gma().read_only) throw "this game only lets a tool look (read_only)";
    var _do = _entry[0];
    return _do(_c);
}

// ---- looking

/// @ignore
function __gma_do_status(_c)
{
    var _a = __gma();
    return __gma_object(["frame", _a.frame, "room", room_get_name(room), "paused", _a.paused, "fps", game_get_speed(gamespeed_fps), "instances", instance_count,
                         "window", [window_get_width(), window_get_height()], "gui", [display_get_gui_width(), display_get_gui_height()], "seed", _a.seed, "clock", _a.fixed_clock,
                         "recording", __gma_recorder().on, "log", _a.log_number, "events", _a.event_number, "error", _a.error_text, "typed", string(keyboard_string)]);
}

/// @ignore
function __gma_do_rooms(_c)
{
    var _ids = asset_get_ids(asset_room), _names = [];
    for (var _i = 0; _i < array_length(_ids); _i++) array_push(_names, room_get_name(_ids[_i]));
    var _v = __gma_view();
    return __gma_object(["now", room_get_name(room), "size", [room_width, room_height], "view", _v == undefined ? undefined : [_v.cx, _v.cy, _v.cw, _v.ch], "all", _names], 4, 5000);
}

/// @ignore
function __gma_do_layers(_c)
{
    var _ids = layer_get_all(), _out = [];
    for (var _i = 0; _i < array_length(_ids); _i++)
    {
        var _l = _ids[_i];
        array_push(_out, __gma_object(["name", layer_get_name(_l), "depth", layer_get_depth(_l), "visible", bool(layer_get_visible(_l)), "x", layer_get_x(_l), "y", layer_get_y(_l), "elements", array_length(layer_get_all_elements(_l))]));
    }
    return _out;
}

/// @ignore How many instances each object has
function __gma_do_objects(_c)
{
    var _m = ds_map_create(), _names = [], _pairs = [];
    with (all)
    {
        if (object_index == obj_automation) continue;
        var _n = object_get_name(object_index);
        if (_m[? _n] == undefined) { array_push(_names, _n); _m[? _n] = 0; }
        _m[? _n]++;
    }
    array_sort(_names, true);
    for (var _i = 0; _i < array_length(_names); _i++) array_push(_pairs, _names[_i], _m[? _names[_i]]);
    ds_map_destroy(_m);
    return __gma_object(_pairs, 2, 5000);
}

/// @ignore
function __gma_do_instances(_c)
{
    var _list = __gma_select(_c), _from = __gma_arg_number(_c, "from", 0, 0, 1000000), _max = __gma_arg_number(_c, "max", 100, 0, 5000);
    var _vars = __gma_arg(_c, "vars") == undefined ? [] : json_parse(__gma_arg(_c, "vars")), _out = [];
    for (var _i = _from; _i < min(array_length(_list), _from + _max); _i++) array_push(_out, __gma_describe(_list[_i], _vars));
    return __gma_object(["count", array_length(_list), "list", _out], 12, 5000);
}

/// @ignore The instance or "global" that a get, set or wait talks about
function __gma_scope(_c)
{
    if (__gma_arg(_c, "scope") == "global") return "global";
    if (__gma_arg(_c, "object") == undefined && __gma_arg(_c, "id") == undefined && __gma_arg(_c, "name") == undefined) throw "whose variable? Give an object, an id, a name, or the scope global";
    var _list = __gma_select(_c), _n = array_length(_list), _index = __gma_arg(_c, "index");
    if (_n == 0) throw "there is no such instance (" + string(__gma_arg(_c, "object") ?? __gma_arg(_c, "name") ?? __gma_arg(_c, "id")) + ")";
    if (_index == undefined)
    {
        if (_n > 1) throw string(_n) + " instances fit: say which one with index, or add a condition";
        _index = 0;
    }
    if (_index < 0) _index += _n;
    if (_index >= _n || _index < 0) throw "there are only " + string(_n) + " instances";
    return _list[_index];
}

/// @ignore
function __gma_do_get(_c)
{
    var _from = __gma_scope(_c), _path = __gma_arg(_c, "path"), _items = __gma_arg_number(_c, "max", 200, 1, 20000);
    if (_path != undefined) return new __GmaRaw(__gma_json(__gma_read(_from, string(_path)), __gma_arg_number(_c, "depth", 6, 0, 20), _items));
    if (is_string(_from)) return __gma_globals("", _items);
    return __gma_object(["instance", __gma_describe(_from, []), "variables", __gma_variables(_from, _items)], 8, _items);
}

/// @ignore
function __gma_do_globals(_c) { return __gma_globals(string(__gma_arg(_c, "filter", "")), __gma_arg_number(_c, "max", 200, 1, 20000)); }

/// @ignore A value that a tool sent, as JSON text. kind "asset": the name of a sprite, a room, an object...
function __gma_value(_c, _name = "value")
{
    var _text = __gma_arg(_c, _name);
    if (_text == undefined || _text == "null") return undefined;
    var _v = json_parse(string(_text));
    if (__gma_arg(_c, "kind") != "asset") return _v;
    if (!is_string(_v) || asset_get_type(_v) == asset_unknown || asset_get_type(_v) == asset_script) throw "there is no asset called " + string(_v);
    return asset_get_index(_v);
}

/// @ignore
function __gma_do_set(_c)
{
    var _from = __gma_scope(_c), _path = string(__gma_arg(_c, "path", "")), _v = __gma_value(_c);
    __gma_change(_from, _path, _v);
    return true;
}

/// @ignore Everything that can be read or touched now: named things, and the texts
function __gma_do_screen(_c)
{
    var _a = __gma(), _things = [], _texts = [], _list = [];
    for (var _i = 0; _i < array_length(_a.elements); _i++)
    {
        var _e = _a.elements[_i];
        array_push(_things, __gma_thing_json(["element", _e[0], _e[6], _e[1], _e[2], _e[3], _e[4], _e[5], undefined]));
    }
    with (all) if (object_index != obj_automation && variable_instance_exists(id, "automation_tag")) array_push(_list, id);
    for (var _i = 0; _i < min(300, array_length(_list)); _i++) array_push(_things, __gma_thing_json(__gma_thing_of(_list[_i])));
    for (var _i = 0; _i < array_length(_a.texts); _i++)
    {
        var _t = _a.texts[_i];
        if (_t[6] > 0.02) array_push(_texts, ["text", "", _t[0], _t[1], _t[2], _t[3], _t[4], _t[5], undefined]);
    }
    _texts = __gma_things_once(_texts);
    for (var _i = 0; _i < array_length(_texts); _i++) _texts[_i] = __gma_thing_json(_texts[_i]);
    return __gma_object(["room", room_get_name(room), "things", _things, "texts", _texts], 12, 1000);
}

/// @ignore
function __gma_do_find(_c)
{
    var _list = __gma_things(_c), _out = [];
    for (var _i = 0; _i < min(500, array_length(_list)); _i++) array_push(_out, __gma_thing_json(_list[_i]));
    return _out;
}

/// @ignore Waits inside the game, every frame, so that nothing short is missed
function __gma_do_wait(_c)
{
    switch (__gma_arg(_c, "for"))
    {
        case "frames":
            __gma_later(_c, __gma_until_done, __gma().frame + __gma_arg_number(_c, "count", 1, 0, 1000000));
            return;
        case "variable":
            __gma_later(_c, function(_w)
            {
                var _v = __gma_read(__gma_scope(_w.c), string(__gma_arg(_w.c, "path", ""))), _op = __gma_arg(_w.c, "op", "=="), _b = __gma_value(_w.c);
                if (__gma_compare(_v, _op, _b)) return new __GmaRaw("{\"value\":" + __gma_json(_v) + "}");
                throw string(__gma_arg(_w.c, "path")) + " is " + string_copy(__gma_json(_v, 2, 10), 1, 200) + ", not " + _op + " " + string(__gma_arg(_w.c, "value", "null"));
            });
            return;
        case "count":
            __gma_later(_c, function(_w)
            {
                var _n = array_length(__gma_select(_w.c)), _op = __gma_arg(_w.c, "op", ">="), _b = real(__gma_arg(_w.c, "count", 1));
                if (__gma_compare(_n, _op, _b)) return __gma_object(["count", _n]);
                throw "there are " + string(_n) + " instances of " + string(__gma_arg(_w.c, "object") ?? __gma_arg(_w.c, "name") ?? "any object") + ", not " + _op + " " + string(_b);
            });
            return;
        case "thing":
            __gma_later(_c, function(_w)
            {
                var _list = __gma_things(_w.c), _what = string(__gma_arg(_w.c, "text") ?? __gma_arg(_w.c, "name") ?? __gma_arg(_w.c, "object"));
                if (__gma_arg(_w.c, "gone") == true)
                {
                    if (array_length(_list) == 0) return true;
                    throw _what + " is still there";
                }
                if (array_length(_list) > 0) return __gma_thing_json(_list[0]);
                throw _what + " isn't there";
            });
            return;
        case "room":
            __gma_later(_c, function(_w)
            {
                if (room_get_name(room) == __gma_arg(_w.c, "room")) return true;
                throw "the room is " + room_get_name(room) + ", not " + string(__gma_arg(_w.c, "room"));
            });
            return;
        case "event":
            __gma_later(_c, function(_w)
            {
                var _l = __gma().events, _since = __gma_arg(_w.c, "since", 0), _what = string(__gma_arg(_w.c, "event"));
                for (var _i = 0; _i < array_length(_l); _i++) if (_l[_i][0] > _since && _l[_i][2] == _what) return __gma_event_json(_l[_i]);
                throw "the event " + _what + " didn't come";
            });
            return;
        case "log":
            __gma_later(_c, function(_w)
            {
                var _l = __gma().log, _since = __gma_arg(_w.c, "since", 0), _what = string(__gma_arg(_w.c, "text"));
                for (var _i = 0; _i < array_length(_l); _i++) if (_l[_i][0] > _since && string_pos(_what, _l[_i][2]) > 0) return __gma_object(["number", _l[_i][0], "frame", _l[_i][1], "text", _l[_i][2]]);
                throw "the log doesn't say " + _what;
            });
            return;
    }
    throw "wait for what? variable, count, thing, room, event, log or frames";
}

/// @ignore
function __gma_do_screenshot(_c)
{
    _c.later = true;
    array_push(__gma().shots, { number: _c.number, link: _c.link, tries: 0 });
}

/// @ignore At the end of the drawing: the window as the player sees it, with the GUI
function __gma_shots_take()
{
    var _a = __gma(), _list = _a.shots, _n = array_length(_list);
    if (_n == 0 || !(event_type == ev_draw && event_number == ev_gui_end)) return;
    _a.shots = [];
    var _b = undefined;
    try
    {
        if (__gma_web())
        {
            draw_flush();
            _b = buffer_base64_decode(gmautomation_js_shot());
        }
        else
        {
            var _file = "gmautomation_shot.png";
            if (file_exists(_file)) file_delete(_file);
            screen_save(_file);
            _b = buffer_load(_file);
            file_delete(_file);
        }
        if (_b < 0 || buffer_get_size(_b) < 60)
        {
            if (_list[0].tries++ > 30) throw "this platform gave no picture";
            if (_b >= 0) buffer_delete(_b);
            _a.shots = array_concat(_list, _a.shots);   // a window that has just opened may have none yet
            return;
        }
        for (var _i = 0; _i < _n; _i++) _list[_i].link.reply(_list[_i].number, __gma_object(["size", [window_get_width(), window_get_height()]]), _b);
    }
    catch (_e)
    {
        for (var _i = 0; _i < _n; _i++) _list[_i].link.refuse(_list[_i].number, "no picture: " + __gma_error_text(_e));
    }
    if (_b != undefined && _b >= 0) buffer_delete(_b);
}

/// @ignore
function __gma_do_log(_c)
{
    var _l = __gma().log, _since = __gma_arg_number(_c, "since", 0, 0, infinity), _max = __gma_arg_number(_c, "max", 200, 1, 2000), _out = [];
    for (var _i = array_length(_l) - 1; _i >= 0 && array_length(_out) < _max; _i--) if (_l[_i][0] > _since) array_push(_out, _l[_i]);
    return array_reverse(_out);
}

/// @ignore
function __gma_event_json(_e) { return __gma_object(["number", _e[0], "frame", _e[1], "name", _e[2], "data", new __GmaRaw(_e[3])]); }

/// @ignore
function __gma_do_events(_c)
{
    var _l = __gma().events, _since = __gma_arg_number(_c, "since", 0, 0, infinity), _out = [];
    for (var _i = 0; _i < array_length(_l); _i++) if (_l[_i][0] > _since) array_push(_out, __gma_event_json(_l[_i]));
    return _out;
}

/// @ignore
function __gma_do_stats(_c)
{
    var _a = __gma(), _t = _a.frame_times, _n = array_length(_t), _sum = 0, _top = 0;
    for (var _i = 0; _i < _n; _i++)
    {
        _sum += _t[_i];
        _top = max(_top, _t[_i]);
    }
    var _pairs = ["fps", _sum > 0 ? 1000000 * _n / _sum : 0, "frame_ms", _sum / max(1, _n) / 1000, "frame_ms_max", _top / 1000, "frames", _n, "fps_real", fps_real, "instances", instance_count];
    if (!__gma_web())
    {
        try
        {
            var _m = debug_event("DumpMemory", true);
            if (is_struct(_m)) array_push(_pairs, "memory", _m[$ "totalUsed"], "memory_peak", _m[$ "peakUsage"]);
        }
        catch (_e) { }
    }
    return __gma_object(_pairs);
}

// ---- the functions that the developer registered

/// @ignore
function __gma_do_functions(_c)
{
    var _m = __gma().functions, _names = ds_map_keys_to_array(_m), _out = [];
    array_sort(_names, true);
    for (var _i = 0; _i < array_length(_names); _i++) array_push(_out, __gma_object(["name", _names[_i], "help", _m[? _names[_i]][1]]));
    return _out;
}

/// @ignore
function __gma_do_call(_c)
{
    var _name = string(__gma_arg(_c, "function", "")), _entry = __gma().functions[? _name], _args = __gma_arg(_c, "values") == undefined ? [] : json_parse(__gma_arg(_c, "values"));
    if (_entry == undefined) throw "no function is registered as " + string_copy(_name, 1, 60);
    if (!is_array(_args) || array_length(_args) > 8) throw "up to 8 values can be given";
    var _f = _entry[0];
    return new __GmaRaw(__gma_json(method_call(_f, _args), 8, 5000));
}

// ---- playing

/// @ignore Finds the target (again and again until the time is over), touches it, and answers when the game has seen it
function __gma_do_tap(_c)
{
    var _d = __gma_arg_number(_c, "device", 0, 0, 4), _b = __gma_arg_number(_c, "button", mb_left, 1, 3), _hold = __gma_arg_number(_c, "hold", 4, 1, 100000), _times = __gma_arg_number(_c, "times", 1, 1, 50);
    __gma_later(_c, function(_w)
    {
        if (_w.phase == 0)
        {
            var _e = _w.extra, _t = __gma_target(_w.c), _steps = [[0, __gma_point_step(_e[0], _t)]];
            for (var _i = 0; _i < _e[3]; _i++)
            {
                array_push(_steps, [1 + _i * (_e[2] + 3), ["b", _e[0], _e[1], 1]]);
                array_push(_steps, [1 + _i * (_e[2] + 3) + _e[2], ["b", _e[0], _e[1], 0]]);
            }
            _w.last = __gma_input_add(_steps);
            _w.at = _t;
            _w.phase = 1;
            return undefined;
        }
        if (__gma().frame < _w.last) return undefined;
        return __gma_object(["space", _w.at[2], "x", _w.at[3], "y", _w.at[4], "window", [_w.at[0], _w.at[1]]]);
    }, [_d, _b, _hold, _times]);
}

/// @ignore
function __gma_do_drag(_c)
{
    var _d = __gma_arg_number(_c, "device", 0, 0, 4), _b = __gma_arg_number(_c, "button", mb_left, 1, 3), _frames = __gma_arg_number(_c, "frames", 20, 1, 100000);
    __gma_later(_c, function(_w)
    {
        if (_w.phase == 0)
        {
            var _e = _w.extra, _f = __gma_target(_w.c), _t = __gma_target(_w.c, "to_"), _n = _e[2], _steps = [[0, __gma_point_step(_e[0], _f)], [1, ["b", _e[0], _e[1], 1]]];
            for (var _i = 1; _i < _n; _i++)
            {
                var _k = _i / _n;
                if (_f[2] == _t[2]) array_push(_steps, [1 + _i, ["p", _e[0], lerp(_f[0], _t[0], _k), lerp(_f[1], _t[1], _k), _f[2], lerp(_f[3], _t[3], _k), lerp(_f[4], _t[4], _k)]]);
                else array_push(_steps, [1 + _i, ["p", _e[0], lerp(_f[0], _t[0], _k), lerp(_f[1], _t[1], _k)]]);
            }
            array_push(_steps, [1 + _n, __gma_point_step(_e[0], _t)]);
            array_push(_steps, [3 + _n, ["b", _e[0], _e[1], 0]]);
            _w.last = __gma_input_add(_steps);
            _w.phase = 1;
            return undefined;
        }
        return __gma().frame < _w.last ? undefined : true;
    }, [_d, _b, _frames]);
}

/// @ignore One part of a gesture: move, down or up. For gestures of your own and for several fingers
function __gma_do_pointer(_c)
{
    var _d = __gma_arg_number(_c, "device", 0, 0, 4), _b = __gma_arg_number(_c, "button", mb_left, 1, 3), _act = __gma_arg(_c, "act", "move"), _steps = [];
    if (__gma_arg(_c, "x") != undefined || __gma_arg(_c, "name") != undefined || __gma_arg(_c, "text") != undefined || __gma_arg(_c, "object") != undefined || __gma_arg(_c, "id") != undefined) array_push(_steps, [0, __gma_point_step(_d, __gma_target(_c))]);
    if (_act == "down") array_push(_steps, [0, ["b", _d, _b, 1]]);
    else if (_act == "up") array_push(_steps, [0, ["b", _d, _b, 0]]);
    else if (_act != "move") throw "act is move, down or up";
    __gma_later(_c, __gma_until_done, __gma_input_add(_steps));
}

/// @ignore
function __gma_do_wheel(_c)
{
    var _n = __gma_arg_number(_c, "turns", 1, -100, 100), _steps = [];
    for (var _i = 0; _i < abs(_n); _i++) array_push(_steps, [_i * 2, ["w", sign(_n)]]);
    __gma_later(_c, __gma_until_done, __gma_input_add(_steps));
}

/// @ignore Keys by their numbers (Python knows the names): one, or several together
function __gma_do_key(_c)
{
    var _keys = __gma_arg(_c, "keys") == undefined ? [__gma_arg_number(_c, "key", 0, 2, 255)] : json_parse(string(__gma_arg(_c, "keys")));
    var _act = __gma_arg(_c, "act", "press"), _hold = __gma_arg_number(_c, "hold", 4, 1, 100000), _steps = [];
    if (_act != "press" && _act != "down" && _act != "up") throw "act is press, down or up";
    if (!is_array(_keys) || array_length(_keys) > 20) throw "keys must be a list of up to 20 numbers";
    for (var _i = 0; _i < array_length(_keys); _i++)
    {
        var _k = _keys[_i];
        if (!is_numeric(_k) || _k < 2 || _k > 255) throw "a key is a number from 2 to 255";
        if (_act != "up") array_push(_steps, [0, ["k", _k, 1]]);
        if (_act != "down") array_push(_steps, [_act == "press" ? _hold : 0, ["k", _k, 0]]);
    }
    __gma_later(_c, __gma_until_done, __gma_input_add(_steps));
}

/// @ignore Text arrives in keyboard_string, and letters, digits, space, Enter and Backspace are pressed as keys too
function __gma_do_type(_c)
{
    var _letters = __gma_letters(string(__gma_arg(_c, "text", ""))), _steps = [], _n = array_length(_letters), _every = __gma_arg_number(_c, "every", 2, 2, 600);
    if (_n > 5000) throw "that text is too long (5000 letters at most)";
    for (var _i = 0; _i < _n; _i++)
    {
        var _ch = _letters[_i], _o = ord(_ch), _k = 0;
        if (_o == 10 || _o == 13) _k = vk_enter;
        else if (_o == 8 || _o == 32) _k = _o;
        else if (_o < 128 && string_lettersdigits(_ch) != "") _k = ord(string_upper(_ch));
        if (_k > 0 && AUTOMATION_HOOKS) { array_push(_steps, [_i * _every, ["k", _k, 1]]); array_push(_steps, [_i * _every + 1, ["k", _k, 0]]); }
        else if (_k == vk_enter) { array_push(_steps, [_i * _every, ["k", _k, 1]]); array_push(_steps, [_i * _every + 1, ["k", _k, 0]]); }
        if (_k != vk_enter) array_push(_steps, [_i * _every, ["t", _ch]]);
    }
    __gma_later(_c, __gma_until_done, __gma_input_add(_steps));
}

/// @ignore
function __gma_do_pad(_c)
{
    if (!AUTOMATION_HOOKS) throw "a gamepad can only be pretended with the configuration Automation (see GMAutomation_hooks)";
    var _p = __gma_arg_number(_c, "pad", 0, 0, 11), _steps = [], _hold = __gma_arg_number(_c, "hold", 4, 1, 100000);
    if (__gma_arg(_c, "plug") != undefined) array_push(_steps, [0, ["c", _p, __gma_arg(_c, "plug") ? 1 : 0]]);
    if (__gma_arg(_c, "axis") != undefined) array_push(_steps, [0, ["a", _p, __gma_arg_number(_c, "axis", 0, 0, 7), __gma_arg_number(_c, "value", 0, -1, 1)]]);
    if (__gma_arg(_c, "button") != undefined)
    {
        var _b = __gma_arg_number(_c, "button", 0, 0, 31), _act = __gma_arg(_c, "act", "press");
        if (_act != "up") array_push(_steps, [0, ["g", _p, _b, __gma_arg_number(_c, "value", 1, 0, 1)]]);
        if (_act != "down") array_push(_steps, [_act == "press" ? _hold : 0, ["g", _p, _b, 0]]);
    }
    __gma_later(_c, __gma_until_done, __gma_input_add(_steps));
}

/// @ignore Takes all pretended fingers and keys away: the real input counts again
function __gma_do_release(_c)
{
    __gma_input_reset();
    return true;
}

// ---- time and rooms

/// @ignore
function __gma_do_pause(_c) { __gma_pause_set(true); return true; }

/// @ignore
function __gma_do_resume(_c) { __gma_pause_set(false); return true; }

/// @ignore Pauses, and lets the game live for some frames
function __gma_do_step(_c)
{
    var _a = __gma(), _n = __gma_arg_number(_c, "count", 1, 1, 100000);
    __gma_pause_set(true);
    _a.steps += _n;
    __gma_later(_c, function(_w) { return __gma().steps > 0 ? undefined : true; });
}

/// @ignore
function __gma_do_speed(_c)
{
    var _a = __gma(), _fps = __gma_arg_number(_c, "fps", 0, 0, 10000);
    if (_a.base_speed <= 0) _a.base_speed = game_get_speed(gamespeed_fps);
    game_set_speed(_fps > 0 ? max(1, _fps) : _a.base_speed, gamespeed_fps);
    var _was = _a.base_speed;
    if (_fps <= 0) _a.base_speed = 0;
    return __gma_object(["fps", game_get_speed(gamespeed_fps), "normal", _was]);
}

/// @ignore
function __gma_do_clock(_c)
{
    if (!AUTOMATION_HOOKS) throw "the clock can only be fixed with the configuration Automation (see GMAutomation_hooks)";
    __gma_clock_set(__gma_arg_number(_c, "us", 0, 0, 1000000));
    return true;
}

/// @ignore
function __gma_clock_set(_us)
{
    var _a = __gma();
    if (_us > 0 && _a.fixed_clock <= 0) _a.clock_at = floor(__gma_us());
    _a.fixed_clock = _us;
}

/// @ignore
function __gma_do_seed(_c)
{
    var _s = __gma_arg(_c, "seed");
    __gma().seed = _s == undefined ? undefined : real(_s);
    if (_s != undefined) random_set_seed(real(_s));
    return true;
}

/// @ignore
function __gma_room_changed(_w)
{
    return __gma().rooms_started > _w.extra ? room_get_name(room) : undefined;
}

/// @ignore
function __gma_room_open(_name)
{
    if (asset_get_type(_name) != asset_room) throw "there is no room called " + string_copy(_name, 1, 60);
    room_goto(asset_get_index(_name));
}

/// @ignore
function __gma_do_room(_c)
{
    var _from = __gma().rooms_started;
    __gma_room_open(string(__gma_arg(_c, "room", "")));
    __gma_later(_c, __gma_room_changed, _from);
}

/// @ignore
function __gma_do_restart(_c)
{
    var _from = __gma().rooms_started;
    if (__gma_arg(_c, "what", "game") == "room") room_restart(); else game_restart();
    __gma_later(_c, __gma_room_changed, _from);
}

/// @ignore
function __gma_do_quit(_c)
{
    call_later(10, time_source_units_frames, function() { game_end(); });
    return true;
}
