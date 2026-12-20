/// Makes a button. The tag is the name that tests use
function demo_button(_tag, _label, _x, _y, _w, _h, _action)
{
    var _b = instance_create_depth(0, 0, -100, obj_button);
    _b.tag = _tag; _b.label = _label; _b.place = [_x, _y, _w, _h]; _b.action = _action;
    return _b;
}

/// Counts something that happened, for the lab
function lab_count(_what)
{
    if (!instance_exists(obj_lab)) return;
    obj_lab.seen[$ _what] = (obj_lab.seen[$ _what] ?? 0) + 1;
}
