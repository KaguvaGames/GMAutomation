#!/usr/bin/env python3
"""Puts GMAutomation into a GameMaker project, or renews the copy that is there.

    python tools/add_to_project.py C:/MyGame/MyGame.yyp

Close the project in GameMaker first. It copies the extension, the scripts and obj_automation, writes them into the .yyp and
adds the configuration Automation. The old .yyp is kept beside it as .yyp.before-gmautomation. Then call automation_start()
in the Create event of the object that runs first.
"""
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OURS = os.path.join(HERE, "..", "source", "GMAutomation_gml")
PARTS = [("extensions", "GMAutomation"), ("objects", "obj_automation")] + [
    ("scripts", "GMAutomation_" + n) for n in ("api", "commands", "hooks", "input", "inspect", "record")]


def insert(text, block, line):
    """Adds a line at the start of a list of the .yyp"""
    m = re.search(r'"%s"\s*:\s*\[' % block, text)
    if not m:
        raise SystemExit("no list \"%s\" in the .yyp: is this a project of GameMaker 2024 or newer?" % block)
    return text[:m.end()] + "\n    " + line + text[m.end():]


def add_config(text):
    m = re.search(r'"configs"\s*:\s*\{\s*"children"\s*:\s*\[', text)
    if not m:
        raise SystemExit("no configurations in the .yyp")
    depth, i = 1, m.end()
    while depth:                                   # the end of the list of children
        depth += {"[": 1, "]": -1}.get(text[i], 0)
        i += 1
    if re.search(r'"name"\s*:\s*"Automation"', text[m.end():i]):
        return text
    return text[:m.end()] + '{"children":[],"name":"Automation",},' + text[m.end():]


def add(yyp):
    if not yyp.lower().endswith(".yyp") or not os.path.isfile(yyp):
        raise SystemExit("%s isn't a .yyp file" % yyp)
    root = os.path.dirname(os.path.abspath(yyp))
    if os.path.abspath(root) == os.path.abspath(OURS):
        raise SystemExit("this is GMAutomation itself")
    with open(yyp, encoding="utf-8", newline="") as f:
        old = f.read()
    text = add_config(old)
    if '"folders/GMAutomation.yy"' not in text:
        text = insert(text, "Folders", '{"$GMFolder":"","%Name":"GMAutomation","folderPath":"folders/GMAutomation.yy","name":"GMAutomation","resourceType":"GMFolder","resourceVersion":"2.0",},')
    for kind, name in PARTS:
        path = "%s/%s/%s.yy" % (kind, name, name)
        if '"%s"' % path not in text:
            if re.search(r'"id"\s*:\s*\{\s*"name"\s*:\s*"%s"' % name, text):
                raise SystemExit("the project has another resource called %s" % name)
            text = insert(text, "resources", '{"id":{"name":"%s","path":"%s",},},' % (name, path))
    for kind, name in PARTS:
        there = os.path.join(root, kind, name)
        shutil.rmtree(there, ignore_errors=True)
        shutil.copytree(os.path.join(OURS, kind, name), there)
    if text != old:
        shutil.copyfile(yyp, yyp + ".before-gmautomation")
        with open(yyp, "w", encoding="utf-8", newline="") as f:
            f.write(text)
    print("GMAutomation is in %s" % os.path.basename(yyp))
    used = any("automation_start(" in open(os.path.join(d, n), encoding="utf-8", errors="replace").read()
               for d, _, names in os.walk(root) for n in names if n.endswith(".gml") and "GMAutomation" not in d)
    if not used:
        print("Now write automation_start(); in the Create event of the object that runs first")


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1].startswith("-"):
        raise SystemExit(__doc__)
    add(sys.argv[1])
