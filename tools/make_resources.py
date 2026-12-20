"""Makes the demo's sprites (drawn here, with Pillow) and the extension's .yy file.

    python tools/make_resources.py
"""
import json
import os
import sys
import uuid

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = os.path.join(ROOT, "source", "GMAutomation_gml")
BIG = 4


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n", encoding="utf-8") as f:
        f.write(text)


def canvas(size):
    im = Image.new("RGBA", (size * BIG, size * BIG), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = size * BIG / 64.0
    box = lambda *b: [v * s for v in b]
    return im, d, box


def hero():
    im, d, b = canvas(96)
    d.rounded_rectangle(b(12, 26, 52, 58), 8 * BIG, fill="#2f6fde", outline="#12305f", width=10)
    d.ellipse(b(14, 4, 50, 40), fill="#ffd9a8", outline="#12305f", width=10)
    d.pieslice(b(12, 2, 52, 36), 180, 360, fill="#e24b4b", outline="#12305f", width=10)
    for x in (25, 39):
        d.ellipse(b(x - 3, 22, x + 3, 30), fill="#12305f")
    return im


def coin():
    im, d, b = canvas(56)
    d.ellipse(b(3, 3, 61, 61), fill="#f7b731", outline="#8a5a00", width=10)
    d.ellipse(b(13, 13, 51, 51), outline="#fde6a4", width=10)
    d.rounded_rectangle(b(28, 20, 36, 44), 6, fill="#8a5a00")
    return im


def bat():
    im, d, b = canvas(88)
    wing = [(2, 18), (20, 24), (32, 20), (44, 24), (62, 18), (56, 42), (46, 36), (38, 46), (32, 38), (26, 46), (18, 36), (8, 42)]
    d.polygon([(x * 88 * BIG / 64, y * 88 * BIG / 64) for x, y in wing], fill="#6b3fa0", outline="#2b1547", width=8)
    d.ellipse(b(22, 16, 42, 42), fill="#8a5cc4", outline="#2b1547", width=8)
    for x in (28, 36):
        d.ellipse(b(x - 2.5, 24, x + 2.5, 30), fill="white")
    return im


def sprite(name, im):
    size = im.width // BIG
    im = im.resize((size, size), Image.LANCZOS)
    ids = [str(uuid.uuid5(uuid.NAMESPACE_URL, "gmautomation/" + name + k)) for k in "abc"]
    d = os.path.join(G, "sprites", name)
    os.makedirs(os.path.join(d, "layers", ids[0]), exist_ok=True)
    im.save(os.path.join(d, ids[0] + ".png"))
    im.save(os.path.join(d, "layers", ids[0], ids[1] + ".png"))
    l, t, r, b = im.getbbox()
    write(os.path.join(d, name + ".yy"), '''{
  "$GMSprite":"v2",
  "%%Name":"%(n)s",
  "bboxMode":0,
  "bbox_bottom":%(b)d,
  "bbox_left":%(l)d,
  "bbox_right":%(r)d,
  "bbox_top":%(t)d,
  "collisionKind":1,
  "collisionTolerance":0,
  "DynamicTexturePage":false,
  "edgeFiltering":false,
  "For3D":false,
  "frames":[
    {"$GMSpriteFrame":"v1","%%Name":"%(f)s","name":"%(f)s","resourceType":"GMSpriteFrame","resourceVersion":"2.0",},
  ],
  "gridX":0,
  "gridY":0,
  "height":%(s)d,
  "HTile":false,
  "layers":[
    {"$GMImageLayer":"","%%Name":"%(y)s","blendMode":0,"displayName":"default","isLocked":false,"name":"%(y)s","opacity":100.0,"resourceType":"GMImageLayer","resourceVersion":"2.0","visible":true,},
  ],
  "name":"%(n)s",
  "nineSlice":null,
  "origin":4,
  "parent":{
    "name":"Demo",
    "path":"folders/Demo.yy",
  },
  "preMultiplyAlpha":false,
  "resourceType":"GMSprite",
  "resourceVersion":"2.0",
  "sequence":{
    "$GMSequence":"v1",
    "%%Name":"%(n)s",
    "autoRecord":true,
    "backdropHeight":768,
    "backdropImageOpacity":0.5,
    "backdropImagePath":"",
    "backdropWidth":1366,
    "backdropXOffset":0.0,
    "backdropYOffset":0.0,
    "events":{"$KeyframeStore<MessageEventKeyframe>":"","Keyframes":[],"resourceType":"KeyframeStore<MessageEventKeyframe>","resourceVersion":"2.0",},
    "eventStubScript":null,
    "eventToFunction":{},
    "length":1.0,
    "lockOrigin":false,
    "moments":{"$KeyframeStore<MomentsEventKeyframe>":"","Keyframes":[],"resourceType":"KeyframeStore<MomentsEventKeyframe>","resourceVersion":"2.0",},
    "name":"%(n)s",
    "playback":1,
    "playbackSpeed":30.0,
    "playbackSpeedType":0,
    "resourceType":"GMSequence",
    "resourceVersion":"2.0",
    "showBackdrop":true,
    "showBackdropImage":false,
    "timeUnits":1,
    "tracks":[
      {"$GMSpriteFramesTrack":"","builtinName":0,"events":[],"inheritsTrackColour":true,"interpolation":1,"isCreationTrack":false,"keyframes":{"$KeyframeStore<SpriteFrameKeyframe>":"","Keyframes":[
            {"$Keyframe<SpriteFrameKeyframe>":"","Channels":{
                "0":{"$SpriteFrameKeyframe":"","Id":{"name":"%(f)s","path":"sprites/%(n)s/%(n)s.yy",},"resourceType":"SpriteFrameKeyframe","resourceVersion":"2.0",},
              },"Disabled":false,"id":"%(k)s","IsCreationKey":false,"Key":0.0,"Length":1.0,"resourceType":"Keyframe<SpriteFrameKeyframe>","resourceVersion":"2.0","Stretch":false,},
          ],"resourceType":"KeyframeStore<SpriteFrameKeyframe>","resourceVersion":"2.0",},"modifiers":[],"name":"frames","resourceType":"GMSpriteFramesTrack","resourceVersion":"2.0","spriteId":null,"trackColour":0,"tracks":[],"traits":0,},
    ],
    "visibleRange":null,
    "volume":1.0,
    "xorigin":%(o)d,
    "yorigin":%(o)d,
  },
  "swatchColours":null,
  "swfPrecision":0.5,
  "textureGroupId":{
    "name":"Default",
    "path":"texturegroups/Default",
  },
  "type":0,
  "VTile":false,
  "width":%(s)d,
}''' % dict(n=name, l=l, t=t, r=r - 1, b=b - 1, s=size, f=ids[0], y=ids[1], k=ids[2], o=size // 2))

def font(path, size=40):
    """fonts/fnt_demo from an .otf or .ttf file: ASCII and the letters of western Europe"""
    f = ImageFont.truetype(path, size)
    up, down = f.getmetrics()
    chars = [c for c in list(range(32, 127)) + list(range(161, 256)) if c != 173]
    sheet, x, y, h, glyphs = Image.new("RGBA", (1024, 512), (255, 255, 255, 0)), 2, 2, up + down, []
    for c in chars:
        left, _, right, _ = f.getbbox(chr(c))
        shift, w = int(round(f.getlength(chr(c)))), max(1, right - left)
        if x + w + 2 > 1024:
            x, y = 2, y + h + 2
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).text((-left, 0), chr(c), font=f, fill=255)
        sheet.paste(Image.merge("RGBA", [Image.new("L", (w, h), 255)] * 3 + [mask]), (x, y))
        glyphs.append('    "%d":{"character":%d,"h":%d,"offset":%d,"shift":%d,"w":%d,"x":%d,"y":%d,},' % (c, c, h, left, shift, w, x, y))
        x += w + 2
    sheet = sheet.crop((0, 0, 1024, 256 if y + h <= 256 else 512))
    d = os.path.join(G, "fonts", "fnt_demo")
    os.makedirs(d, exist_ok=True)
    sheet.save(os.path.join(d, "fnt_demo.png"), optimize=True)
    with open(os.path.join(d, "fnt_demo.yy"), "w", encoding="utf-8", newline="\n") as o:
        o.write('''{
  "$GMFont":"",
  "%%Name":"fnt_demo",
  "AntiAlias":1,
  "applyKerning":0,
  "ascender":%d,
  "ascenderOffset":0,
  "bold":false,
  "canGenerateBitmap":false,
  "charset":0,
  "first":0,
  "fontName":"Aileron SemiBold",
  "glyphOperations":0,
  "glyphs":{
%s
  },
  "hinting":0,
  "includeTTF":false,
  "interpreter":0,
  "italic":false,
  "kerningPairs":[],
  "last":0,
  "lineHeight":%d,
  "maintainGms1Font":false,
  "name":"fnt_demo",
  "parent":{"name":"Demo","path":"folders/Demo.yy",},
  "pointRounding":0,
  "ranges":[
    {"lower":32,"upper":255,},
  ],
  "regenerateBitmap":false,
  "resourceType":"GMFont",
  "resourceVersion":"2.0",
  "sampleText":"Coin Catcher",
  "sdfSpread":8,
  "size":%.1f,
  "styleName":"Regular",
  "textureGroupId":{"name":"Default","path":"texturegroups/Default",},
  "TTFName":"",
  "usesSDF":false,
}''' % (up, "\n".join(glyphs), h, size * 0.75))
    print("font: lines of %d pixels, sheet %dx%d" % ((h,) + sheet.size))


JS = {"frame": (0, 2), "pointer": (2, 2), "button": (3, 2), "key": (2, 2), "clear": (2, 2), "wheel": (0, 2), "pad": (3, 2), "focus": (0, 2), "clock": (0, 2), "random": (0, 1), "shot": (0, 1),
      "ascii": ("s", 1), "has": ("vs", 2), "get": ("vs", 2), "set": ("vsv", 2), "port": (1, 2), "error": ("vv", 1)}


def extension():
    fns = []
    for n, (args, returns) in JS.items():      # a number: so many numbers; s a text, v any value
        args = [2] * args if isinstance(args, int) else [1 if a == "s" else 2 for a in args]
        n = "gmautomation_js_" + n
        fns.append({"$GMExtensionFunction": "", "%Name": n, "argCount": len(args), "args": args, "documentation": "", "externalName": n, "help": "", "hidden": True, "kind": 5,
                    "name": n, "resourceType": "GMExtensionFunction", "resourceVersion": "2.0", "returnType": returns})
    option = lambda n, d, text, shown, t, guid: {"$GMExtensionOption": "", "%Name": n, "defaultValue": d, "description": text, "displayName": shown, "exportToINI": False, "extensionId": None,
                                                 "guid": guid, "hidden": False, "listItems": [], "name": n, "optType": t, "resourceType": "GMExtensionOption", "resourceVersion": "2.0"}
    e = {"$GMExtension": "", "%Name": "GMAutomation", "androidactivityinject": None, "androidclassname": "", "androidcodeinjection": "", "androidinject": None, "androidmanifestinject": None,
         "androidPermissions": [], "androidProps": False, "androidsourcedir": "", "author": "Kaguva Games", "classname": "", "copyToTargets": -1, "description": "", "exportToGame": True,
         "extensionVersion": "1.0.0",
         "files": [{"$GMExtensionFile": "", "%Name": "", "constants": [], "copyToTargets": 32, "filename": "GMAutomation.js", "final": "", "functions": fns, "init": "", "kind": 5, "name": "",
                    "origname": "", "ProxyFiles": [], "resourceType": "GMExtensionFile", "resourceVersion": "2.0", "uncompress": False, "usesRunnerInterface": False}],
         "gradleinject": None, "hasConvertedCodeInjection": True, "helpfile": "", "HTML5CodeInjection": "", "html5Props": True, "IncludedResources": [], "installdir": "",
         "iosCocoaPodDependencies": "", "iosCocoaPods": "",
         "ioscodeinjection": "\r\n<YYIosPlist>\r\n<toExpand condition='${YYEXTOPT_GMAutomation_ios_network}'>\r\n<key>NSLocalNetworkUsageDescription</key>\r\n<string>${YYEXTOPT_GMAutomation_ios_network_text}</string>\r\n</toExpand>\r\n</YYIosPlist>\r\n",
         "iosdelegatename": "", "iosplistinject": None, "iosProps": True, "iosSystemFrameworkEntries": [], "iosThirdPartyFrameworkEntries": [], "license": "", "maccompilerflags": "",
         "maclinkerflags": "", "macsourcedir": "", "name": "GMAutomation",
         "options": [option("ios_network", "False", "Adds NSLocalNetworkUsageDescription to Info.plist: the words iOS shows when the game first connects to your computer over Wi-Fi. Only needed for a real iPhone; leave it off in the game you publish.",
                            "iOS: add the local network text", 0, "c2f0a1d7-53b8-4f0e-9a4d-6e1b7c8d9023"),
                     option("ios_network_text", "The game connects to the test tool on your computer.", "Why the game connects to your computer", "iOS: local network text", 2, "e8a3b6c4-1f72-4d95-8c0e-2b5d7f9a6134")],
         "optionsFile": "options.json", "packageId": "", "parent": {"name": "GMAutomation", "path": "folders/GMAutomation.yy"}, "productId": "", "resourceType": "GMExtension", "resourceVersion": "2.0",
         "sourcedir": "", "supportedTargets": -1, "tvosclassname": None, "tvosCocoaPodDependencies": "", "tvosCocoaPods": "", "tvoscodeinjection": "", "tvosdelegatename": None, "tvosmaccompilerflags": "",
         "tvosmaclinkerflags": "", "tvosplistinject": None, "tvosProps": False, "tvosSystemFrameworkEntries": [], "tvosThirdPartyFrameworkEntries": []}
    write(os.path.join(G, "extensions", "GMAutomation", "GMAutomation.yy"), json.dumps(e, indent=2))


sprite("spr_hero", hero())
sprite("spr_coin", coin())
sprite("spr_bat", bat())
extension()
if len(sys.argv) > 1:          # python tools/make_resources.py aileron.otf
    font(sys.argv[1])
print("ok")
