# Wires the uploaded held-item PBR looks (a/pbr-held-wire): reads ids.json (upload ids) + heldpbr.json (box centres)
# from SunnyBayUploads/pbr-held/v1, writes src/shared/Looks/Held<Name>.model.json (SurfaceAppearance maps) and the
# Config.HELD_PBR block between its BEGIN/END marker lines. Run from the repo root: python tools/heldpbr-wire.py
import json, os, re, sys

SRC = sys.argv[1] if len(sys.argv) > 1 else r"C:/Users/glory/Documents/SunnyBayUploads/pbr-held/v1"
ids = json.load(open(os.path.join(SRC, "ids.json"), encoding="utf-8"))
meta = json.load(open(os.path.join(SRC, "heldpbr.json"), encoding="utf-8"))

lines = []
for name in sorted(ids):
    d = ids[name]
    if not d.get("Model") or not d.get("Color"):
        print("skip (no model/colour id):", name)
        continue
    props = {"ColorMap": f"rbxassetid://{d['Color']}"}
    for key, prop in (("Normal", "NormalMap"), ("Rough", "RoughnessMap"), ("Metal", "MetalnessMap")):
        if d.get(key):
            props[prop] = f"rbxassetid://{d[key]}"
    with open(f"src/shared/Looks/Held{name}.model.json", "w", encoding="utf-8") as f:
        json.dump({"className": "SurfaceAppearance", "properties": props}, f, indent=2)
        f.write("\n")
    c = meta[name]["centre_roblox_xyz"]
    lines.append(f"\t\t{name} = {{ Model = {d['Model']}, Offset = Vector3.new({c[0]}, {c[1]}, {c[2]}) }},")

cfg = "src/shared/Config.luau"
s = open(cfg, encoding="utf-8").read()
block = "\t\t-- BEGIN heldpbr-wire (generated)\n" + "\n".join(lines) + "\n\t\t-- END heldpbr-wire\n"
s, n = re.subn(r"\t\t-- BEGIN heldpbr-wire \(generated\)\n.*?\t\t-- END heldpbr-wire\n", lambda m: block, s, flags=re.S)
assert n == 1, "HELD_PBR markers not found in Config.luau"
open(cfg, "w", encoding="utf-8", newline="").write(s)
print("wired", len(lines), "items")
