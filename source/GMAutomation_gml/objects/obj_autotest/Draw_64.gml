// in a drawing event: those go on while the game is paused
if (at < 0) return;
if (waiting != undefined)
{
    if (!waiting.got && current_time - since < 15000) return;
    var _t = list[at], _fine = false, _want = _t[3];
    if (is_string(_want)) _fine = waiting.got && !waiting.good && string_pos(_want, waiting.answer) > 0;
    else if (waiting.got && waiting.good) { try { _fine = _want(waiting.answer); } catch (_e) { _fine = false; } }
    if (_t[1] == "screenshot") _fine = _fine && waiting.blob > 1000;
    autotest_check(_t[0], _fine, waiting.got ? waiting.answer : "no answer");
    waiting = undefined;
    at++;
}
if (at < array_length(list))
{
    since = current_time;
    waiting = autotest_give(list[at][1], list[at][2]);
    return;
}
at = -1;
if (AUTOMATION_ENABLED)
{
    automation_stop();
    autotest_check("stopped", automation_status() == AutomationStatus.Off && automation_code() == "" && !__gma().running);
}
autotest_log(string(good) + " ok, " + string(bad) + " failed");
autotest_log(bad == 0 ? "RESULT=PASS" : "RESULT=FAIL");
call_later(30, time_source_units_frames, function() { game_end(); });
