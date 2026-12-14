"""Writes src/shared/Looks/GunTex<colourId>.model.json for every Config entry with Texture + NormalMap (guns2:
gun bodies, Blorp heads, eyeball). Runtime scripts cannot set SurfaceAppearance maps, so GunService clones these.
Run again after new guns2 uploads: python tools/gunlooks-wire.py"""
import json, os, re

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
cfg = open(os.path.join(root, "src", "shared", "Config.luau"), encoding="utf-8").read()
out = os.path.join(root, "src", "shared", "Looks")
pat = re.compile(r'Texture = "rbxassetid://(\d+)", NormalMap = "(rbxassetid://\d+)"(?:, RoughMap = "(rbxassetid://\d+)")?')
n = 0
for tex, normal, rough in pat.findall(cfg):
    props = {"ColorMap": "rbxassetid://" + tex, "NormalMap": normal, "Color": [1, 1, 1]}
    if rough:
        props["RoughnessMap"] = rough
    with open(os.path.join(out, "GunTex%s.model.json" % tex), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"className": "SurfaceAppearance", "properties": props}, f, indent=2)
        f.write("\n")
    n += 1
print("wrote", n, "looks")
