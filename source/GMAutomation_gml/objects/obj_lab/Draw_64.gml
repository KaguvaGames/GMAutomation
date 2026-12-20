draw_set_colour(c_white);
draw_text_transformed(40, 30, "LAB", 4, 4, 0);
draw_text(40, 120, "frame " + string(frames));
draw_text_transformed_color(40, 160, "coloured", 2, 2, 0, c_red, c_yellow, c_red, c_yellow, 1);
draw_set_halign(fa_right); draw_text_ext(600, 160, "right and wrapped in two lines", 20, 120); draw_set_halign(fa_left);
draw_set_colour(#FF0000); draw_rectangle(0, 640, 79, 719, false);
draw_set_colour(#00FF00); draw_rectangle(80, 640, 159, 719, false);
draw_set_colour(#0000FF); draw_rectangle(160, 640, 239, 719, false);
draw_set_colour(c_white);
