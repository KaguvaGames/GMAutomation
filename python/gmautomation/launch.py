"""Starts a game and connects to it, on this computer, an Android device, the iOS simulator or a browser; or finds one
that is already running.

What can be started (launch):
    MyGame.exe, a folder with one .exe      Windows
    MyGame.app                              Mac; with an iOS simulator app: "ios:MyGame.app"
    a program or an .AppImage               Linux
    a folder with index.html, or that file  a browser (Edge, Chrome or Chromium) without a window
    http://localhost:.../                   a page that is served already
    game.apk, android:com.my.game           the Android device or emulator of adb
    ios:MyGame.app, ios:com.my.game         the iOS simulator that is booted
"""
import atexit
import functools
import glob
import http.server
import json
import os
import plistlib
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import zipfile

from .game import Game
from .wire import PORT, AutomationError, Hub, clean_code, is_local_origin, new_code

START_SECONDS = 60


class Process:
    """What was started, and how it is ended"""

    def __init__(self, process=None, stop=None, alive=None):
        self.process, self._stop, self._alive = process, stop, alive

    def alive(self):
        if self._alive:
            return self._alive()
        return self.process is None or self.process.poll() is None

    def stop(self, wait=5):
        RUNNING.discard(self)
        if self.process:
            try:
                self.process.wait(wait)
            except subprocess.TimeoutExpired:
                self.process.terminate()
                try:
                    self.process.wait(5)
                except subprocess.TimeoutExpired:
                    self.process.kill()
        if self._stop:
            self._stop()


RUNNING = set()


@atexit.register
def stop_all():
    """A test that breaks off must not leave its game behind"""
    for p in list(RUNNING):
        p.stop(0)


def run(*command, check=True, timeout=120, env=None):
    try:
        r = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout, env=env)
    except (OSError, subprocess.TimeoutExpired) as e:
        raise AutomationError("%s: %s" % (command[0], e))
    out = r.stdout.decode("utf-8", "replace")
    if check and r.returncode:
        raise AutomationError("%s failed: %s" % (" ".join(command[:4]), out.strip()[-600:]))
    return out


# ---- this computer

def start_program(path, given, args):
    env = dict(os.environ, GMAUTOMATION=given)      # not on the command line: other users of the computer can read that
    if not os.access(path, os.X_OK):
        raise AutomationError("%s can't be run" % path)
    return Process(subprocess.Popen([os.path.abspath(path)] + args, cwd=os.path.dirname(os.path.abspath(path)), env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL))


def start_mac(path, given, args):
    """Through "open": a program with a window that is started directly from a remote shell can't reach the screen"""
    inside = os.path.join(os.path.realpath(path), "Contents", "MacOS") + "/"
    find = lambda: {int(p) for p in run("pgrep", "-f", inside, check=False).split()}
    before = find()
    run("open", "-n", "-a", os.path.abspath(path), "--env", "GMAUTOMATION=" + given, *(["--args"] + args if args else []))
    began = time.monotonic()
    mine = set()

    def alive():
        mine.update(find() - before)
        return bool(mine & find()) or time.monotonic() - began < 15

    def stop():
        mine.update(find() - before)
        for _ in range(20):
            if not mine & find():
                return
            time.sleep(0.25)
        for p in mine & find():
            os.kill(p, signal.SIGKILL)
    return Process(stop=stop, alive=alive)


# ---- a browser

def find_browser():
    given = os.environ.get("GMAUTOMATION_BROWSER")
    if given:
        return given
    names = [r"%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe", r"%ProgramFiles%\Microsoft\Edge\Application\msedge.exe", r"%ProgramFiles%\Google\Chrome\Application\chrome.exe",
             r"%LocalAppData%\Google\Chrome\Application\chrome.exe", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
             "google-chrome", "chromium", "chromium-browser", "microsoft-edge"]
    for n in names:
        n = os.path.expandvars(n)
        if os.path.isfile(n):
            return n
        if os.sep not in n and shutil.which(n):
            return shutil.which(n)
    raise AutomationError("no Edge, Chrome or Chromium was found. Put the path of one into the environment variable GMAUTOMATION_BROWSER")


class _Quiet(http.server.SimpleHTTPRequestHandler):
    extensions_map = dict(http.server.SimpleHTTPRequestHandler.extensions_map, **{".wasm": "application/wasm", ".js": "text/javascript", ".unx": "application/octet-stream", "": "application/octet-stream"})

    def log_message(self, *_):
        pass

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()


def start_web(where, given, args, size, headed):
    server, cleanup = None, []
    if re.match("https?://", where):
        url = where
    else:
        if where.lower().endswith(".zip"):
            d = tempfile.mkdtemp(prefix="gmautomation_site_")
            with zipfile.ZipFile(where) as z:
                z.extractall(d)
            cleanup.append(d)
            where = d
        folder = where if os.path.isdir(where) else os.path.dirname(os.path.abspath(where))
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(_Quiet, directory=folder))
        threading.Thread(target=server.serve_forever, daemon=True).start()
        url = "http://127.0.0.1:%d/%s" % (server.server_address[1], "index.html" if os.path.isdir(where) else os.path.basename(where))
    url += ("&" if "?" in url else "?") + "automation=" + given
    profile = tempfile.mkdtemp(prefix="gmautomation_browser_")
    cleanup.append(profile)
    command = [find_browser(), "--user-data-dir=" + profile, "--no-first-run", "--no-default-browser-check", "--disable-extensions", "--disable-background-timer-throttling", "--disable-sync",
               "--disable-backgrounding-occluded-windows", "--disable-renderer-backgrounding", "--disable-component-update", "--autoplay-policy=no-user-gesture-required", "--window-size=%d,%d" % size]
    if not headed:
        command += ["--headless=new", "--mute-audio", "--enable-unsafe-swiftshader", "--force-device-scale-factor=1", "--hide-scrollbars"]
    if sys.platform.startswith("linux") and not headed:
        command += ["--no-sandbox"] if hasattr(os, "geteuid") and os.geteuid() == 0 else []
    p = subprocess.Popen(command + args + [url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL, start_new_session=os.name != "nt")

    def stop():
        if os.name == "nt":         # the window of the browser may belong to a child: the whole tree goes
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        else:
            try:
                os.killpg(p.pid, signal.SIGKILL)
            except OSError:
                pass
        if server:
            server.shutdown()
            server.server_close()
        for _ in range(20):
            for d in cleanup:
                shutil.rmtree(d, ignore_errors=True)
            if not any(os.path.exists(d) for d in cleanup):
                break
            time.sleep(0.2)
    return Process(stop=stop, alive=lambda: p.poll() is None)


# ---- Android, through adb

def find_adb():
    for base in (os.environ.get("ANDROID_HOME"), os.environ.get("ANDROID_SDK_ROOT"), os.path.expanduser("~/Library/Android/sdk"), os.path.expandvars(r"%LocalAppData%\Android\Sdk")):
        for n in ("adb", "adb.exe"):
            if base and os.path.isfile(os.path.join(base, "platform-tools", n)):
                return os.path.join(base, "platform-tools", n)
    if shutil.which("adb"):
        return shutil.which("adb")
    raise AutomationError("adb wasn't found: set ANDROID_HOME to the folder of the Android SDK")


def apk_package(path):
    """The name of the app inside an .apk: the first long word of its binary manifest that looks like one after "package" """
    with zipfile.ZipFile(path) as z:
        data = z.read("AndroidManifest.xml")
    count, _, flags, start = [int.from_bytes(data[8 + i:12 + i], "little") for i in (8, 12, 16, 20)]
    words = []
    for i in range(count):
        at = 8 + start + int.from_bytes(data[36 + i * 4:40 + i * 4], "little")
        if flags & 256:
            n = data[at + 1] if data[at] < 128 else data[at + 2]
            at += 2 if data[at] < 128 else 4
            words.append(data[at:at + n].decode("utf-8", "replace"))
        else:
            n = int.from_bytes(data[at:at + 2], "little")
            words.append(data[at + 2:at + 2 + n * 2].decode("utf-16-le", "replace"))
    # the first element is <manifest package="...">: look for its attribute
    at = 8 + int.from_bytes(data[12:16], "little")
    while at + 8 < len(data):
        kind, size = int.from_bytes(data[at:at + 2], "little"), int.from_bytes(data[at + 4:at + 8], "little")
        if kind == 0x0102:
            n = int.from_bytes(data[at + 28:at + 30], "little")
            for i in range(n):
                a = at + 36 + i * 20
                if words[int.from_bytes(data[a + 4:a + 8], "little")] == "package":
                    return words[int.from_bytes(data[a + 8:a + 12], "little")]
            break
        at += max(8, size)
    raise AutomationError("the name of the app wasn't found in " + path)


def android_code(adb, run_name):
    """The game wrote its code into the log of the device, which only the device's owner and adb can read"""
    m = re.findall(r"code ([0-9A-Z]{4}-[0-9A-Z]{4}-[0-9A-Z]{4}), run " + re.escape(run_name), run(*adb, "logcat", "-d", "-v", "raw", "-s", "yoyo:V", check=False))
    return clean_code(m[-1]) if m else None


def start_android(where, hub, args, device):
    adb = [find_adb()] + (["-s", device] if device else [])
    if where.lower().endswith(".apk"):
        package = apk_package(where)
        run(*adb, "install", "-r", "-g", where, timeout=600)
    else:
        package = where
    if not re.fullmatch(r"[\w.]+", package):
        raise AutomationError("%r isn't the name of an app" % package)
    run(*adb, "reverse", "tcp:%d" % PORT, "tcp:%d" % hub.port)
    run(*adb, "shell", "am", "force-stop", package)
    hub.code, hub.find_code = None, lambda r: android_code(adb, r)
    m = re.findall(r"^\s*(%s/\S+)" % re.escape(package), run(*adb, "shell", "cmd", "package", "resolve-activity", "--brief", "-c", "android.intent.category.LAUNCHER", package), re.M)
    if not m:
        raise AutomationError("the app %s isn't on the device" % package)
    run(*adb, "shell", "am", "start", "-n", m[-1])

    def stop():
        run(*adb, "shell", "am", "force-stop", package, check=False)
        run(*adb, "reverse", "--remove", "tcp:%d" % PORT, check=False)
    return Process(stop=stop, alive=lambda: True)


# ---- the iOS simulator

def start_ios(where, given, args, device):
    device = device or "booted"
    if where.rstrip("/").endswith(".app"):
        with open(os.path.join(where, "Info.plist"), "rb") as f:
            name = plistlib.load(f)["CFBundleIdentifier"]
        run("xcrun", "simctl", "install", device, where, timeout=600)
    else:
        name = where
    run("xcrun", "simctl", "launch", "--terminate-running-process", device, name, *args, env=dict(os.environ, SIMCTL_CHILD_GMAUTOMATION=given))
    return Process(stop=lambda: run("xcrun", "simctl", "terminate", device, name, check=False), alive=lambda: True)


# ---- what everybody calls

def launch(where, args=(), timeout=START_SECONDS, size=(1280, 720), headed=False, device=None, note=None, platform=None):
    """Starts a game with a new code, waits until it is there. -> Game. See the top of this file for where.
    size: of the browser; headed: show the browser; device: of adb or simctl"""
    code = new_code()
    hub = Hub(port=0, code=code, note=note)
    given = "%s@%d" % (code, hub.port)
    args = list(args)
    process = None
    try:
        kind, _, rest = where.partition(":")
        if platform:
            kind, rest = platform, where
        if kind == "android" or where.lower().endswith(".apk"):
            process = start_android(rest if kind == "android" else where, hub, args, device)
        elif kind == "ios":
            process = start_ios(rest, given, args, device)
        elif re.match("https?://", where):
            if not is_local_origin("/".join(where.split("/")[:3])):
                raise AutomationError("only a page that this computer serves can be tested (http://localhost...)")
            process = start_web(where, given, args, size, headed)
        elif not os.path.exists(where):
            raise AutomationError("there is no " + where)
        elif where.lower().endswith((".html", ".zip")) or os.path.isfile(os.path.join(where, "index.html")):
            process = start_web(where, given, args, size, headed)
        elif where.rstrip("/").endswith(".app"):
            process = start_mac(where.rstrip("/"), given, args)
        else:
            if os.path.isdir(where):
                found = glob.glob(os.path.join(glob.escape(where), "*.exe")) or glob.glob(os.path.join(glob.escape(where), "*.AppImage"))
                if len(found) != 1:
                    raise AutomationError("%s has %d programs: say which one" % (where, len(found)))
                where = found[0]
            process = start_program(where, given, args)
        link = hub.wait(timeout, process.alive)
        if link is None:
            why = "the game ended" if not process.alive() else "no game connected in %g s" % timeout
            if hub.refused:
                why += " (" + hub.refused[-1] + ")"
            raise AutomationError(why + ". Was it built with the configuration Automation, and does it call automation_start()?")
        RUNNING.add(process)
        return Game(link, hub, process)
    except BaseException:
        if process:
            process.stop(0)
        hub.close()
        raise


def run_files():
    """The files that games on this computer write while they wait for a tool"""
    if os.name == "nt":
        places = [os.path.expandvars(r"%LocalAppData%\*\gmautomation_run.json")]
    elif sys.platform == "darwin":
        places = [os.path.expanduser("~/Library/Application Support/*/gmautomation_run.json"), os.path.expanduser("~/Library/Containers/*/Data/Library/Application Support/*/gmautomation_run.json"),
                  os.path.expanduser("~/Library/Developer/CoreSimulator/Devices/*/data/Containers/Data/Application/*/*/gmautomation_run.json"),
                  os.path.expanduser("~/Library/Developer/CoreSimulator/Devices/*/data/Containers/Data/Application/*/*/*/gmautomation_run.json")]
    else:
        places = [os.path.expanduser("~/.config/*/gmautomation_run.json")]
    out = []
    for p in places:
        for f in glob.glob(p):
            try:
                with open(f, encoding="utf-8") as h:
                    out.append(json.load(h))
            except (OSError, ValueError):
                pass
    return out


def find_code(run_name):
    for r in run_files():
        if run_name and r.get("run") == run_name:
            return clean_code(str(r.get("code", "")))
    try:
        adb = [find_adb()]
    except AutomationError:
        return None
    return android_code(adb, run_name)


def attach(code=None, port=PORT, timeout=15, lan=False, origins=(), keep=False, note=None):
    """Connects to a game that is already running. Its code is found by itself for a game on this computer and for a
    device on adb; otherwise give it. lan: also let a phone of the same network connect (then the code is needed).
    keep: leave the game as it is when this tool goes away (paused, keys down...)"""
    if lan and not code:
        raise AutomationError("a phone without a cable needs its code: it stands in the game's output, and automation_code() gives it")
    hub = Hub(port=port, code=code, host="0.0.0.0" if lan else "127.0.0.1", origins=origins, keep=keep, find_code=find_code, note=note)
    link = hub.wait(timeout)
    if link is None:
        hub.close()
        raise AutomationError("no game connected in %g s. Is it running, with the configuration Automation and a call of automation_start()?" % timeout)
    return Game(link, hub)
