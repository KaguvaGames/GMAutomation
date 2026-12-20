"""Writes the .yy files and the .yyp of the demo project from what is on disk: objects (from their event .gml files),
rooms (project.json), scripts, fonts are taken as they are, included files.

    python tools/gen_project.py [project folder]
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(ROOT, "source", "GMAutomation_gml")
P = json.load(open(os.path.join(G, "project.json"), encoding="utf-8"))
NAME = P["name"]
KIT = P.get("kit", "")            # resources whose name starts so go in the folder of the kit, the others in Demo
TYPES = {"Create": 0, "Destroy": 1, "Alarm": 2, "Step": 3, "Collision": 4, "Keyboard": 5, "Mouse": 6, "Other": 7, "Draw": 8,
         "KeyPress": 9, "KeyRelease": 10, "Trigger": 11, "CleanUp": 12, "Gesture": 13}


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n", encoding="utf-8") as f:
        f.write(text)


def folder(name):
    if P.get("objects", {}).get(name, {}).get("folder"):
        return P["objects"][name]["folder"], "folders/%s.yy" % P["objects"][name]["folder"]
    return (KIT, "folders/%s.yy" % KIT) if KIT and name.lower().replace("obj_", "").replace("__", "").startswith(KIT.lower()) else ("Demo", "folders/Demo.yy")


def listed(kind, ext):
    d = os.path.join(G, kind)
    return [n for n in sorted(os.listdir(d)) if os.path.exists(os.path.join(d, n, n + ext)) or (ext == "" and os.path.isdir(os.path.join(d, n)))] if os.path.isdir(d) else []


def gen_objects():
    for o in P.get("objects", {}):      # an object without events has no files yet
        os.makedirs(os.path.join(G, "objects", o), exist_ok=True)
    names = listed("objects", "")
    for o in names:
        info = P.get("objects", {}).get(o, {})
        evs = []
        for f in sorted(os.listdir(os.path.join(G, "objects", o))):
            if f.endswith(".gml"):
                t, n = f[:-4].split("_", 1)
                evs.append('    {"$GMEvent":"v1","%%Name":"","collisionObjectId":null,"eventNum":%s,"eventType":%d,"isDnD":false,"name":"","resourceType":"GMEvent","resourceVersion":"2.0",},' % (n, TYPES[t]))
        ref = lambda kind, n: 'null' if not n else '{"name":"%s","path":"%s/%s/%s.yy",}' % (n, kind, n, n)
        write(os.path.join(G, "objects", o, o + ".yy"), '''{
  "$GMObject":"",
  "%%Name":"%s",
  "eventList":[
%s
  ],
  "managed":true,
  "name":"%s",
  "overriddenProperties":[],
  "parent":{
    "name":"%s",
    "path":"%s",
  },
  "parentObjectId":%s,
  "persistent":%s,
  "physicsAngularDamping":0.1,
  "physicsDensity":0.5,
  "physicsFriction":0.2,
  "physicsGroup":1,
  "physicsKinematic":false,
  "physicsLinearDamping":0.1,
  "physicsObject":false,
  "physicsRestitution":0.1,
  "physicsSensor":false,
  "physicsShape":1,
  "physicsShapePoints":[],
  "physicsStartAwake":true,
  "properties":[],
  "resourceType":"GMObject",
  "resourceVersion":"2.0",
  "solid":false,
  "spriteId":%s,
  "spriteMaskId":null,
  "visible":true,
}''' % (o, "\n".join(evs), o, *folder(o), ref("objects", info.get("parent")), "true" if info.get("persistent") else "false", ref("sprites", info.get("sprite"))))
    return names


def gen_rooms():
    for r, room in P["rooms"].items():
        w, h = room.get("size", [1280, 720])
        views = room.get("view")
        vw, vh = views or (w, h)
        view = lambda i: '    {"hborder":32,"hport":720,"hspeed":-1,"hview":%d,"inherit":false,"objectId":null,"vborder":32,"visible":%s,"vspeed":-1,"wport":1280,"wview":%d,"xport":0,"xview":0,"yport":0,"yview":0,},' % (vh, "true" if views and i == 0 else "false", vw)
        insts = [i if isinstance(i, list) else [i, 0, 0] for i in room["instances"]]
        names = ["inst_%s_%d" % (r.upper(), i) for i in range(len(insts))]
        order = "\n".join('    {"name":"%s","path":"rooms/%s/%s.yy",},' % (n, r, r) for n in names)
        il = "\n".join('        {"$GMRInstance":"v4","%%Name":"%s","colour":4294967295,"frozen":false,"hasCreationCode":false,"ignore":false,"imageIndex":0,"imageSpeed":1.0,"inheritCode":false,"inheritedItemId":null,"inheritItemSettings":false,"isDnd":false,"name":"%s","objectId":{"name":"%s","path":"objects/%s/%s.yy",},"properties":[],"resourceType":"GMRInstance","resourceVersion":"2.0","rotation":0.0,"scaleX":1.0,"scaleY":1.0,"x":%.1f,"y":%.1f,},' % (n, n, o[0], o[0], o[0], o[1], o[2]) for n, o in zip(names, insts))
        write(os.path.join(G, "rooms", r, r + ".yy"), '''{
  "$GMRoom":"v1",
  "%%Name":"%s",
  "creationCodeFile":"",
  "inheritCode":false,
  "inheritCreationOrder":false,
  "inheritLayers":false,
  "instanceCreationOrder":[
%s
  ],
  "isDnd":false,
  "layers":[
    {"$GMRInstanceLayer":"","%%Name":"Instances","depth":0,"effectEnabled":true,"effectType":null,"gridX":32,"gridY":32,"hierarchyFrozen":false,"inheritLayerDepth":false,"inheritLayerSettings":false,"inheritSubLayers":true,"inheritVisibility":true,"instances":[
%s
      ],"layers":[],"name":"Instances","properties":[],"resourceType":"GMRInstanceLayer","resourceVersion":"2.0","userdefinedDepth":false,"visible":true,},
    {"$GMRBackgroundLayer":"","%%Name":"Background","animationFPS":30.0,"animationSpeedType":0,"colour":%d,"depth":100,"effectEnabled":true,"effectType":null,"gridX":32,"gridY":32,"hierarchyFrozen":false,"hspeed":0.0,"htiled":false,"inheritLayerDepth":false,"inheritLayerSettings":false,"inheritSubLayers":true,"inheritVisibility":true,"layers":[],"name":"Background","properties":[],"resourceType":"GMRBackgroundLayer","resourceVersion":"2.0","spriteId":null,"stretch":false,"userdefinedAnimFPS":false,"userdefinedDepth":false,"visible":true,"vspeed":0.0,"vtiled":false,"x":0,"y":0,},
  ],
  "name":"%s",
  "parent":{
    "name":"Demo",
    "path":"folders/Demo.yy",
  },
  "parentRoom":null,
  "physicsSettings":{
    "inheritPhysicsSettings":false,
    "PhysicsWorld":false,
    "PhysicsWorldGravityX":0.0,
    "PhysicsWorldGravityY":10.0,
    "PhysicsWorldPixToMetres":0.1,
  },
  "resourceType":"GMRoom",
  "resourceVersion":"2.0",
  "roomSettings":{
    "Height":%d,
    "inheritRoomSettings":false,
    "persistent":false,
    "Width":%d,
  },
  "sequenceId":null,
  "views":[
%s
  ],
  "viewSettings":{
    "clearDisplayBuffer":true,
    "clearViewBackground":false,
    "enableViews":%s,
    "inheritViewSettings":false,
  },
  "volume":1.0,
}''' % (r, order, il, room.get("colour", 4280295456), r, h, w, "\n".join(view(i) for i in range(8)), "true" if views else "false"))
    return list(P["rooms"])


def gen_scripts():
    names = listed("scripts", ".gml")
    for s in names:
        write(os.path.join(G, "scripts", s, s + ".yy"), '''{
  "$GMScript":"v1",
  "%%Name":"%s",
  "isCompatibility":false,
  "isDnD":false,
  "name":"%s",
  "parent":{"name":"%s","path":"%s",},
  "resourceType":"GMScript",
  "resourceVersion":"2.0",
}''' % (s, s, *folder(s)))
    return names


def main():
    res = [(e, "extensions") for e in listed("extensions", ".yy")] + [(s, "scripts") for s in gen_scripts()] + [(o, "objects") for o in gen_objects()]
    res += [(s, "sprites") for s in listed("sprites", ".yy")] + [(f, "fonts") for f in listed("fonts", ".yy")] + [(s, "sounds") for s in listed("sounds", ".yy")]
    rooms = gen_rooms()
    res += [(r, "rooms") for r in rooms]
    inc = []
    for base, _dirs, files in os.walk(os.path.join(G, "datafiles")):
        inc += [(f, os.path.relpath(base, G).replace("\\", "/")) for f in sorted(files)]
    folders = ([KIT] if KIT else []) + ["Demo"]
    configs = "".join('{"children":[],"name":"%s",},' % c for c in P.get("configs", []))
    write(os.path.join(G, NAME + ".yyp"), '''{
  "$GMProject":"v1",
  "%%Name":"%s",
  "AudioGroups":[
    {"$GMAudioGroup":"v1","%%Name":"audiogroup_default","exportDir":"","name":"audiogroup_default","resourceType":"GMAudioGroup","resourceVersion":"2.0","targets":-1,},
  ],
  "configs":{"children":[%s],"name":"Default",},
  "defaultScriptType":0,
  "Folders":[
%s
  ],
  "ForcedPrefabProjectReferences":[],
  "IncludedFiles":[
%s
  ],
  "isEcma":false,
  "LibraryEmitters":[],
  "MetaData":{
    "IDEVersion":"2024.14.4.222",
  },
  "name":"%s",
  "resources":[
%s
  ],
  "resourceType":"GMProject",
  "resourceVersion":"2.0",
  "RoomOrderNodes":[
%s
  ],
  "templateType":"game",
  "TextureGroups":[
    {"$GMTextureGroup":"","%%Name":"Default","autocrop":true,"border":2,"compressFormat":"bz2","customOptions":"","directory":"","groupParent":null,"isScaled":true,"loadType":"default","mipsToGenerate":0,"name":"Default","resourceType":"GMTextureGroup","resourceVersion":"2.0","targets":-1,},
  ],
}''' % (NAME, configs, "\n".join('    {"$GMFolder":"","%%Name":"%s","folderPath":"folders/%s.yy","name":"%s","resourceType":"GMFolder","resourceVersion":"2.0",},' % (f, f, f) for f in folders),
        "\n".join('    {"$GMIncludedFile":"","%%Name":"%s","CopyToMask":-1,"filePath":"%s","name":"%s","resourceType":"GMIncludedFile","resourceVersion":"2.0",},' % (f, p, f) for f, p in sorted(inc, key=lambda x: (x[1], x[0]))),
        NAME, "\n".join('    {"id":{"name":"%s","path":"%s/%s/%s.yy",},},' % (n, k, n, n) for n, k in res),
        "\n".join('    {"roomId":{"name":"%s","path":"rooms/%s/%s.yy",},},' % (r, r, r) for r in rooms)))
    print("ok: %d resources, %d included files" % (len(res), len(inc)))


main()
