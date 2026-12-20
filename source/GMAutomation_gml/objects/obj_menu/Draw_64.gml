draw_set_colour(#1B3A6B); draw_rectangle(0, 0, 1280, 720, false);
for (var _i = 0; _i < 14; _i++)
{
    draw_set_colour(_i mod 2 ? #20457E : #1E4075);
    draw_rectangle(_i * 100 - 60, 0, _i * 100 + 40, 720, false);
}
draw_set_halign(fa_center); draw_set_valign(fa_middle);
draw_set_font(fnt_demo);
draw_set_colour(#0D1F3C); draw_text_transformed(643, 114, "COIN CATCHER", 2, 2, 0);
draw_set_colour(c_white); draw_text_transformed(640, 110, "COIN CATCHER", 2, 2, 0);
draw_text_transformed(640, 190, "the sample game of GMAutomation", 0.64, 0.64, 0);
draw_set_colour(typing ? c_white : #C9D8F0); draw_roundrect_ext(field[0], field[1], field[0] + field[2], field[1] + field[3], 12, 12, false);
draw_set_colour(#12305F);
draw_text_transformed(640, 280, global.player.title + (typing && (current_time div 400) mod 2 ? "_" : ""), 0.8, 0.8, 0);
automation_element("name", field[0], field[1], field[2], field[3], global.player.title);
draw_set_colour(#F7B731);
draw_text_transformed(640, 600, "Best: " + string(global.player.best) + "    Coins: " + string(global.player.coins), 0.72, 0.72, 0);
draw_set_halign(fa_left); draw_set_valign(fa_top); draw_set_colour(c_white);
draw_set_font(-1);
