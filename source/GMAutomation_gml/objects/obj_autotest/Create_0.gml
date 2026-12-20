lines = ""; good = 0; bad = 0; at = -1; waiting = undefined; list = []; since = current_time; autotest_keep = 0;
autotest_log("GMAutomation " + GMAUTOMATION_VERSION + ", " + __gma_platform() + ", configuration " + os_get_config());
if (AUTOMATION_ENABLED)
{
    autotest_check("started", automation_status() == AutomationStatus.Waiting && string_length(automation_code()) == 14);
    var _first = automation_code();
    automation_start();
    autotest_check("started twice: the same run", automation_code() == _first);
    automation_stop();
    automation_start();
    autotest_check("every run has another code", automation_code() != _first, _first);
    list = autotest_list();
}
else autotest_release();
at = 0;
