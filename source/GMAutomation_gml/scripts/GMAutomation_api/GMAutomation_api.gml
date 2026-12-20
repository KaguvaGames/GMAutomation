// GMAutomation: lets a program on your computer look into the running game and play it, for tests and AI assistants.
// Call automation_start() once when the game starts. It does nothing at all unless the game was built with the
// configuration "Automation" (see GMAutomation_hooks), so the game you publish is never touched.
// The game connects outwards to the tool on 127.0.0.1 and never opens a port itself. docs/API.md lists every function.

#macro GMAUTOMATION_VERSION "1.0.0"
#macro GMAUTOMATION_PORT 47850
#macro __GMA_PROTOCOL 1
#macro __GMA_MAX_MESSAGE 8388608

/// How the connection is doing: automation_status()
enum AutomationStatus
{
    Off,          // automation_start wasn't called, was refused, or automation_stop was called
    Waiting,      // no tool is there yet; the game looks for one every second
    Connected,    // a tool with the right code is connected
}

/// @func automation_start([options])
/// @desc Looks for the tool on this computer, again and again, until automation_stop(). Returns false and does nothing
///       in a build without the configuration "Automation".
///       Called again, as after game_restart, it changes nothing: for other options call automation_stop() first.
/// @param {Struct} [options] All optional:
///   host        "127.0.0.1", this computer. Only for a phone without a cable: the address of your computer
///   port        47850
///   code        the code a tool must know. Default: a new random one for each run
///   read_only   true: a tool may look, but not change, press or call anything
///   errors      false: leave unhandled errors to the game's own handler (default true: the tool gets them)
///   any_config  true: work in every configuration. Never do this in a game you publish
/// @returns {Bool}
function automation_start(_options = {})
{
    var _a = __gma();
    if (_a.running)                                  // again after game_restart: the tool stays connected
    {
        _a.woken = undefined;
        _a.frozen = undefined;                       // those instances don't exist any more
        __gma_guard_start();
        __gma_run_file(true);
        return true;
    }
    if (!AUTOMATION_ENABLED && !(_options[$ "any_config"] ?? false)) return false;
    _a.host = _options[$ "host"] ?? "127.0.0.1";
    _a.port = _options[$ "port"] ?? GMAUTOMATION_PORT;
    _a.read_only = _options[$ "read_only"] ?? false;
    _a.take_errors = _options[$ "errors"] ?? true;
    var _code = __gma_code_clean(string(_options[$ "code"] ?? ""));
    var _given = __gma_given();                      // the tool that started the game says "<code>@<port>"
    if (_given != "")
    {
        var _at = string_pos("@", _given);
        _code = __gma_code_clean(_at > 0 ? string_copy(_given, 1, _at - 1) : _given);
        if (_at > 0 && string_digits(string_delete(_given, 1, _at)) != "") _a.port = clamp(real(string_digits(string_delete(_given, 1, _at))), 1, 65535);
    }
    if (string_length(_code) < 12) _code = __gma_random_text(12);
    _a.code = _code;
    _a.run = __gma_random_text(16);
    _a.running = true;
    __gma_guard_start();
    __gma_run_file(true);
    _a.link = new __GmaLink(_a);
    __gma_status_set(AutomationStatus.Waiting);
    __gma_print("[automation] waiting for a tool at " + _a.host + ":" + string(_a.port) + ", code " + __gma_code_pretty(_code) + ", run " + _a.run);
    return true;
}

/// @func automation_stop()
/// @desc Closes the connection and gives everything back: keys up, normal speed, not paused.
function automation_stop()
{
    var _a = __gma();
    if (!_a.running) return;
    _a.running = false;
    __gma_let_go();
    _a.link.close();
    _a.link = undefined;
    if (time_source_exists(_a.guard)) time_source_destroy(_a.guard);
    _a.guard = -1;
    __gma_run_file(false);
    with (obj_automation) instance_destroy();
    __gma_status_set(AutomationStatus.Off);
}

/// @func automation_status()
/// @returns {Real} an AutomationStatus
function automation_status()
{
    return __gma().status;
}

/// @func automation_is_connected()
/// @desc true while a tool is connected. Use it to leave out what a test can't do (an ad, a login window).
function automation_is_connected()
{
    return __gma().status == AutomationStatus.Connected;
}

/// @func automation_code()
/// @desc The code of this run, to show it on the screen of a phone. "" when automation is off.
function automation_code()
{
    var _a = __gma();
    return _a.running ? __gma_code_pretty(_a.code) : "";
}

/// @func automation_name(name, [instance])
/// @desc Gives an instance a name that tests use: game.tap("play"). Several may share one.
/// @param {String} name
/// @param {Id.Instance} [instance] default: the instance that calls
function automation_name(_name, _instance = undefined)
{
    if (!__gma().running) return;
    if (_instance == undefined) _instance = self;
    variable_instance_set(_instance, "automation_tag", string(_name));
}

/// @func automation_element(name, x, y, w, h, [text])
/// @desc Says that something is drawn here that a test can find and press, such as a button drawn with code. Call it in
///       the event that draws it, every frame: what isn't said again is gone. In a Draw GUI event the place is in the
///       GUI layer, otherwise in the room.
/// @param {String} name
/// @param {Real} x left edge
/// @param {Real} y top edge
/// @param {Real} w
/// @param {Real} h
/// @param {String} [text] what is written on it
function automation_element(_name, _x, _y, _w, _h, _text = "")
{
    var _a = __gma();
    if (_a.status != AutomationStatus.Connected) return;
    array_push(_a.elements_new, [string(_name), __gma_space(), _x, _y, _w, _h, string(_text)]);
}

/// @func automation_register(name, function, [help])
/// @desc Lets a tool call this function of your game: game.call("give_gold", 100). Only registered functions can be
///       called. What it returns goes back to the tool.
/// @param {String} name
/// @param {Function} function gets what the tool sends, up to 8 values
/// @param {String} [help] one line for the list of functions; an AI assistant reads it
function automation_register(_name, _function, _help = "")
{
    __gma().functions[? string(_name)] = [_function, string(_help)];
}

/// @func automation_unregister(name)
function automation_unregister(_name)
{
    ds_map_delete(__gma().functions, string(_name));
}

/// @func automation_event(name, [data])
/// @desc Tells the tool that something happened: game.wait_event("level_done"). Also kept while no tool is connected.
/// @param {String} name
/// @param {Any} [data]
function automation_event(_name, _data = undefined)
{
    var _a = __gma();
    if (!_a.running) return;
    __gma_keep(_a.events, [++_a.event_number, _a.frame, string(_name), __gma_json(_data, 4, 200)], 500);
}

/// @func automation_log(text)
/// @desc Writes a line to the log that the tool reads. With the configuration "Automation" show_debug_message does it too.
function automation_log(_text)
{
    var _a = __gma();
    if (_a.running) __gma_keep(_a.log, [++_a.log_number, _a.frame, string_copy(string(_text), 1, 4000)], 2000);
}

// --------------------------------------------------------------------------------------------------------------------
// Internal
// --------------------------------------------------------------------------------------------------------------------

/// @ignore Everything that is kept
function __gma()
{
    static _a = undefined;
    if (_a == undefined)
    {
        _a = {
            running: false, status: AutomationStatus.Off, host: "127.0.0.1", port: GMAUTOMATION_PORT, code: "", run: "", read_only: false, take_errors: true, guard: -1,
            link: undefined, functions: ds_map_create(), frame: 0, begun: false, elements: [], elements_new: [], texts: [], texts_new: [],
            log: [], log_number: 0, events: [], event_number: 0, error_text: "",
            paused: false, steps: 0, frozen: undefined, woken: undefined, base_speed: 0, seed: undefined, fixed_clock: 0, clock_at: 0, waits: [], shots: [],
            frame_times: [], frame_from: 0, frame_us: 16667, rooms_started: 0,
        };
    }
    return _a;
}

/// @ignore
function __gma_web()
{
    static _web = os_browser != browser_not_a_browser;
    return _web;
}

/// @ignore
function __gma_status_set(_status)
{
    __gma().status = _status;
}

/// @ignore To the game's output, without passing through the replaced show_debug_message
function __gma_print(_text)
{
    show_debug_message_ext("{0}", [_text]);
}

/// @ignore What the tool that started the game gave it: command line --automation=, environment GMAUTOMATION, ?automation= of the page
function __gma_given()
{
    for (var _i = 0; _i <= parameter_count(); _i++)
    {
        var _p = parameter_string(_i), _at = string_pos("automation=", _p);
        if (_at > 0) return string_replace_all(string_copy(_p, _at + 11, 40), "%40", "@");
    }
    if (__gma_web()) return "";
    return environment_get_variable("GMAUTOMATION");
}

/// @ignore Keeps the newest entries of a list
function __gma_keep(_list, _entry, _max)
{
    array_push(_list, _entry);
    if (array_length(_list) > _max) array_delete(_list, 0, array_length(_list) - _max + _max div 10);
}

/// @ignore Only letters and digits that can't be mixed up
function __gma_code_clean(_code)
{
    return string_replace_all(string_replace_all(string_lettersdigits(string_upper(_code)), "O", "0"), "I", "1");
}

/// @ignore
function __gma_code_pretty(_code)
{
    return string_copy(_code, 1, 4) + "-" + string_copy(_code, 5, 4) + "-" + string_delete(_code, 1, 8);
}

/// @ignore Random letters that don't come from random(), so the game's own dice stay as they are. Mixes clocks, addresses
/// in memory and how long small work takes.
function __gma_random_text(_count)
{
    static _pool = "";
    static _turn = 0;
    var _b = buffer_create(64, buffer_fixed, 1);
    var _mix = _pool + string(++_turn) + "|" + string(__gma_us()) + "|" + string_format(date_current_datetime(), 0, 12) + "|" + string(window_handle()) + "|" + string(fps_real);
    if (__gma_web()) _mix += gmautomation_js_random();
    else _mix += "|" + string(buffer_get_address(_b));
    for (var _i = 0; _i < 64; _i++) { _mix = sha1_string_utf8(_mix + string(__gma_us())); }
    buffer_delete(_b);
    _pool = sha1_string_utf8(_mix + "pool");
    var _out = "", _hex = sha1_string_utf8(_mix + "1") + sha1_string_utf8(_mix + "2"), _letters = "0123456789ABCDEFGHJKLMNPQRSTUVWX";
    for (var _i = 0; _i < _count; _i++)
    {
        var _v = string_pos(string_char_at(_hex, _i * 2 + 1), "0123456789abcdef") * 16 + string_pos(string_char_at(_hex, _i * 2 + 2), "0123456789abcdef");
        _out += string_char_at(_letters, 1 + _v mod 32);
    }
    return _out;
}

/// @ignore What proves that a side knows the code, without sending it
function __gma_proof(_code, _who, _first, _second)
{
    return sha1_string_utf8(_code + ":" + sha1_string_utf8(_code + ":" + _who + ":" + _first + ":" + _second));
}

/// @ignore The tool on the same computer finds the code here: only this user's programs can read the save folder
function __gma_run_file(_write)
{
    if (__gma_web()) return;
    var _a = __gma(), _name = "gmautomation_run.json";
    if (!_write) { if (file_exists(_name)) file_delete(_name); return; }
    var _f = file_text_open_write(_name);
    if (_f < 0) return;
    file_text_write_string(_f, "{\"run\":\"" + _a.run + "\",\"code\":\"" + _a.code + "\",\"port\":" + string(_a.port) + ",\"game\":" + json_stringify(game_display_name) + "}");
    file_text_close(_f);
}

/// @ignore game_restart takes the object and every time source away
function __gma_guard_start()
{
    var _a = __gma();
    if (_a.guard != -1 && time_source_exists(_a.guard)) time_source_destroy(_a.guard);
    _a.guard = time_source_create(time_source_global, 1, time_source_units_frames, __gma_guard, [], -1);
    time_source_start(_a.guard);
    __gma_guard();
}

/// @ignore Runs every frame, whatever the game does with its instances: the object must be there and active
function __gma_guard()
{
    if (!__gma().running) return;
    if (!instance_exists(obj_automation))
    {
        instance_activate_object(obj_automation);
        if (!instance_exists(obj_automation)) instance_create_depth(0, 0, -16000, obj_automation);
    }
    with (obj_automation) { visible = true; persistent = true; depth = -16000; }
}

/// @ignore Gives the game back to the player: when a tool leaves, or automation stops
function __gma_let_go()
{
    var _a = __gma();
    __gma_input_reset();
    __gma_record_reset();
    __gma_pause_set(false);
    if (_a.base_speed > 0) { game_set_speed(_a.base_speed, gamespeed_fps); _a.base_speed = 0; }
    _a.fixed_clock = 0;
    _a.seed = undefined;
    _a.waits = [];
    _a.shots = [];
    _a.elements = [];
    _a.elements_new = [];
    _a.texts = [];
    _a.texts_new = [];
}

/// @ignore
function __gma_pause_set(_on)
{
    var _a = __gma();
    if (_a.paused == _on) return;
    _a.paused = _on;
    _a.steps = 0;
    if (!_on) __gma_thaw();
}

/// @ignore Paused: the instances sleep while the game's logic runs, and are awake while it draws
function __gma_freeze()
{
    var _a = __gma();
    if (_a.frozen != undefined) return;
    _a.frozen = __gma_order();
    instance_deactivate_all(true);
    time_source_pause(time_source_game);
    if (_a[$ "physics_stopped"] != true && __gma_physics(false)) _a.physics_stopped = true;
}

/// @ignore All instances that are awake, as [instance, its layer], in the order in which each layer draws them
function __gma_order()
{
    var _out = [], _known = ds_map_create(), _layers = layer_get_all();
    for (var _i = 0; _i < array_length(_layers); _i++)
    {
        var _elements = layer_get_all_elements(_layers[_i]);
        for (var _k = 0; _k < array_length(_elements); _k++)
        {
            if (layer_get_element_type(_elements[_k]) != layerelementtype_instance) continue;
            var _id = layer_instance_get_instance(_elements[_k]);
            if (!instance_exists(_id) || _id.object_index == obj_automation) continue;
            _known[? real(_id.id)] = true;
            array_push(_out, [_id.id, _layers[_i]]);
        }
    }
    with (all) if (object_index != obj_automation && _known[? real(id)] == undefined) array_push(_out, [id, -1]);
    ds_map_destroy(_known);
    return _out;
}

/// @ignore
function __gma_thaw()
{
    var _a = __gma();
    if (_a.frozen == undefined) return;
    var _list = _a.frozen;
    _a.frozen = undefined;
    for (var _i = 0; _i < array_length(_list); _i++) instance_activate_object(_list[_i][0]);
    _a.woken = _list;
    time_source_resume(time_source_game);
    if (_a[$ "physics_stopped"] == true) { __gma_physics(true); _a.physics_stopped = false; }
}

/// @ignore Before anything is drawn. GameMaker puts whoever wakes up into its layer again in an order of its own, and only
/// after the event that woke it: instances that lie over each other would change places
function __gma_layers_restore()
{
    static _front = true;                            // who is put into a layer goes to its front (so it is in 2024.14)
    var _a = __gma();
    if (_a.woken == undefined) return;
    var _list = _a.woken, _n = array_length(_list);
    _a.woken = undefined;
    if (__gma_same_order(_list)) return;
    for (var _turn = 0; _turn < 2; _turn++)
    {
        var _aside = layer_create(16000);
        for (var _i = 0; _i < _n; _i++)
        {
            var _who = _list[_front ? _n - 1 - _i : _i][0], _layer = _list[_front ? _n - 1 - _i : _i][1];
            if (_layer == -1 || !instance_exists(_who) || _who.layer != _layer) continue;
            layer_add_instance(_aside, _who);
            layer_add_instance(_layer, _who);
        }
        layer_destroy(_aside);
        if (__gma_same_order(_list)) return;
        _front = !_front;
    }
}

/// @ignore
function __gma_same_order(_list)
{
    var _now = __gma_order();
    if (array_length(_now) != array_length(_list)) return false;
    for (var _i = 0; _i < array_length(_now); _i++) if (_list[_i][1] != -1 && _now[_i][0] != _list[_i][0]) return false;
    return true;
}

/// @ignore
function __gma_physics(_run)
{
    try { physics_pause_enable(!_run); return true; } catch (_e) { return false; }
}

/// @ignore The end of every frame, after everything was drawn
function __gma_frame_end()
{
    var _a = __gma();
    _a.begun = false;
    var _now = __gma_us();
    _a.frame_us = _now - _a.frame_from;
    _a.frame_from = _now;
    if (_a.fixed_clock > 0 && (!_a.paused || _a.steps > 0)) _a.clock_at += _a.fixed_clock;
    __gma_keep(_a.frame_times, _a.frame_us, 240);
    _a.elements = _a.elements_new; _a.elements_new = [];
    _a.texts = _a.texts_new; _a.texts_new = [];
    if (_a.steps > 0) _a.steps--;
    var _link = _a.link;
    if (_link != undefined)
    {
        __gma_record_frame();
        __gma_shots_take();
        __gma_waits_check();
        _link.frame();
    }
    if (!_a.running) return;
    __gma_guard();                                   // what a tool called may have put everything to sleep
    _a.frame++;
    __gma_input_frame();
    if (_a.paused && _a.steps <= 0) __gma_freeze(); else __gma_thaw();
}

/// @ignore The connection to the tool
function __GmaLink(_owner) constructor
{
    owner = _owner;
    sock = -1;
    open_at = 0;
    tried_at = 0;
    opened = false;
    ready = false;
    mine = "";                  // this side's number of the handshake
    theirs = "";
    wrong = 0;                  // connections whose code was wrong, one after another
    queue = [];
    heard_at = 0;               // when the tool was heard last, and the frames since then
    quiet = 0;
    piece = "";                 // the beginning of a message in pieces
    out = [];                   // pieces waiting to be sent: buffers
    flying = 0;                 // pieces sent and not yet confirmed
    keep = false;
    number = 0;

    static now = function() { return __gma_us() / 1000; }

    static close = function()
    {
        if (sock >= 0) network_destroy(sock);
        sock = -1;
        if (ready && !keep) __gma_let_go();
        ready = false;
        queue = [];
        piece = "";
        for (var _i = 0; _i < array_length(out); _i++) buffer_delete(out[_i]);
        out = [];
        flying = 0;
        if (owner.status == AutomationStatus.Connected) __gma_status_set(AutomationStatus.Waiting);
    }

    static connect = function()
    {
        tried_at = now();
        opened = false;
        sock = network_create_socket(network_socket_ws);
        if (__gma_web()) gmautomation_js_port(owner.port);
        if (sock >= 0) network_connect_raw_async(sock, owner.host, owner.port);
    }

    static send_text = function(_text)
    {
        if (sock < 0) return;
        if (__gma_web()) _text = gmautomation_js_ascii(_text);      // a browser's buffers don't write an emoji right
        var _size = string_byte_length(_text);
        if (_size > 30000 && ready) { send_big(_text, undefined); return; }
        var _b = buffer_create(_size + 1, buffer_fixed, 1);
        buffer_write(_b, buffer_text, _text);
        network_send_raw(sock, _b, _size, network_send_text);
        buffer_delete(_b);
    }

    /// Long answers and pictures: cut into pieces, and the tool confirms each, so no connection is filled faster than it empties
    static send_big = function(_text, _blob)
    {
        if (__gma_web()) _text = gmautomation_js_ascii(_text);
        var _tn = string_byte_length(_text), _bn = _blob == undefined ? 0 : buffer_get_size(_blob);
        var _whole = buffer_create(4 + _tn + _bn + 1, buffer_fixed, 1);
        buffer_write(_whole, buffer_u32, _tn);
        buffer_write(_whole, buffer_text, _text);
        if (_bn > 0) buffer_copy(_blob, 0, _bn, _whole, 4 + _tn);
        var _size = 4 + _tn + _bn, _max = 24000, _count = ceil(_size / _max);
        number = (number + 1) mod 60000;
        for (var _i = 0; _i < _count; _i++)
        {
            var _n = min(_max, _size - _i * _max);
            var _p = buffer_create(12 + _n, buffer_fixed, 1);
            buffer_write(_p, buffer_u16, 0x4147);
            buffer_write(_p, buffer_u16, number);
            buffer_write(_p, buffer_u32, _i);
            buffer_write(_p, buffer_u32, _count);
            __gma_buffer_slice(_whole, _i * _max, _n, _p, 12);
            array_push(out, _p);
        }
        buffer_delete(_whole);
        pump();
    }

    static pump = function()
    {
        while (flying < 8 && array_length(out) > 0)
        {
            var _b = out[0];
            if (network_send_raw(sock, _b, buffer_get_size(_b), network_send_binary) < 0) return;
            buffer_delete(_b);
            array_delete(out, 0, 1);
            flying++;
        }
    }

    /// Once a frame
    static frame = function()
    {
        if (sock < 0)
        {
            if (now() - tried_at > (wrong >= 3 ? 10000 : 1000)) connect();
            return;
        }
        if (!ready && now() - tried_at > (opened ? 8000 : 3000)) { close(); return; }       // Linux doesn't always say that nobody is there
        if (ready && ++quiet > 240 && now() - heard_at > 30000) { close(); return; }       // a tool says "alive" every 3 s
        pump();
        var _until = __gma_us() + clamp(owner.frame_us / 2, 8000, 100000), _guard = 0;     // a slow game answers as fast too
        while (array_length(queue) > 0 && _guard++ < 200 && __gma_us() < _until)
        {
            var _text = queue[0];
            array_delete(queue, 0, 1);
            take(_text);
            if (sock < 0) return;
        }
    }

    /// The Async Networking event
    static event = function()
    {
        if (async_load[? "id"] != sock || sock < 0) return;
        switch (async_load[? "type"])
        {
            case network_type_non_blocking_connect:
            case network_type_connect:
                if (!async_load[? "succeeded"]) { close(); return; }
                opened = true;
                mine = __gma_random_text(20);
                send_text("{\"t\":\"hello\",\"protocol\":" + string(__GMA_PROTOCOL) + ",\"run\":\"" + owner.run + "\",\"number\":\"" + mine + "\"}");
                break;
            case network_type_disconnect:
                close();
                break;
            case network_type_data:
                var _size = async_load[? "size"];
                if (_size <= 0) return;
                heard_at = now(); quiet = 0;
                if (_size > 65536 || array_length(queue) > 5000) { close(); return; }
                array_push(queue, __gma_buffer_text(async_load[? "buffer"], _size));
                if (!ready) { var _t = queue[0]; queue = []; take(_t); }
                break;
        }
    }

    static take = function(_text)
    {
        if (string_char_at(_text, 1) == "+")        // a piece of a long message
        {
            if (!ready || string_length(piece) + string_length(_text) > __GMA_MAX_MESSAGE) { close(); return; }
            piece += string_delete(_text, 1, 1);
            return;
        }
        if (piece != "") { _text = piece + _text; piece = ""; }
        var _m = json_decode(_text);
        if (!ds_exists(_m, ds_type_map)) { close(); return; }
        if (ready) command(_m); else handshake(_m);
        ds_map_destroy(_m);
    }

    /// First the tool proves that it knows the code, then the game does. Nothing about the game is said before that
    static handshake = function(_m)
    {
        if (_m[? "t"] != "prove") { close(); return; }
        theirs = string(_m[? "number"]);
        if (string_length(theirs) < 16 || _m[? "proof"] != __gma_proof(owner.code, "tool", mine, theirs))
        {
            wrong++;
            __gma_print("[automation] a program at port " + string(owner.port) + " doesn't know the code of this run");
            close();
            return;
        }
        wrong = 0;
        ready = true;
        keep = _m[? "keep"] == true;
        __gma_status_set(AutomationStatus.Connected);
        __gma_errors_take();
        send_text("{\"t\":\"ready\",\"proof\":\"" + __gma_proof(owner.code, "game", theirs, mine) + "\",\"info\":" + __gma_json(__gma_info(), 5, 500) + "}");
        __gma_print("[automation] a tool is connected");
    }

    static command = function(_m)
    {
        var _name = _m[? "c"], _id = _m[? "i"];
        if (_name == undefined)
        {
            if (_m[? "t"] == "got") { flying = max(0, flying - 1); pump(); }
            else if (_m[? "t"] == "bye") close();
            return;
        }
        var _me = self;                             // inside { } self would be the new struct
        var _c = { number: _id, args: _m[? "a"], later: false, link: _me };
        var _answer;
        try
        {
            _answer = __gma_command(string(_name), _c);
        }
        catch (_e)
        {
            refuse(_id, __gma_error_text(_e));
            return;
        }
        if (!_c.later) reply(_id, _answer);
    }

    static reply = function(_id, _value, _blob = undefined)
    {
        var _text = "{\"i\":" + string(_id) + ",\"f\":" + string(owner.frame) + ",\"r\":" + __gma_json(_value, 12, 20000) + "}";
        if (_blob != undefined) send_big(_text, _blob); else send_text(_text);
    }

    static refuse = function(_id, _why)
    {
        send_text("{\"i\":" + string(_id) + ",\"f\":" + string(owner.frame) + ",\"e\":" + json_stringify(string(_why)) + "}");
    }
}

/// @ignore What the tool is told about the game first
function __gma_info()
{
    var _a = __gma();
    return {
        version: GMAUTOMATION_VERSION, game: game_display_name, project: game_project_name, build: GM_build_type, config: os_get_config(), runtime: GM_runtime_version,
        platform: __gma_platform(), hooks: AUTOMATION_HOOKS, read_only: _a.read_only, run: _a.run, window: [window_get_width(), window_get_height()],
        fps: game_get_speed(gamespeed_fps), room_name: room_get_name(room),
    };
}

/// @ignore
function __gma_platform()
{
    if (__gma_web()) return "html5";
    switch (os_type)
    {
        case os_windows: return "windows";
        case os_macosx: return "macos";
        case os_linux: return "linux";
        case os_android: return "android";
        case os_ios: return "ios";
        case os_tvos: return "tvos";
    }
    return "other";
}

/// @ignore What an exception says. In a browser it can't be asked by the names of its fields
function __gma_error_text(_e, _long = false)
{
    if (is_string(_e)) return _e;
    var _text = __gma_web() ? gmautomation_js_error(_e, _long) : undefined;
    if (is_string(_text) && (_text != "" || _long)) return _text;
    try { if (_long) _text = _e.longMessage; } catch (_x) { }
    try { if (!is_string(_text) || _text == "") _text = _e.message; } catch (_x) { }
    return is_string(_text) && _text != "" ? _text : string(_e);
}

/// @ignore An error that stops the game: the tool gets it before the game ends
function __gma_errors_take()
{
    static _done = false;
    var _a = __gma();
    if (_done || !_a.take_errors) return;
    _done = true;
    exception_unhandled_handler(function(_e)
    {
        var _a = __gma();
        var _text = __gma_error_text(_e, true);
        if (_text == "") return 1;                  // GMAutomation.js tells it
        _a.error_text = _text;
        __gma_print("ERROR: " + _text);
        automation_log("ERROR: " + _text);
        if (_a.link != undefined && _a.link.ready) _a.link.send_text("{\"t\":\"error\",\"text\":" + json_stringify(string_copy(_text, 1, 8000)) + "}");
        return 1;
    });
}

/// @ignore
function __gma_buffer_text(_buffer, _size)
{
    var _b = buffer_create(_size + 1, buffer_fixed, 1);
    buffer_copy(_buffer, 0, _size, _b, 0);
    buffer_poke(_b, _size, buffer_u8, 0);
    buffer_seek(_b, buffer_seek_start, 0);
    var _t = buffer_read(_b, buffer_string);
    buffer_delete(_b);
    return _t;
}

/// @ignore A browser's buffer_copy walks through the whole source, whatever the size asked for, and its
/// buffer_base64_encode of a part makes wrong bytes where the part begins
function __gma_buffer_slice(_from, _at, _size, _to, _to_at)
{
    if (!__gma_web()) { buffer_copy(_from, _at, _size, _to, _to_at); return; }
    var _i = 0;
    for (; _i + 4 <= _size; _i += 4) buffer_poke(_to, _to_at + _i, buffer_u32, buffer_peek(_from, _at + _i, buffer_u32));
    for (; _i < _size; _i++) buffer_poke(_to, _to_at + _i, buffer_u8, buffer_peek(_from, _at + _i, buffer_u8));
}
