# modular_stations_batch.py: Build & bake 3D PBR assets for all 13 modular raft stations
# Modeled directly from Nano Banana 3 turnaround sheets in art/blender/refs/.
import sys, os, math, shutil
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import raft_stations_batch as base_mod
from raft_stations_batch import add_box, add_cyl, add_cone, prep_and_bake, EXPORTS
import rlib
from rlib import reset

CONSOL = os.path.join(EXPORTS, "consolidated_fbx")
os.makedirs(CONSOL, exist_ok=True)


def export_station(name, parts, tris=6500, cam_dist=10.5):
    prep_and_bake(name, parts, target_tris=tris, cam_dist=cam_dist)
    src_dir = os.path.join(EXPORTS, name)
    for fn in os.listdir(src_dir):
        shutil.copy2(os.path.join(src_dir, fn), os.path.join(CONSOL, fn))


def build_marina_helm():
    reset()
    parts = [
        ("Hazard", add_box((3.2, 3.0, 0.32), (0, 0, 0.16), bevel_w=0.03)),
        ("OakWood", add_box((2.1, 1.4, 3.2), (0, 0.2, 1.75), bevel_w=0.05)),
        ("Brass", add_cyl(0.58, 0.9, (0, 0.2, 3.7), verts=16)),
        ("Brass", add_cyl(0.14, 0.7, (0, -0.55, 2.8), rot=(math.radians(90), 0, 0), verts=12)),
        ("Brass", add_cyl(1.15, 0.16, (0, -0.82, 2.8), rot=(math.radians(90), 0, 0), verts=24)),
        ("Gunmetal", add_box((0.28, 0.35, 0.9), (0.85, -0.1, 3.65), rot=(math.radians(-22), 0, 0), bevel_w=0.02)),
    ]
    for i in range(8):
        ang = i * (2 * math.pi / 8)
        parts.append(("OakWood", add_cyl(0.07, 1.35, (math.cos(ang) * 0.65, -0.82, 2.8 + math.sin(ang) * 0.65),
                                         rot=(0, math.radians(90), ang), verts=8)))
    export_station("MarinaHelm", parts, tris=5500, cam_dist=9.5)


def build_scrap_compactor():
    reset()
    parts = [
        ("Hazard", add_box((4.4, 3.8, 0.36), (0, 0, 0.18), bevel_w=0.03)),
        ("YellowSteel", add_box((3.6, 3.0, 1.5), (0, 0, 1.1), bevel_w=0.06)),
        ("Gunmetal", add_box((3.2, 2.6, 2.8), (0, 0, 3.2), bevel_w=0.04)),
        ("YellowSteel", add_box((3.4, 2.8, 0.75), (0, 0, 4.95), bevel_w=0.05)),
        ("Gunmetal", add_cyl(0.32, 2.2, (-1.1, 0, 4.2), verts=14)),
        ("Gunmetal", add_cyl(0.32, 2.2, (1.1, 0, 4.2), verts=14)),
        ("Brass", add_box((0.7, 0.3, 0.9), (1.85, -0.8, 2.4), bevel_w=0.02)),
    ]
    export_station("ScrapCompactor", parts, tris=5500, cam_dist=11.0)


def build_blueprint_board():
    reset()
    parts = [
        ("OakWood", add_box((4.8, 0.4, 0.28), (0, 0, 0.14), bevel_w=0.02)),
        ("OakWood", add_box((0.32, 0.32, 5.2), (-2.1, 0, 2.6), bevel_w=0.03)),
        ("OakWood", add_box((0.32, 0.32, 5.2), (2.1, 0, 2.6), bevel_w=0.03)),
        ("OakWood", add_box((4.4, 0.24, 3.0), (0, 0, 3.6), bevel_w=0.03)),
        ("Canvas", add_box((3.7, 0.08, 2.3), (0, -0.14, 3.6), bevel_w=0.01)),
        ("Brass", add_box((0.25, 0.18, 0.25), (-1.6, -0.18, 4.5), bevel_w=0.01)),
        ("Brass", add_box((0.25, 0.18, 0.25), (1.6, -0.18, 4.5), bevel_w=0.01)),
    ]
    export_station("BlueprintBoard", parts, tris=4200, cam_dist=10.5)


def build_galley_tripod():
    reset()
    parts = [
        ("Gunmetal", add_box((3.6, 3.0, 0.32), (0, 0, 0.16), bevel_w=0.03)),
        ("Gunmetal", add_box((2.8, 2.2, 2.3), (0, 0, 1.45), bevel_w=0.05)),
        ("Brass", add_cyl(0.68, 0.85, (-0.55, 0, 3.02), verts=18)),
        ("Gunmetal", add_cyl(0.45, 0.65, (0.65, 0, 2.92), verts=16)),
        ("Gunmetal", add_cyl(0.22, 2.8, (0.95, 0.75, 3.8), verts=12)),
        ("CharredLog", add_box((2.2, 1.4, 0.4), (0, -0.35, 1.25), bevel_w=0.02)),
    ]
    export_station("GalleyTripod", parts, tris=5000, cam_dist=10.0)


def build_cargo_container():
    reset()
    parts = [
        ("Gunmetal", add_box((6.2, 3.6, 4.0), (0, 0, 2.0), bevel_w=0.05)),
        ("Hazard", add_box((6.3, 3.7, 0.35), (0, 0, 0.2), bevel_w=0.02)),
        ("Brass", add_cyl(0.08, 3.6, (-2.6, -1.84, 2.0), verts=10)),
        ("Brass", add_cyl(0.08, 3.6, (2.6, -1.84, 2.0), verts=10)),
    ]
    for rx in range(-24, 25, 8):
        parts.append(("Gunmetal", add_box((0.28, 3.72, 3.6), (rx * 0.1, 0, 2.05), bevel_w=0.02)))
    export_station("CargoContainer", parts, tris=5000, cam_dist=13.0)


def build_crew_bunk():
    reset()
    parts = [
        ("DriftWood", add_box((0.32, 0.32, 4.8), (-2.2, -1.1, 2.4), bevel_w=0.03)),
        ("DriftWood", add_box((0.32, 0.32, 4.8), (2.2, -1.1, 2.4), bevel_w=0.03)),
        ("DriftWood", add_box((0.32, 0.32, 4.8), (-2.2, 1.1, 2.4), bevel_w=0.03)),
        ("DriftWood", add_box((0.32, 0.32, 4.8), (2.2, 1.1, 2.4), bevel_w=0.03)),
        ("OakWood", add_box((4.4, 2.2, 0.28), (0, 0, 1.1), bevel_w=0.03)),
        ("OakWood", add_box((4.4, 2.2, 0.28), (0, 0, 3.3), bevel_w=0.03)),
        ("Canvas", add_box((4.0, 1.9, 0.38), (0, 0, 1.42), bevel_w=0.06)),
        ("Canvas", add_box((4.0, 1.9, 0.38), (0, 0, 3.62), bevel_w=0.06)),
        ("DriftWood", add_box((0.18, 0.18, 4.2), (1.8, -1.2, 2.2), bevel_w=0.02)),
    ]
    export_station("CrewBunk", parts, tris=5000, cam_dist=11.0)


def build_vehicle_slipway():
    reset()
    parts = [
        ("Hazard", add_box((5.4, 6.2, 0.32), (0, 0, 0.16), bevel_w=0.03)),
        ("OakWood", add_box((4.8, 5.8, 0.34), (0, 0, 0.72), rot=(math.radians(-10), 0, 0), bevel_w=0.03)),
        ("Gunmetal", add_box((0.35, 0.35, 2.2), (-2.2, 2.3, 1.2), bevel_w=0.02)),
        ("Gunmetal", add_box((0.35, 0.35, 2.2), (2.2, 2.3, 1.2), bevel_w=0.02)),
        ("Brass", add_cyl(0.42, 1.4, (0, 2.3, 1.85), rot=(0, math.radians(90), 0), verts=16)),
    ]
    for ry in (-1.8, -0.6, 0.6, 1.8):
        parts.append(("Gunmetal", add_cyl(0.22, 4.2, (0, ry, 0.92 - ry * 0.16), rot=(0, math.radians(90), 0), verts=12)))
    export_station("VehicleSlipway", parts, tris=5000, cam_dist=13.0)


def build_radar_tower():
    reset()
    parts = [
        ("Hazard", add_box((3.6, 3.6, 0.36), (0, 0, 0.18), bevel_w=0.03)),
        ("Gunmetal", add_box((2.4, 2.4, 1.4), (0, 0, 1.05), bevel_w=0.04)),
        ("Gunmetal", add_cyl(0.32, 6.8, (0, 0, 4.8), verts=12)),
        ("YellowSteel", add_box((2.8, 0.35, 1.3), (0, -0.2, 8.4), bevel_w=0.05)),
        ("Brass", add_cyl(0.28, 0.6, (0, 0, 9.3), verts=12)),
    ]
    for sx in (-0.85, 0.85):
        for sy in (-0.85, 0.85):
            parts.append(("Gunmetal", add_cyl(0.1, 6.2, (sx, sy, 4.6), verts=8)))
    export_station("RadarTower", parts, tris=5500, cam_dist=14.0)


def build_marina_generator():
    reset()
    parts = [
        ("Hazard", add_box((4.4, 3.2, 0.36), (0, 0, 0.18), bevel_w=0.03)),
        ("YellowSteel", add_box((3.6, 2.4, 2.2), (0, 0, 1.45), bevel_w=0.06)),
        ("Gunmetal", add_cyl(0.55, 1.4, (-1.1, 0, 2.8), rot=(0, math.radians(90), 0), verts=16)),
        ("Brass", add_cyl(0.38, 1.2, (0.9, 0, 2.7), rot=(0, math.radians(90), 0), verts=14)),
        ("Gunmetal", add_cyl(0.18, 2.2, (1.2, 0.7, 3.4), verts=12)),
        ("Brass", add_box((0.9, 0.16, 0.9), (0, -1.25, 1.6), bevel_w=0.02)),
    ]
    export_station("MarinaGenerator", parts, tris=5000, cam_dist=10.5)


def build_boathouse_cabin():
    reset()
    parts = [
        ("DriftWood", add_box((6.4, 6.0, 0.4), (0, 0, 0.2), bevel_w=0.03)),
        ("DriftWood", add_box((6.0, 0.35, 5.2), (0, 2.8, 2.8), bevel_w=0.03)),
        ("DriftWood", add_box((0.35, 5.6, 5.2), (-2.85, 0, 2.8), bevel_w=0.03)),
        ("DriftWood", add_box((0.35, 5.6, 5.2), (2.85, 0, 2.8), bevel_w=0.03)),
        ("Gunmetal", add_box((6.8, 6.6, 0.35), (0, 0, 5.6), rot=(math.radians(8), 0, 0), bevel_w=0.03)),
        ("Brass", add_cyl(0.55, 0.45, (2.9, 0, 3.2), rot=(0, math.radians(90), 0), verts=16)),
    ]
    export_station("BoathouseCabin", parts, tris=5500, cam_dist=14.5)


def build_armory_bench():
    reset()
    parts = [
        ("Gunmetal", add_box((4.8, 2.8, 0.32), (0, 0, 0.16), bevel_w=0.03)),
        ("OakWood", add_box((4.4, 2.4, 0.32), (0, 0, 2.4), bevel_w=0.03)),
        ("Gunmetal", add_box((4.4, 0.28, 2.6), (0, 1.05, 3.8), bevel_w=0.03)),
        ("Brass", add_box((1.3, 0.9, 0.8), (-1.4, -0.3, 0.75), bevel_w=0.03)),
        ("Gunmetal", add_cyl(0.1, 2.2, (0, 0.85, 4.1), rot=(0, math.radians(90), 0), verts=10)),
        ("Gunmetal", add_cyl(0.1, 1.8, (0.2, 0.85, 3.4), rot=(0, math.radians(90), 0), verts=10)),
    ]
    for sx in (-1.9, 1.9):
        for sy in (-0.95, 0.95):
            parts.append(("Gunmetal", add_box((0.32, 0.32, 2.2), (sx, sy, 1.25), bevel_w=0.02)))
    export_station("ArmoryBench", parts, tris=5500, cam_dist=11.0)


def build_harpoon_turret():
    reset()
    parts = [
        ("Hazard", add_box((3.2, 3.2, 0.34), (0, 0, 0.17), bevel_w=0.03)),
        ("Gunmetal", add_cyl(0.95, 0.9, (0, 0, 0.8), verts=18)),
        ("Gunmetal", add_box((1.4, 2.2, 1.1), (0, 0, 1.85), bevel_w=0.04)),
        ("Brass", add_cyl(0.48, 0.7, (0.95, 0.2, 1.9), rot=(0, math.radians(90), 0), verts=16)),
        ("Gunmetal", add_cyl(0.1, 4.2, (0, -1.6, 2.1), rot=(math.radians(90), 0, 0), verts=12)),
        ("Brass", add_cone(0.32, 0.02, 0.9, (0, -3.9, 2.1), rot=(math.radians(-90), 0, 0), verts=8)),
    ]
    export_station("HarpoonTurret", parts, tris=5000, cam_dist=10.0)


def build_plasma_turret():
    reset()
    parts = [
        ("Hazard", add_box((3.2, 3.2, 0.34), (0, 0, 0.17), bevel_w=0.03)),
        ("Gunmetal", add_cyl(1.0, 1.0, (0, 0, 0.85), verts=18)),
        ("Gunmetal", add_box((1.6, 2.0, 1.2), (0, 0, 1.95), bevel_w=0.05)),
        ("Brass", add_cyl(0.42, 2.4, (0, -1.5, 2.05), rot=(math.radians(90), 0, 0), verts=16)),
        ("Brass", add_cyl(0.58, 0.24, (0, -1.0, 2.05), rot=(math.radians(90), 0, 0), verts=16)),
        ("Brass", add_cyl(0.58, 0.24, (0, -1.8, 2.05), rot=(math.radians(90), 0, 0), verts=16)),
        ("Brass", add_cyl(0.58, 0.24, (0, -2.5, 2.05), rot=(math.radians(90), 0, 0), verts=16)),
    ]
    export_station("PlasmaTurret", parts, tris=5200, cam_dist=10.0)


if __name__ == "__main__":
    build_marina_helm()
    build_scrap_compactor()
    build_blueprint_board()
    build_galley_tripod()
    build_cargo_container()
    build_crew_bunk()
    build_vehicle_slipway()
    build_radar_tower()
    build_marina_generator()
    build_boathouse_cabin()
    build_armory_bench()
    build_harpoon_turret()
    build_plasma_turret()
    print("ALL_13_MODULAR_STATIONS_BUILT", flush=True)
