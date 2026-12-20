draw_set_colour(#12305F); draw_set_alpha(0.75); draw_rectangle(0, 0, 1280, 84, false); draw_set_alpha(1);
draw_set_colour(c_white); draw_set_valign(fa_middle);
draw_set_font(fnt_demo);
draw_text_transformed(24, 42, "Coins " + string(score_now) + "/" + string(goal), 0.8, 0.8, 0);
draw_text_transformed(330, 42, "Hearts " + string(hearts), 0.8, 0.8, 0);
draw_text_transformed(600, 42, "Time " + string(ceil(max(0, seconds))), 0.8, 0.8, 0);
draw_set_valign(fa_top);
draw_text_transformed(24, 685, "Arrows, gamepad, or hold where the hero should go. Coins can be tapped too.", 0.52, 0.52, 0);
draw_set_font(-1);
