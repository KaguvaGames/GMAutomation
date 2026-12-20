"""Runs tests: functions called test_...(game) in files called test_*.py, and recordings (*.recording.json).

Every test begins with the game started again. When one fails, its folder in the results has a picture of the game, what
was on the screen, all instances, the log and the last things that were done. Results can be written as JUnit XML."""
import importlib.util
import inspect
import json
import os
import re
import sys
import time
import traceback
import unittest
import xml.etree.ElementTree as xml

from .game import Failed
from .wire import AutomationError


class Test:
    def __init__(self, file, name, run, line=0):
        self.file, self.name, self.run, self.line = file, name, run, line
        self.result, self.message, self.details, self.seconds, self.log = None, "", "", 0.0, ""

    @property
    def full_name(self):
        return os.path.splitext(os.path.basename(self.file))[0].replace(".recording", "") + "." + self.name


def collect(paths):
    files = []
    for p in paths:
        if os.path.isdir(p):
            for folder, dirs, names in os.walk(p):
                dirs[:] = sorted(d for d in dirs if not d.startswith((".", "_")) and d != "results")
                files += [os.path.join(folder, n) for n in sorted(names) if re.fullmatch(r"test_.*\.py|.*\.recording\.json", n)]
        elif os.path.isfile(p):
            files.append(p)
        else:
            raise AutomationError("there are no tests at " + p)
    tests = []
    for i, f in enumerate(files):
        f = os.path.abspath(f)
        if f.endswith(".json"):
            tests.append(Test(f, "replay", lambda game, f=f: game.replay(f)))
            continue
        folder = os.path.dirname(f)
        if folder not in sys.path:
            sys.path.insert(0, folder)
        spec = importlib.util.spec_from_file_location("gmautomation_tests_%d_%s" % (i, os.path.splitext(os.path.basename(f))[0]), f)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        found = [(n, v) for n, v in vars(module).items() if n.startswith("test") and inspect.isfunction(v)]
        tests += [Test(f, n, v, v.__code__.co_firstlineno) for n, v in sorted(found, key=lambda e: e[1].__code__.co_firstlineno)]
    return tests


def keep_evidence(game, folder):
    """What the game looked like when a test failed. Takes what it can get"""
    os.makedirs(folder, exist_ok=True)

    def put(name, get):
        try:
            value = get()
        except Exception as e:
            value = "not available: %s" % e
        with open(os.path.join(folder, name), "w", encoding="utf-8") as f:
            json.dump(value, f, indent=1, ensure_ascii=False, default=str)
    done = list(game.actions)
    put("done.json", lambda: done)
    if game.running():
        put("state.json", lambda: {"status": game.status(), "screen": game.screen(), "globals": game.globals(), "instances": game.instances(max=500)})
        put("log.json", lambda: game.log(max=500))
        try:
            game.screenshot(os.path.join(folder, "screen.png"))
        except Exception as e:
            put("screen.txt", lambda: "no picture: %s" % e)
    elif game.error:
        with open(os.path.join(folder, "error.txt"), "w", encoding="utf-8") as f:
            f.write(game.error)


def run_tests(paths, start, results="results", junit=None, only=None, fresh=False, update_pictures=False, speed=1.0, stop_at_first=False, out=print):
    """start: a function that starts the game, -> Game. -> the tests, with their results"""
    tests = [t for t in collect(paths) if not only or re.search(only, t.full_name)]
    if not tests:
        raise AutomationError("no test was found" + (" that fits %r" % only if only else ""))
    game, began, info = None, time.time(), {}
    try:
        for t in tests:
            from_time = time.monotonic()
            folder = os.path.join(results, re.sub(r"[^\w.-]", "_", t.full_name))
            try:
                if game and (fresh or not game.running()):
                    game.close()
                    game = None
                if not game:
                    game = start()
                    info = game.info
                else:
                    game.release()
                    game.resume()
                    game.seed(None)
                    if info.get("hooks"):
                        game.clock(0)
                    game.restart()
                game.speed(speed)
                game.folder, game.results, game.update_pictures = os.path.dirname(t.file), folder, update_pictures
                game.mark()
                del game.actions[:]
                t.run(game)
                if game.error:
                    raise game.link.gone()
                t.result = "passed"
            except unittest.SkipTest as e:
                t.result, t.message = "skipped", str(e)
            except KeyboardInterrupt:
                raise
            except Exception as e:
                t.result = "failed" if isinstance(e, AssertionError) else "error"
                t.message = str(e) or type(e).__name__
                lines = [f for f in traceback.extract_tb(e.__traceback__) if os.path.abspath(f.filename) == t.file]
                if lines:
                    t.line = lines[-1].lineno
                    t.details = "%s:%d: %s\n" % (os.path.basename(t.file), t.line, lines[-1].line)
                t.details += t.message if isinstance(e, (Failed, AutomationError)) else traceback.format_exc()
                if game:
                    keep_evidence(game, folder)
            if game and game.running():
                try:
                    t.log = "\n".join(str(l[2]) for l in game.log(max=100))
                except AutomationError:
                    pass
            t.seconds = time.monotonic() - from_time
            out("%-7s %s (%.1f s)" % (t.result, t.full_name, t.seconds) + ("" if t.result == "passed" else "\n        " + (t.details or t.message).strip().replace("\n", "\n        ")))
            if t.result in ("failed", "error"):
                if game:
                    out("        see " + folder)
                if game is None or stop_at_first:
                    break           # the game can't even be started
    finally:
        if game:
            game.close()
    for t in tests:
        if t.result is None:
            t.result, t.message = "skipped", "not reached"
    count = {r: sum(t.result == r for t in tests) for r in ("passed", "failed", "error", "skipped")}
    if junit:
        write_junit(junit, tests, count, began, info)
    out("%d passed, %d failed, %d skipped, %.1f s" % (count["passed"], count["failed"] + count["error"], count["skipped"], sum(t.seconds for t in tests)))
    return tests


def clean(text):
    """XML can't hold most control characters"""
    return re.sub("[^\t\n\r\x20-\ud7ff\ue000-\ufffd\U00010000-\U0010ffff]", "?", str(text))


def write_junit(path, tests, count, began, info):
    root = xml.Element("testsuites")
    suite = xml.SubElement(root, "testsuite", name=clean(info.get("game", "game")), tests=str(len(tests)), failures=str(count["failed"]), errors=str(count["error"]), skipped=str(count["skipped"]),
                           time="%.3f" % sum(t.seconds for t in tests), timestamp=time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(began)))
    props = xml.SubElement(suite, "properties")
    for k in ("platform", "config", "version", "runtime"):
        xml.SubElement(props, "property", name=k, value=clean(info.get(k, "")))
    for t in tests:
        e = xml.SubElement(suite, "testcase", classname=clean(os.path.splitext(os.path.basename(t.file))[0]), name=clean(t.name), file=os.path.basename(t.file), line=str(t.line), time="%.3f" % t.seconds)
        if t.result in ("failed", "error"):
            xml.SubElement(e, "failure" if t.result == "failed" else "error", message=clean(t.message[:500])).text = clean(t.details)
        elif t.result == "skipped":
            xml.SubElement(e, "skipped", message=clean(t.message))
        if t.log:
            xml.SubElement(e, "system-out").text = clean(t.log)
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    xml.ElementTree(root).write(path, encoding="utf-8", xml_declaration=True)
