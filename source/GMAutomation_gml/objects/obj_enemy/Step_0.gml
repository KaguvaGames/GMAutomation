if (--turn <= 0) { turn = irandom_range(40, 120); dir += random_range(-90, 90); }
x += lengthdir_x(4, dir); y += lengthdir_y(4, dir);
if (x < 60 || x > room_width - 60) { dir = 180 - dir; x = clamp(x, 60, room_width - 60); }
if (y < 140 || y > room_height - 60) { dir = -dir; y = clamp(y, 140, room_height - 60); }
