score_now = 0; goal = 10; hearts = 3; next_coin = 0; seconds = 60;
for (var _i = 0; _i < 4; _i++) instance_create_layer(random_range(100, 1820), random_range(150, 1000), "Instances", obj_coin);
demo_button("menu", "MENU", 1110, 16, 150, 54, function() { room_goto(rm_menu); });
automation_event("game_started");
