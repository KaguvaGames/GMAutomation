seen = {}; frames = 0; steps_alarm = 0; alarm[0] = 1; timer_ticks = 0; alarm_game = 0;
whole = 42; part = 0.125; big = int64(9007199254740993); negative = -7.5; words = "h\u00E9llo \"w\u00F6rld\" \u2713 \\ \n\t end"; yes = true; nothing = undefined;
list = [1, "two", [3, 4, { deep: "yes" }], undefined]; bag = { count: 3, inner: { tag: "core", numbers: [10, 20, 30] } };
odd = { x: 1, y: 2, speed: 5, depth: 6, visible: true, layer: "seven", direction: 8, name: "nine", id_number: 10 };
not_a_number = NaN; endless = infinity; picture = spr_coin; place_in = rm_game; someone = instance_find(obj_lab_target, 0); do_it = function() { return 1; };
map = ds_map_create(); map[? "gold"] = 12; dlist = ds_list_create(); ds_list_add(dlist, 5, "six");
loop = { me: undefined }; loop.me = loop; long_list = array_create(1000, 7);
typed = ""; lab_keys = ""; gui_at = [0, 0]; room_at = [0, 0]; raw_at = [0, 0]; taps = 0; tap_at = [0, 0]; wheel = 0; pads = 0; dice = []; second = [0, 0, 0]; held_frames = 0; path_seen = [];
time_a = 0; time_b = 0; focus = false; moves = 0; pad_value = 0;
if (variable_global_exists("lab_ticker_now") && time_source_exists(global.lab_ticker_now)) time_source_destroy(global.lab_ticker_now);     // a browser keeps it through game_restart
ticker = time_source_create(time_source_game, 1, time_source_units_frames, function() { if (instance_exists(obj_lab)) obj_lab.timer_ticks++; }, [], -1);
time_source_start(ticker); global.lab_ticker_now = ticker;
automation_name("lab");
var _n = 0;
with (obj_lab_target) { automation_name("coin"); number = _n++; }
automation_register("lab_add", function(_p, _q) { return _p + _q; }, "adds two numbers");
automation_register("lab_crash", function() { var _never = { }; return _never.missing + 1; }, "an error inside a function");
automation_register("lab_die", function() { obj_lab.die_soon = true; return true; }, "stops the game with an error");
automation_register("lab_big", function(_n) { return string_repeat("0123456789", _n); }, "a long text: lab_big(times ten letters)");
automation_register("lab_fill", function(_n) { repeat (_n) instance_create_depth(irandom(1280), irandom(700), 10, obj_lab_dust); return instance_number(obj_lab_dust); }, "many instances");
automation_register("lab_hide", function() { instance_deactivate_object(obj_lab_dust); return true; }, "puts the dust to sleep, as a game may do itself");
automation_register("lab_count", function() { return instance_number(obj_lab_dust); }, "instances of dust that are awake");
automation_register("lab_destroy_all", function() { with (all) instance_destroy(); return true; }, "a game that destroys everything");
automation_register("lab_sleep_all", function() { instance_deactivate_all(false); call_later(5, time_source_units_frames, function() { instance_activate_all(); }); return true; }, "a game that puts everything to sleep");
die_soon = false; nap = false;
automation_register("lab_nap", function(_on) { obj_lab.nap = _on; return true; }, "every frame: all but the lab to sleep, then awake what is near");
demo_button("menu", "MENU", 1110, 16, 150, 54, function() { room_goto(rm_menu); });
