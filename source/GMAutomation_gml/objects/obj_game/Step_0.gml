seconds -= delta_time / 1000000;
next_coin += delta_time / 1000000;
if (next_coin > 1 && instance_number(obj_coin) < 8)
{
    next_coin = 0;
    instance_create_layer(random_range(100, 1820), random_range(150, 1000), "Instances", obj_coin);
}
if (score_now >= goal || hearts <= 0 || seconds <= 0)
{
    global.last_score = score_now;
    global.player.best = max(global.player.best, score_now);
    automation_event("game_over", { points: score_now, won: score_now >= goal });
    show_debug_message("game over with " + string(score_now) + " coins");
    room_goto(rm_result);
}
if (keyboard_check_pressed(vk_escape)) room_goto(rm_menu);
