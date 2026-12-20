draw_set_colour(#1B3A6B); draw_rectangle(0, 0, 1280, 720, false);
draw_set_halign(fa_center); draw_set_valign(fa_middle); draw_set_colour(c_white);
draw_set_font(fnt_demo);
draw_text_transformed(640, 160, global.last_score >= 10 ? "YOU WIN!" : "GAME OVER", 2.4, 2.4, 0);
draw_text_transformed(640, 300, global.player.title + " caught " + string(global.last_score) + " coins", 1, 1, 0);
draw_set_halign(fa_left); draw_set_valign(fa_top);
draw_set_font(-1);
