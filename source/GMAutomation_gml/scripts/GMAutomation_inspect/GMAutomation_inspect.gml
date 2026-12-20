// GMAutomation, looking into the game: values as JSON, variables by their path, instances, elements and texts.

/// @ignore Text that is JSON already
function __GmaRaw(_text) constructor { raw = _text; }

/// @ignore An object of JSON from a list: name, value, name, value... Written by hand, because a browser build gives some
/// names of struct members (x, depth, visible, layer) to its own variables
function __gma_object(_pairs, _depth = 4, _items = 200)
{
    var _out = "{";
    for (var _i = 0; _i < array_length(_pairs); _i += 2)
    {
        if (_i > 0) _out += ",";
        _out += json_stringify(string(_pairs[_i])) + ":" + __gma_json(_pairs[_i + 1], _depth, _items);
    }
    return new __GmaRaw(_out + "}");
}

/// @ignore Numbers are callable too, when a script has that number: they don't count
function __gma_is_function(_v)
{
    return is_method(_v) || (is_callable(_v) && !is_numeric(_v) && typeof(_v) != "ref");
}

/// @ignore Any value of GML as JSON. Never fails: what JSON can't hold becomes {"$..": ...}
function __gma_json(_value, _depth = 4, _items = 200)
{
    if (is_struct(_value) && is_instanceof(_value, __GmaRaw)) return _value.raw;
    var _b = buffer_create(256, buffer_grow, 1);
    __gma_json_write(_b, _value, _depth, _items);
    buffer_write(_b, buffer_u8, 0);
    buffer_seek(_b, buffer_seek_start, 0);
    var _t = buffer_read(_b, buffer_string);
    buffer_delete(_b);
    return _t;
}

/// @ignore
function __gma_json_write(_b, _v, _depth, _items)
{
    if (is_string(_v)) { buffer_write(_b, buffer_text, __gma_json_string(_v)); return; }
    if (is_undefined(_v)) { buffer_write(_b, buffer_text, "null"); return; }
    if (is_bool(_v)) { buffer_write(_b, buffer_text, _v ? "true" : "false"); return; }
    if (is_array(_v))
    {
        var _n = array_length(_v);
        if (_depth <= 0) { buffer_write(_b, buffer_text, "{\"$more\":" + string(_n) + "}"); return; }
        buffer_write(_b, buffer_text, "[");
        for (var _i = 0; _i < _n; _i++)
        {
            if (_i > 0) buffer_write(_b, buffer_text, ",");
            if (_i >= _items) { buffer_write(_b, buffer_text, "{\"$more\":" + string(_n - _i) + "}"); break; }
            __gma_json_write(_b, _v[_i], _depth - 1, _items);
        }
        buffer_write(_b, buffer_text, "]");
        return;
    }
    if (__gma_is_function(_v)) { buffer_write(_b, buffer_text, "{\"$function\":true}"); return; }
    if (is_struct(_v))
    {
        if (is_instanceof(_v, __GmaRaw)) { buffer_write(_b, buffer_text, _v.raw); return; }
        var _names = struct_get_names(_v), _n = array_length(_names);
        if (_depth <= 0) { buffer_write(_b, buffer_text, "{\"$more\":" + string(_n) + "}"); return; }
        array_sort(_names, true);
        buffer_write(_b, buffer_text, "{");
        for (var _i = 0; _i < _n; _i++)
        {
            if (_i > 0) buffer_write(_b, buffer_text, ",");
            if (_i >= _items) { buffer_write(_b, buffer_text, "\"$more\":" + string(_n - _i)); break; }
            buffer_write(_b, buffer_text, __gma_json_string(_names[_i]) + ":");
            __gma_json_write(_b, __gma_field(_v, _names[_i]), _depth - 1, _items);
        }
        buffer_write(_b, buffer_text, "}");
        return;
    }
    if (__gma_web() && typeof(_v) == "struct" && __gma_is_instance(_v)) { __gma_json_instance(_b, _v); return; }
    switch (typeof(_v))
    {
        case "number":
            if (is_nan(_v)) { buffer_write(_b, buffer_text, "{\"$number\":\"nan\"}"); return; }
            if (is_infinity(_v)) { buffer_write(_b, buffer_text, _v > 0 ? "{\"$number\":\"inf\"}" : "{\"$number\":\"-inf\"}"); return; }
            buffer_write(_b, buffer_text, json_stringify(_v));
            return;
        case "int64": case "int32":
            buffer_write(_b, buffer_text, string(_v));
            return;
        case "ref":
            __gma_json_ref(_b, _v, _depth, _items);
            return;
    }
    buffer_write(_b, buffer_text, "{\"$other\":" + __gma_json_string(typeof(_v)) + "}");
}

/// @ignore json_stringify leaves some control characters as they are
function __gma_json_string(_s)
{
    var _t = json_stringify(_s);
    for (var _i = 1; _i < 32; _i++) if (string_pos(chr(_i), _t) > 0) _t = string_replace_all(_t, chr(_i), "\\u00" + string_copy("0123456789abcdef", 1 + _i div 16, 1) + string_copy("0123456789abcdef", 1 + _i mod 16, 1));
    return _t;
}

/// @ignore
function __gma_json_instance(_b, _v)
{
    var _there = instance_exists(_v);
    buffer_write(_b, buffer_text, "{\"$instance\":" + string(real(_there ? _v.id : _v)) + (_there ? ",\"object\":" + __gma_json_string(object_get_name(_v.object_index)) : "") + "}");
}

/// @ignore An instance, an asset or a data structure. Its text is "ref <kind> <name or number>"
function __gma_json_ref(_b, _v, _depth, _items)
{
    var _parts = string_split(string(_v), " ", false, 2);
    var _kind = array_length(_parts) > 1 ? _parts[1] : "", _name = array_length(_parts) > 2 ? _parts[2] : "";
    if (_kind == "ds_map" && _depth > 0 && ds_exists(_v, ds_type_map))
    {
        var _keys = ds_map_keys_to_array(_v), _n = array_length(_keys);
        buffer_write(_b, buffer_text, "{\"$ds_map\":{");
        for (var _i = 0; _i < min(_n, _items); _i++)
        {
            if (_i > 0) buffer_write(_b, buffer_text, ",");
            buffer_write(_b, buffer_text, __gma_json_string(string(_keys[_i])) + ":");
            __gma_json_write(_b, _v[? _keys[_i]], _depth - 1, _items);
        }
        buffer_write(_b, buffer_text, "}}");
        return;
    }
    if (_kind == "ds_list" && _depth > 0 && ds_exists(_v, ds_type_list))
    {
        buffer_write(_b, buffer_text, "{\"$ds_list\":[");
        for (var _i = 0; _i < min(ds_list_size(_v), _items); _i++)
        {
            if (_i > 0) buffer_write(_b, buffer_text, ",");
            __gma_json_write(_b, _v[| _i], _depth - 1, _items);
        }
        buffer_write(_b, buffer_text, "]}");
        return;
    }
    if (_kind == "instance")
    {
        __gma_json_instance(_b, _v);
        return;
    }
    buffer_write(_b, buffer_text, "{\"$ref\":" + __gma_json_string(_kind) + ",\"name\":" + __gma_json_string(_name) + "}");
}

// --------------------------------------------------------------------------------------------------------------------
// Variables by their path: score, stats.speed, bag[2].count, bag["a name"]
// --------------------------------------------------------------------------------------------------------------------

/// @ignore [name or number, ...]
function __gma_path(_text)
{
    static _known = ds_map_create();
    var _have = _known[? _text];
    if (_have != undefined) return _have;
    var _out = [], _word = "", _i = 1, _n = string_length(_text);
    if (_n == 0 || _n > 500) throw "the name of the variable is missing or too long";
    while (_i <= _n)
    {
        var _c = string_char_at(_text, _i);
        if (_c == ".") { if (_word != "") array_push(_out, _word); _word = ""; }
        else if (_c == "[")
        {
            if (_word != "") array_push(_out, _word);
            _word = "";
            var _rest = string_delete(_text, 1, _i), _end = string_pos("]", _rest);
            if (_end <= 0) throw "a ] is missing in " + _text;
            var _in = string_trim(string_copy(_rest, 1, _end - 1)), _q = string_char_at(_in, 1);
            if (_q == "\"" || _q == "'") array_push(_out, string_copy(_in, 2, string_length(_in) - 2));
            else if (_in != "" && string_digits(_in) == _in) array_push(_out, real(_in));
            else throw "between [ and ] goes a number or a name in quotes: " + _text;
            _i += _end;
        }
        else _word += _c;
        _i++;
    }
    if (_word != "") array_push(_out, _word);
    if (array_length(_out) == 0) throw "the name of the variable is missing";
    if (ds_map_size(_known) > 2000) ds_map_clear(_known);
    _known[? _text] = _out;
    return _out;
}

/// @ignore A member of a struct by its name. A browser build keeps some names of a struct literal, such as visible, under
/// another name than the one that struct_get looks for
function __gma_field(_struct, _name)
{
    if (__gma_web() && gmautomation_js_has(_struct, _name)) return gmautomation_js_get(_struct, _name);
    return struct_get(_struct, _name);
}

/// @ignore Browser: GameMaker's own variables of an instance by their name. variable_instance_get and _set miss some (visible)
function __gma_builtin(_i, _name)
{
    switch (_name)
    {
        case "visible": return _i.visible;
        case "persistent": return _i.persistent;
        case "solid": return _i.solid;
        case "depth": return _i.depth;
        case "layer": return _i.layer;
        case "speed": return _i.speed;
        case "direction": return _i.direction;
        case "hspeed": return _i.hspeed;
        case "vspeed": return _i.vspeed;
    }
    return undefined;
}

/// @ignore
function __gma_builtin_set(_i, _name, _value)
{
    switch (_name)
    {
        case "visible": _i.visible = _value; return true;
        case "persistent": _i.persistent = _value; return true;
        case "solid": _i.solid = _value; return true;
        case "depth": _i.depth = _value; return true;
        case "layer": _i.layer = _value; return true;
        case "speed": _i.speed = _value; return true;
        case "direction": _i.direction = _value; return true;
        case "hspeed": _i.hspeed = _value; return true;
        case "vspeed": _i.vspeed = _value; return true;
    }
    return false;
}

/// @ignore One step of a path. _from: "global", an instance, a struct, an array or a data structure
function __gma_member(_from, _key, _path)
{
    if (is_array(_from))
    {
        if (!is_real(_key)) throw _path + ": " + string(_key) + " is asked from an array, which has numbers";
        if (_key >= array_length(_from)) throw _path + ": the array has only " + string(array_length(_from)) + " entries";
        return _from[_key];
    }
    if (is_string(_from) && _from == "global")
    {
        if (!variable_global_exists(_key)) throw "there is no global variable " + string(_key);
        return variable_global_get(_key);
    }
    if (is_struct(_from))
    {
        if (!struct_exists(_from, string(_key)) && !(__gma_web() && gmautomation_js_has(_from, string(_key)))) throw _path + ": the struct has no " + string(_key);
        return __gma_field(_from, string(_key));
    }
    if (__gma_is_instance(_from))
    {
        if (__gma_web()) { var _own = __gma_builtin(_from, string(_key)); if (_own != undefined) return _own; }
        var _v = variable_instance_get(_from, string(_key));
        if (is_undefined(_v) && !variable_instance_exists(_from, string(_key))) throw object_get_name(_from.object_index) + " has no variable " + string(_key);
        return _v;
    }
    if (is_string(_key) && __gma_is_ds(_from, ds_type_map)) return _from[? _key];
    if (is_real(_key) && __gma_is_ds(_from, ds_type_list)) return _from[| _key];
    throw _path + ": " + string(_key) + " is asked from a value that has no parts (" + typeof(_from) + ")";
}

/// @ignore
function __gma_is_instance(_v)
{
    if (typeof(_v) == "ref") return string_pos("ref instance", string(_v)) == 1 && instance_exists(_v);
    if (__gma_web() && typeof(_v) == "struct" && !is_struct(_v)) return instance_exists(_v);
    return is_real(_v) && _v >= 100000 && instance_exists(_v);
}

/// @ignore A plain number could mean anything: only real references count, and on the web, where they are numbers, what exists
function __gma_is_ds(_v, _type)
{
    if (typeof(_v) == "ref") return string_pos(_type == ds_type_map ? "ref ds_map" : "ref ds_list", string(_v)) == 1 && ds_exists(_v, _type);
    return __gma_web() && is_real(_v) && ds_exists(_v, _type);
}

/// @ignore
function __gma_read(_from, _path)
{
    var _keys = __gma_path(_path), _v = _from;
    for (var _i = 0; _i < array_length(_keys); _i++) _v = __gma_member(_v, _keys[_i], _path);
    return _v;
}

/// @ignore
function __gma_change(_from, _path, _value)
{
    var _keys = __gma_path(_path), _n = array_length(_keys), _v = _from;
    for (var _i = 0; _i < _n - 1; _i++) _v = __gma_member(_v, _keys[_i], _path);
    var _key = _keys[_n - 1];
    if (is_array(_v))
    {
        if (!is_real(_key) || _key > array_length(_v) || _key > 1000000) throw _path + ": the array has no place " + string(_key);
        _v[@ _key] = _value;
        return;
    }
    if (is_string(_v) && _v == "global")
    {
        if (variable_global_exists(_key) && __gma_is_function(variable_global_get(_key))) throw "global." + string(_key) + " is a function: it can't be replaced";
        if (string_copy(string(_key), 1, 5) == "__gma") throw "that belongs to GMAutomation";
        variable_global_set(_key, _value);
        return;
    }
    if (is_struct(_v))
    {
        if (struct_exists(_v, string(_key)) && is_method(struct_get(_v, string(_key)))) throw _path + " is a function: it can't be replaced";
        if (__gma_web() && gmautomation_js_has(_v, string(_key))) gmautomation_js_set(_v, string(_key), _value);
        else struct_set(_v, string(_key), _value);
        return;
    }
    if (__gma_is_instance(_v))
    {
        if (is_method(variable_instance_get(_v, string(_key)))) throw _path + " is a function: it can't be replaced";
        if (!__gma_web() || !__gma_builtin_set(_v, string(_key), _value)) variable_instance_set(_v, string(_key), _value);
        return;
    }
    if (is_string(_key) && __gma_is_ds(_v, ds_type_map)) { _v[? _key] = _value; return; }
    if (is_real(_key) && __gma_is_ds(_v, ds_type_list)) { _v[| _key] = _value; return; }
    throw _path + ": " + string(_key) + " can't be set there";
}

/// @ignore
function __gma_compare(_a, _op, _b)
{
    switch (_op)
    {
        case "==": return __gma_same(_a, _b);
        case "!=": return !__gma_same(_a, _b);
        case "contains":
            if (is_string(_a)) return string_pos(string(_b), _a) > 0;
            if (is_array(_a)) { for (var _i = 0; _i < array_length(_a); _i++) if (__gma_same(_a[_i], _b)) return true; }
            return false;
        case "exists": return true;
    }
    if (is_string(_a) != is_string(_b) || is_undefined(_a) || is_undefined(_b) || is_array(_a) || is_struct(_a)) return false;
    switch (_op)
    {
        case "<": return _a < _b;
        case "<=": return _a <= _b;
        case ">": return _a > _b;
        case ">=": return _a >= _b;
    }
    throw "unknown comparison " + string(_op);
}

/// @ignore
function __gma_same(_a, _b)
{
    if (is_undefined(_a) || is_undefined(_b)) return is_undefined(_a) && is_undefined(_b);
    if (is_string(_a) || is_string(_b))
    {
        if (is_string(_a) && is_string(_b)) return _a == _b;
        if (typeof(_a) == "ref") return array_last(string_split(string(_a), " ")) == _b;     // an asset is compared by its name
        return false;
    }
    if (is_array(_a) || is_array(_b) || is_struct(_a) || is_struct(_b)) return __gma_json(_a, 8, 1000) == __gma_json(_b, 8, 1000);
    return real(_a) == real(_b);
}

// --------------------------------------------------------------------------------------------------------------------
// Instances
// --------------------------------------------------------------------------------------------------------------------

/// @ignore The instances that an object, a number, a name and conditions describe. With none of them: all
function __gma_select(_c, _prefix = "")
{
    var _object = __gma_arg(_c, _prefix + "object"), _id = __gma_arg(_c, _prefix + "id"), _name = __gma_arg(_c, _prefix + "name"), _where = __gma_arg(_c, _prefix + "where");
    var _found = [], _who = all;
    if (_id != undefined)
    {
        if (!is_numeric(_id) || _id < 100000 || !instance_exists(_id)) throw "there is no instance " + string(_id);
        _who = _id;
    }
    else if (_object != undefined)
    {
        _who = asset_get_index(string(_object));
        if (asset_get_type(string(_object)) != asset_object) throw "there is no object called " + string(_object);
    }
    with (_who) if (object_index != obj_automation) array_push(_found, real(id));
    array_sort(_found, true);                       // the oldest first, on every platform
    if (_name != undefined)
    {
        var _named = [];
        for (var _i = 0; _i < array_length(_found); _i++) if (variable_instance_exists(_found[_i], "automation_tag") && variable_instance_get(_found[_i], "automation_tag") == _name) array_push(_named, _found[_i]);
        _found = _named;
    }
    if (_where != undefined)
    {
        var _list = json_parse(_where), _left = [];
        if (!is_array(_list)) throw "where must be a list of [variable, comparison, value]";
        for (var _k = 0; _k < array_length(_list); _k++) if (!is_array(_list[_k]) || array_length(_list[_k]) != 3 || !is_string(_list[_k][0])) throw "where must be a list of [variable, comparison, value]";
        for (var _i = 0; _i < array_length(_found); _i++)
        {
            var _ok = true;
            for (var _k = 0; _k < array_length(_list) && _ok; _k++)
            {
                try { _ok = __gma_compare(__gma_read(_found[_i], _list[_k][0]), _list[_k][1], _list[_k][2]); }
                catch (_e) { if (is_string(_e) && string_pos("unknown comparison", _e) == 1) throw _e; _ok = false; }
            }
            if (_ok) array_push(_left, _found[_i]);
        }
        _found = _left;
    }
    return _found;
}

/// @ignore
function __gma_sprite_text(_s)
{
    return _s >= 0 && sprite_exists(_s) ? sprite_get_name(_s) : undefined;
}

/// @ignore
function __gma_describe(_i, _vars)
{
    var _tag = variable_instance_exists(_i, "automation_tag") ? variable_instance_get(_i, "automation_tag") : undefined;
    var _pairs = ["id", real(_i.id), "object", object_get_name(_i.object_index), "name", _tag, "x", _i.x, "y", _i.y, "depth", _i.depth,
                  "layer", _i.layer != -1 ? layer_get_name(_i.layer) : undefined, "sprite", __gma_sprite_text(_i.sprite_index), "image", _i.image_index, "visible", bool(_i.visible)];
    if (_i.sprite_index >= 0) array_push(_pairs, "box", [_i.bbox_left, _i.bbox_top, _i.bbox_right, _i.bbox_bottom]);
    for (var _k = 0; _k < array_length(_vars); _k++)
    {
        var _v = undefined;
        try { _v = __gma_read(_i, _vars[_k]); } catch (_e) { }
        array_push(_pairs, _vars[_k], _v);
    }
    return __gma_object(_pairs, 3, 100);
}

/// @ignore The variables that the developer made. Functions are left out, or only named
function __gma_variables(_i, _items)
{
    var _names = variable_instance_get_names(_i), _pairs = [];
    array_sort(_names, true);
    for (var _k = 0; _k < array_length(_names); _k++)
    {
        var _v = variable_instance_get(_i, _names[_k]);
        if (is_method(_v) || _names[_k] == "automation_tag") continue;
        array_push(_pairs, _names[_k], _v);
    }
    return __gma_object(_pairs, 3, _items);
}

/// @ignore
function __gma_globals(_filter, _items)
{
    var _names = variable_instance_get_names(global), _pairs = [];
    array_sort(_names, true);
    for (var _k = 0; _k < array_length(_names); _k++)
    {
        if (_filter != "" && string_pos(string_lower(_filter), string_lower(_names[_k])) <= 0) continue;
        if (string_pos("@@", _names[_k]) == 1) continue;
        if (string_pos("gma", _names[_k]) > 0 && string_copy(_names[_k], 1, 5) == "__gma") continue;
        var _v = variable_global_get(_names[_k]);
        if (__gma_is_function(_v) || is_undefined(_v) && __gma_web()) continue;
        array_push(_pairs, _names[_k], _v);
    }
    return __gma_object(_pairs, 3, _items);
}

// --------------------------------------------------------------------------------------------------------------------
// Things on the screen: elements, named instances, texts
// --------------------------------------------------------------------------------------------------------------------

/// @ignore One thing with its place: [kind, name, text, space, x, y, w, h, instance or undefined]
function __gma_thing_of(_i)
{
    var _tag = variable_instance_exists(_i, "automation_tag") ? variable_instance_get(_i, "automation_tag") : "";
    var _has = _i.sprite_index >= 0 || _i.mask_index >= 0;
    return ["instance", _tag, "", "room", _has ? _i.bbox_left : _i.x, _has ? _i.bbox_top : _i.y, _has ? _i.bbox_right - _i.bbox_left : 0, _has ? _i.bbox_bottom - _i.bbox_top : 0, _i];
}

/// @ignore Everything that has this name or this text
function __gma_things(_c, _prefix = "")
{
    var _a = __gma(), _name = __gma_arg(_c, _prefix + "name"), _text = __gma_arg(_c, _prefix + "text"), _out = [];
    if (_text != undefined)
    {
        _text = string(_text);
        for (var _turn = 0; _turn < 2; _turn++)        // first exactly this text, then a text with it inside
        {
            for (var _i = 0; _i < array_length(_a.elements); _i++)
            {
                var _e = _a.elements[_i];
                if (_turn == 0 ? _e[6] == _text : string_pos(_text, _e[6]) > 0) array_push(_out, ["element", _e[0], _e[6], _e[1], _e[2], _e[3], _e[4], _e[5], undefined]);
            }
            if (array_length(_out) == 0) for (var _i = 0; _i < array_length(_a.texts); _i++)
            {
                var _t = _a.texts[_i];
                if (_turn == 0 ? _t[0] == _text : string_pos(_text, _t[0]) > 0) array_push(_out, ["text", "", _t[0], _t[1], _t[2], _t[3], _t[4], _t[5], undefined]);
            }
            if (array_length(_out) > 0) break;
        }
        return __gma_things_once(_out);
    }
    if (_name != undefined && __gma_arg(_c, _prefix + "object") == undefined)
    {
        for (var _i = 0; _i < array_length(_a.elements); _i++)
        {
            var _e = _a.elements[_i];
            if (_e[0] == string(_name)) array_push(_out, ["element", _e[0], _e[6], _e[1], _e[2], _e[3], _e[4], _e[5], undefined]);
        }
        if (array_length(_out) > 0) return _out;
    }
    var _list = __gma_select(_c, _prefix);
    for (var _i = 0; _i < array_length(_list); _i++) array_push(_out, __gma_thing_of(_list[_i]));
    return _out;
}

/// @ignore A text with a shadow or an outline is drawn several times: it counts once
function __gma_things_once(_list)
{
    var _out = [];
    for (var _i = 0; _i < array_length(_list); _i++)
    {
        var _new = true;
        for (var _k = 0; _k < array_length(_out) && _new; _k++)
        {
            if (_out[_k][2] == _list[_i][2] && _out[_k][3] == _list[_i][3] && abs(_out[_k][4] - _list[_i][4]) < 9 && abs(_out[_k][5] - _list[_i][5]) < 9) _new = false;
        }
        if (_new) array_push(_out, _list[_i]);
    }
    return _out;
}

/// @ignore
function __gma_thing_json(_t)
{
    var _w = __gma_to_window(_t[3], _t[4] + _t[6] / 2, _t[5] + _t[7] / 2);
    var _pairs = ["kind", _t[0], "name", _t[1], "text", _t[2], "space", _t[3], "x", _t[4], "y", _t[5], "w", _t[6], "h", _t[7], "window", _w, "seen", __gma_seen(_w)];
    if (_t[8] != undefined) array_push(_pairs, "id", real(_t[8].id), "object", object_get_name(_t[8].object_index));
    return __gma_object(_pairs, 2, 10);
}

/// @ignore Is this pixel inside the window?
function __gma_seen(_w)
{
    return _w[0] >= 0 && _w[1] >= 0 && _w[0] < window_get_width() && _w[1] < window_get_height();
}

/// @ignore What a tool wants to touch: [x, y of the window, space, x, y]. Throws when it isn't there (yet)
function __gma_target(_c, _prefix = "")
{
    var _x = __gma_arg(_c, _prefix + "x"), _space = __gma_arg(_c, _prefix + "space", "gui");
    var _name = __gma_arg(_c, _prefix + "name"), _text = __gma_arg(_c, _prefix + "text"), _object = __gma_arg(_c, _prefix + "object"), _id = __gma_arg(_c, _prefix + "id");
    if (_name == undefined && _text == undefined && _object == undefined && _id == undefined)
    {
        if (!is_numeric(_x) || !is_numeric(__gma_arg(_c, _prefix + "y"))) throw "what should be touched? Give a name, a text, an object or x and y";
        if (_space != "gui" && _space != "room" && _space != "window") throw "space is gui, room or window";
        var _y = real(__gma_arg(_c, _prefix + "y")), _w = __gma_to_window(_space, real(_x), _y);
        return [_w[0], _w[1], _space, real(_x), _y];
    }
    var _what = _text != undefined ? "the text \"" + string(_text) + "\"" : (_name != undefined ? "\"" + string(_name) + "\"" : (_object != undefined ? string(_object) : "instance " + string(_id)));
    var _things = __gma_things(_c, _prefix), _index = __gma_arg(_c, _prefix + "index"), _n = array_length(_things);
    if (_n == 0) throw _what + " isn't there";
    if (_index == undefined)
    {
        if (_n > 1) throw string(_n) + " things are " + _what + ": say which one with index (0 to " + string(_n - 1) + ")";
        _index = 0;
    }
    if (_index < 0) _index += _n;
    if (_index >= _n || _index < 0) throw "there are only " + string(_n) + " of " + _what;
    var _t = _things[_index], _tx = _t[4] + _t[6] / 2, _ty = _t[5] + _t[7] / 2, _at = __gma_to_window(_t[3], _tx, _ty);
    if (!__gma_seen(_at)) throw _what + " is outside the window";
    if (_t[8] != undefined && !_t[8].visible && __gma_arg(_c, "hidden") != true) throw _what + " isn't visible";
    return [_at[0], _at[1], _t[3], _tx, _ty];
}
