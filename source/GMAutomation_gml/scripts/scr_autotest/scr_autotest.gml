// The self-test inside the game, without a tool: -autotest, the environment variable GMAUTOMATION_AUTOTEST=1, or
// ?autotest=1 in a browser. Writes gmautomation_autotest_log.txt, whose last line is RESULT=PASS or RESULT=FAIL.
// The long test is the one from outside: tests/lab.

function autotest_wanted()
{
    for (var _i = 0; _i <= parameter_count(); _i++) if (string_pos("autotest", parameter_string(_i)) > 0) return true;
    return os_browser == browser_not_a_browser && environment_get_variable("GMAUTOMATION_AUTOTEST") != "";
}

function autotest_log(_text)
{
    show_debug_message("[autotest] " + _text);
    obj_autotest.lines += _text + "\n";
    var _f = file_text_open_write("gmautomation_autotest_log.txt");
    file_text_write_string(_f, obj_autotest.lines);
    file_text_close(_f);
}

function autotest_check(_name, _ok, _more = "")
{
    if (_ok) obj_autotest.good++; else obj_autotest.bad++;
    autotest_log((_ok ? "ok   " : "FAIL ") + _name + (_ok ? "" : "   " + string(_more)));
}

/// What a build without the configuration Automation must be: untouched
function autotest_release()
{
    autotest_check("automation_start says no", automation_start() == false);
    autotest_check("also with a code and a port", automation_start({ code: "000000000000", port: 47850 }) == false);
    autotest_check("off", automation_status() == AutomationStatus.Off && automation_code() == "" && !automation_is_connected());
    autotest_check("no object", !instance_exists(obj_automation));
    automation_name("me");
    automation_element("e", 0, 0, 1, 1);
    automation_event("e", 5);
    automation_log("e");
    autotest_check("nothing is kept", !variable_instance_exists(id, "automation_tag") && array_length(__gma().events) == 0 && array_length(__gma().log) == 0 && array_length(__gma().elements_new) == 0);
    autotest_check("no functions are replaced", !AUTOMATION_HOOKS);
    automation_stop();
}

/// Where the answers of a command go instead of to a tool
function AutotestLink() constructor
{
    ready = true;
    got = false;
    good = false;
    answer = undefined;
    blob = 0;
    static reply = function(_id, _value, _blob = undefined)
    {
        got = true;
        good = true;
        var _text = __gma_json(_value, 12, 20000);
        answer = _text == "null" ? undefined : json_parse(_text);
        blob = _blob == undefined ? 0 : buffer_get_size(_blob);
    }
    static refuse = function(_id, _why) { got = true; good = false; answer = _why; }
}

/// Gives one command as a tool would
function autotest_give(_command, _args)
{
    var _link = new AutotestLink(), _map = json_decode(_args);
    var _c = { number: 1, args: _map, later: false, link: _link };
    try
    {
        var _r = __gma_command(_command, _c);
        if (!_c.later) _link.reply(1, _r);
    }
    catch (_e) { _link.refuse(1, __gma_error_text(_e)); }
    ds_map_destroy(_map);
    return _link;
}

/// [name, command, arguments, what the answer must be like]. A test without a function must be refused, with this word in the reason
function autotest_list()
{
    var _ok = function(_a) { return true; };
    return [
        ["a room", "room", "{\"room\":\"rm_lab\",\"timeout\":3000}", function(_a) { return room == rm_lab; }],
        ["some frames", "wait", "{\"for\":\"frames\",\"count\":5}", _ok],
        ["status", "status", "{}", function(_a) { return struct_get(_a, "room") == "rm_lab" && struct_get(_a, "paused") == false; }],
        ["a number", "get", "{\"object\":\"obj_lab\",\"path\":\"whole\"}", function(_a) { return _a == 42; }],
        ["a text with every kind of letter", "get", "{\"object\":\"obj_lab\",\"path\":\"words\"}", function(_a) { return _a == obj_lab.words; }],
        ["a deep value", "get", "{\"object\":\"obj_lab\",\"path\":\"bag.inner.numbers[1]\"}", function(_a) { return _a == 20; }],
        ["names that a browser build shortens", "get", "{\"object\":\"obj_lab\",\"path\":\"odd.layer\"}", function(_a) { return _a == "seven"; }],
        ["set", "set", "{\"object\":\"obj_lab\",\"path\":\"bag.inner.tag\",\"value\":\"\\\"new\\\"\"}", function(_a) { return obj_lab.bag.inner.tag == "new"; }],
        ["a wrong name", "get", "{\"object\":\"obj_lab\",\"path\":\"nowhere\"}", "nowhere"],
        ["a wrong command", "explode", "{}", "unknown"],
        ["a wrong function", "call", "{\"function\":\"game_end\"}", "registered"],
        ["a registered function", "call", "{\"function\":\"lab_add\",\"values\":\"[2,3]\"}", function(_a) { return _a == 5; }],
        ["instances", "instances", "{\"object\":\"obj_lab_target\",\"where\":\"[[\\\"x\\\",\\\">\\\",1000]]\"}", function(_a) { return struct_get(_a, "count") == 1; }],
        ["tap an instance", "tap", "{\"object\":\"obj_lab_target\",\"index\":0,\"timeout\":1000}", function(_a) { return struct_get(obj_lab.seen, "target_left_press") == 1; }],
        ["tap the GUI", "tap", "{\"x\":333,\"y\":222,\"space\":\"gui\",\"timeout\":1000}", function(_a) { return !AUTOMATION_HOOKS || (obj_lab.gui_at[0] == 333 && obj_lab.gui_at[1] == 222); }],
        ["a target that never comes", "tap", "{\"name\":\"nobody\",\"timeout\":200}", "isn't there"],
        ["a key", "key", "{\"key\":65}", function(_a) { return struct_get(obj_lab.seen, "key_a") == 1; }],
        ["type", "type", "{\"text\":\"hi \u00E9\"}", function(_a) { return string_pos("hi \u00E9", keyboard_string) > 0; }],
        ["a gamepad", "pad", "{\"pad\":2,\"plug\":true,\"axis\":0,\"value\":0.5}", _ok],
        ["pause", "pause", "{}", _ok],
        ["drawn while paused", "wait", "{\"for\":\"frames\",\"count\":3}", function(_a) { autotest_keep = __gma_read(instance_find(obj_lab, 0), "frames"); return __gma().paused; }],
        ["exactly 7 frames", "step", "{\"count\":8}", function(_a) { return __gma_read(instance_find(obj_lab, 0), "frames") == autotest_keep + 7; }],
        ["resume", "resume", "{}", _ok],
        ["a picture", "screenshot", "{}", _ok],
        ["speed and memory", "stats", "{}", function(_a) { return struct_get(_a, "fps") > 1; }],
        ["back", "restart", "{\"what\":\"room\",\"timeout\":3000}", function(_a) { return room == rm_lab && obj_lab.taps == 0; }],
        ["the menu", "room", "{\"room\":\"rm_menu\"}", function(_a) { return room == rm_menu; }],
        ["nothing hangs on", "release", "{}", function(_a) { return !__gma_input().used; }],
    ];
}
