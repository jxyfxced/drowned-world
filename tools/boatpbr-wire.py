# Wires the uploaded PBR boats (a/pbr-boats): reads ids.json (upload ids) + boatpbr.json (box centres, seats) from
# SunnyBayUploads/pbr-boats/v1, writes src/shared/Looks/Boat<Kind>.model.json (SurfaceAppearance maps) and the
# Config.BOAT_PBR block between its BEGIN/END marker lines. Run from the repo root: python tools/boatpbr-wire.py
import json, os, re, sys

SRC = sys.argv[1] if len(sys.argv) > 1 else r"C:/Users/glory/Documents/SunnyBayUploads/pbr-boats/v1"
ids = json.load(open(os.path.join(SRC, "ids.json"), encoding="utf-8"))
meta = json.load(open(os.path.join(SRC, "boatpbr.json"), encoding="utf-8"))


def v3(c):
    return f"Vector3.new({c[0]}, {c[1]}, {c[2]})"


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
    with open(f"src/shared/Looks/Boat{name}.model.json", "w", encoding="utf-8") as f:
        json.dump({"className": "SurfaceAppearance", "properties": props}, f, indent=2)
        f.write("\n")
    m = meta[name]
    seats = m.get("seats") or {}
    st = ", ".join(f"{k} = {v3(v)}" for k, v in sorted(seats.items()))
    extra = f", Seats = {{ {st} }}" if st else ""
    lines.append(f"\t\t{name} = {{ Model = {d['Model']}, Offset = {v3(m['centre_roblox_xyz'])}{extra} }},")

cfg = "src/shared/Config.luau"
s = open(cfg, encoding="utf-8").read()
block = "\t\t-- BEGIN boatpbr-wire (generated)\n" + "\n".join(lines) + "\n\t\t-- END boatpbr-wire\n"
s, n = re.subn(r"\t\t-- BEGIN boatpbr-wire \(generated\)\n.*?\t\t-- END boatpbr-wire\n", lambda m: block, s, flags=re.S)
assert n == 1, "BOAT_PBR markers not found in Config.luau"
open(cfg, "w", encoding="utf-8", newline="").write(s)
print("wired", len(lines), "boats")
