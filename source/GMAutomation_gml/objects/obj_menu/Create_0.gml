typing = false;
field = [440, 250, 400, 60];
demo_button("play", "PLAY", 440, 360, 400, 80, function() { room_goto(rm_game); });
demo_button("sound", "SOUND: ON", 440, 470, 190, 70, function()
{
    global.sound_on = !global.sound_on;
    with (obj_button) if (tag == "sound") label = global.sound_on ? "SOUND: ON" : "SOUND: OFF";
});
demo_button("lab", "LAB", 650, 470, 190, 70, function() { room_goto(rm_lab); });
