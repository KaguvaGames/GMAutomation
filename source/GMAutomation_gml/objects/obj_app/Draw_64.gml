// on a phone without a cable, the tool needs this code
if (automation_status() == AutomationStatus.Waiting)
{
    draw_set_halign(fa_right); draw_set_valign(fa_bottom);
    draw_set_font(fnt_demo);
    draw_text_transformed_color(display_get_gui_width() - 12, display_get_gui_height() - 8, "waiting for a test tool, code " + automation_code(), 0.48, 0.48, 0, c_white, c_white, c_white, c_white, 0.6);
    draw_set_halign(fa_left); draw_set_valign(fa_top);
}
draw_set_font(-1);
