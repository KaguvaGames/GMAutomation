// Once, when the game starts. In every configuration but "Automation" this line does nothing.
automation_start();

global.player = { title: "Player", best: 0, coins: 0 };
global.sound_on = true;
global.last_score = 0;

// what a test may ask of this game
automation_register("give_coins", function(_count) { global.player.coins += _count; return global.player.coins; }, "adds coins to the purse: give_coins(count)");
automation_register("win", function() { with (obj_game) score_now = goal; return instance_exists(obj_game); }, "collects everything that is missing for the goal");
randomise();

if (autotest_wanted()) instance_create_depth(0, 0, 0, obj_autotest);
