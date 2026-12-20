// GMAutomation in a browser: the real mouse, fingers, keys and gamepads, the clock, and pictures of the game.
// With the configuration "Automation" the game's own calls go through GMAutomation, and the browser's runner gives no way
// to ask its own functions behind that. So the page is asked itself. Nothing here talks to the network.
(function () {
    "use strict";
    var slots = [], keys = {}, wheel = 0, wheelNow = 0, pads = [], ready = false;
    for (var i = 0; i < 5; i++) slots.push({ id: null, x: 0, y: 0, now: 0, seen: 0, before: 0, hit: 0 });

    function canvas() { return document.getElementById("canvas") || document.getElementsByTagName("canvas")[0]; }

    function place(e, s) {
        var c = canvas();
        if (!c) return;
        var r = c.getBoundingClientRect();
        if (r.width > 0 && r.height > 0) {
            s.x = (e.clientX - r.left) * c.width / r.width;
            s.y = (e.clientY - r.top) * c.height / r.height;
        }
    }

    function slot(e) {
        if (e.pointerType === "mouse") return slots[0];
        var k, free = null;
        for (k = 0; k < 5; k++) if (slots[k].id === e.pointerId) return slots[k];
        for (k = 0; k < 5; k++) if (slots[k].id === null) { free = slots[k]; break; }
        if (free) free.id = e.pointerId;
        return free;
    }

    function start() {
        if (ready || typeof window === "undefined") return;
        ready = true;
        var bits = { 0: 2, 2: 4, 1: 8 };          // the page's button -> mb_left, mb_right, mb_middle as a bit
        window.addEventListener("pointermove", function (e) { if (e.pointerType === "mouse" || e.buttons) { var s = slot(e); if (s) place(e, s); } }, true);
        window.addEventListener("pointerdown", function (e) { var s = slot(e); if (s) { place(e, s); s.now |= bits[e.button] || 0; s.hit |= bits[e.button] || 0; } }, true);
        var up = function (e) { var s = slot(e); if (s) { place(e, s); s.now &= ~(bits[e.button] || (e.type === "pointercancel" ? 14 : 0)); if (e.pointerType !== "mouse") s.id = null; } };
        window.addEventListener("pointerup", up, true);
        window.addEventListener("pointercancel", up, true);
        window.addEventListener("wheel", function (e) { wheel = e.deltaY < 0 ? 1 : (e.deltaY > 0 ? -1 : wheel); }, { capture: true, passive: true });
        window.addEventListener("keydown", function (e) { var k = keys[e.keyCode] || (keys[e.keyCode] = { now: false, hit: false, seen: false, before: false }); if (!e.repeat) { k.now = true; k.hit = true; } }, true);
        window.addEventListener("keyup", function (e) { if (keys[e.keyCode]) keys[e.keyCode].now = false; }, true);
        window.addEventListener("blur", function () { for (var k in keys) keys[k].now = false; for (var s = 0; s < 5; s++) slots[s].now = 0; });
    }

    // once a frame: what came since the last one is what the game sees in the next. A press that is already over counts for one frame
    window.gmautomation_js_frame = function () {
        start();
        var k, s;
        for (k = 0; k < 5; k++) { s = slots[k]; s.before = s.seen; s.seen = s.now | s.hit; s.hit = 0; }
        for (k in keys) { s = keys[k]; s.before = s.seen; s.seen = s.now || s.hit; s.hit = false; }
        wheelNow = wheel; wheel = 0;
        var list = navigator.getGamepads ? navigator.getGamepads() : [];
        for (k = 0; k < 12; k++) {
            var g = list[k], old = pads[k];
            if (!g || !g.connected) { pads[k] = null; continue; }
            pads[k] = { values: g.buttons.map(function (b) { return b.value; }), axes: g.axes.slice(0), before: old ? old.values : [] };
        }
        return 0;
    };
    window.gmautomation_js_pointer = function (device, axis) { var s = slots[device]; return s ? (axis ? s.y : s.x) : 0; };
    window.gmautomation_js_button = function (device, button, what) {
        var s = slots[device];
        if (!s) return 0;
        if (button === 0) return what === 0 && !s.seen ? 1 : 0;
        var bit = button < 0 ? 14 : 1 << button, now = (s.seen & bit) !== 0, was = (s.before & bit) !== 0;
        return (what === 0 ? now : what === 1 ? now && !was : was && !now) ? 1 : 0;
    };
    window.gmautomation_js_key = function (key, what) {
        if (key <= 1) {
            var any = false;
            for (var k in keys) if (window.gmautomation_js_key(Number(k), what)) any = true;
            return (key === 1 ? any : what === 0 && !any) ? 1 : 0;
        }
        var s = keys[key];
        if (!s) return 0;
        return (what === 0 ? s.seen : what === 1 ? s.seen && !s.before : s.before && !s.seen) ? 1 : 0;
    };
    window.gmautomation_js_clear = function (what, number) {
        if (what === 0) { var m = number < 0 ? 0 : ~(1 << number); slots[0].now &= m; slots[0].seen &= m; slots[0].before &= m; }
        if (what === 1) delete keys[number];
        if (what === 2) { keys = {}; for (var k = 0; k < 5; k++) slots[k].now = slots[k].seen = slots[k].before = 0; }
        return 0;
    };
    window.gmautomation_js_wheel = function () { return wheelNow; };
    // what 0: is it there, 1: value of a button, 2: pressed now, 3: released now, 4: an axis
    window.gmautomation_js_pad = function (device, what, number) {
        var p = pads[device];
        if (!p) return 0;
        var now = p.values[number] || 0, was = p.before[number] || 0;
        switch (what) {
            case 0: return 1;
            case 1: return now;
            case 2: return now >= 0.5 && was < 0.5 ? 1 : 0;
            case 3: return now < 0.5 && was >= 0.5 ? 1 : 0;
            case 4: return p.axes[number] || 0;
        }
        return 0;
    };
    window.gmautomation_js_focus = function () { return document.hasFocus() ? 1 : 0; };
    window.gmautomation_js_clock = function () { start(); return Math.floor(performance.now() * 1000); };
    window.gmautomation_js_random = function () { var a = new Uint32Array(4); crypto.getRandomValues(a); return a.join("-"); };
    // An error stops the game with a message box, which would also stop the page: the tool gets the text instead
    var port = 0, link = null, told = false;
    function tell(text) {
        if (text === undefined || text === null || text === "") return;
        told = true;
        console.error("[automation] " + text);
        if (link && link.readyState === 1) link.send(JSON.stringify({ t: "error", text: String(text).slice(0, 8000) }));
    }
    window.gmautomation_js_port = function (number) {
        if (!port) {
            var send = WebSocket.prototype.send;
            WebSocket.prototype.send = function () { if (String(this.url).indexOf(":" + port + "/") > 0 || String(this.url).endsWith(":" + port)) link = this; return send.apply(this, arguments); };
            window.alert = tell;
            window.addEventListener("error", function (e) { tell(window.gmautomation_js_error(e.error, true) || e.message); });
        }
        port = number;
        return 0;
    };
    // JSON with everything beyond ASCII written as \\uXXXX
    window.gmautomation_js_ascii = function (text) {
        return String(text).replace(/[^\x00-\x7e]/g, function (c) { return "\\u" + ("000" + c.charCodeAt(0).toString(16)).slice(-4); });
    };
    // members of a struct that the runner keeps under their plain name
    window.gmautomation_js_has = function (o, name) { return o && typeof o === "object" && Object.prototype.hasOwnProperty.call(o, name) ? 1 : 0; };
    window.gmautomation_js_get = function (o, name) { return o[name]; };
    window.gmautomation_js_set = function (o, name, value) { o[name] = value; return 0; };
    // what an exception says: the runner shortens the names of its fields, but keeps their order: the message, then the long message
    window.gmautomation_js_error = function (e, long) {
        if (e === null || typeof e !== "object") return String(e);
        if (e instanceof Error) return long ? String(e.stack || e.message) : e.message;
        var l = Object.keys(e).map(function (k) { return e[k]; }).filter(function (v) { return typeof v === "string" && v && v.indexOf("___struct___") < 0; });
        // GameMaker gives its handler an error without a text. The browser's own event, which comes next, has it
        if (!l.length && long) setTimeout(function () { if (!told) tell("an error stopped the game; the browser gave no text"); }, 300);
        return (long && l[1]) || l[0] || "";
    };
    // the canvas as a PNG in base64. It must be asked while the frame is drawn: afterwards the browser empties it
    window.gmautomation_js_shot = function () {
        try { return canvas().toDataURL("image/png").split(",")[1] || ""; } catch (e) { return ""; }
    };
})();
