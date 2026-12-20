var _x = place[0], _y = place[1], _w = place[2], _h = place[3], _d = held ? 4 : 0;
draw_set_colour(#12305F); draw_roundrect_ext(_x, _y + 6, _x + _w, _y + _h + 6, 18, 18, false);
draw_set_colour(held ? #F0A01E : #F7B731); draw_roundrect_ext(_x, _y + _d, _x + _w, _y + _h + _d, 18, 18, false);
draw_set_colour(#12305F); draw_set_halign(fa_center); draw_set_valign(fa_middle);
draw_set_font(fnt_demo);
draw_text_transformed(_x + _w / 2, _y + _h / 2 + _d, label, 0.8, 0.8, 0);
draw_set_halign(fa_left); draw_set_valign(fa_top); draw_set_colour(c_white);
automation_element(tag, _x, _y, _w, _h, label);     // the test finds it by its name or its text
draw_set_font(-1);
