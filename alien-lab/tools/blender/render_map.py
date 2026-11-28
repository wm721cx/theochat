"""Render 3D previews of the generated Roblox map (from build/parts.json) in Blender.

Run:  blender -b -P tools/blender/render_map.py -- build/parts.json art/map

Roblox (X right, Y up, Z back) -> Blender (X right, Y forward, Z up): (x, y, z) -> (x, -z, y).
Each part becomes an instance of a shared unit primitive with its exact CFrame and size.
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SRC = args[0] if args else "build/parts.json"
OUT = args[1] if len(args) > 1 else "art/map"
ONLY = args[2].split(",") if len(args) > 2 else None  # optional: render only these shot prefixes
os.makedirs(OUT, exist_ok=True)

P = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))


def lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def unit_mesh(kind):
    mesh = bpy.data.meshes.new("unit_" + kind)
    bm = bmesh.new()
    if kind == "Ball":
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=0.5)
    elif kind == "Cylinder":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.5, radius2=0.5, depth=1.0)
        # Roblox cylinders run along local X; bmesh cones run along Z
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "Y"))
    else:
        bmesh.ops.create_cube(bm, size=1.0)
    bm.to_mesh(mesh)
    bm.free()
    if kind != "Block":
        for p in mesh.polygons:
            p.use_smooth = True
    return mesh


UNITS = {k: unit_mesh(k) for k in ("Block", "Ball", "Cylinder")}
for _mesh in UNITS.values():
    _mesh.materials.append(None)
mats = {}


def mat_for(color, material, transparency):
    key = (tuple(color), material, round(transparency, 2))
    if key in mats:
        return mats[key]
    m = bpy.data.materials.new(f"m{len(mats)}")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    rgba = (lin(color[0]), lin(color[1]), lin(color[2]), 1)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.5
    if material in ("Metal", "DiamondPlate", "Foil", "CorrodedMetal"):
        bsdf.inputs["Metallic"].default_value = 0.6
        bsdf.inputs["Roughness"].default_value = 0.35
    if material == "Neon":
        key2 = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        bsdf.inputs[key2].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = 4.0
    if material == "ForceField":
        key2 = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        bsdf.inputs[key2].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = 2.0
        transparency = max(transparency, 0.5)
    if material == "Glass":
        bsdf.inputs["Roughness"].default_value = 0.05
        transparency = max(transparency, 0.45)
    if transparency > 0.01:
        bsdf.inputs["Alpha"].default_value = 1 - transparency
        m.blend_method = "BLEND"
    mats[key] = m
    return m


parts = json.load(open(SRC))
coll = bpy.data.collections.new("Map")
scene.collection.children.link(coll)
objs = []
for p in parts:
    if p["t"] >= 0.95:
        continue
    kind = p["sh"] if p["sh"] in UNITS else "Block"
    r = p["r"]
    R = Matrix(((r[0], r[1], r[2]), (r[3], r[4], r[5]), (r[6], r[7], r[8])))
    S = Matrix.Diagonal(Vector(p["s"]))
    M3 = P @ R @ S
    pos = P @ Vector(p["p"])
    M4 = M3.to_4x4()
    M4.translation = pos
    o = bpy.data.objects.new(p["n"], UNITS[kind])
    o.matrix_world = M4
    coll.objects.link(o)
    objs.append((o, p))

# shared meshes with one empty slot; each object links its own material (OBJECT slot)
for o, p in objs:
    o.material_slots[0].link = "OBJECT"
    o.material_slots[0].material = mat_for(p["c"], p["m"], p["t"])
    o["path"] = p["path"]
    o["y"] = p["p"][1]
    o["name"] = p["n"]
print("objects:", len(objs), "materials:", len(mats))

# lighting: Roblox-like midday sun (ClockTime 13.5, latitude 30)
sun_data = bpy.data.lights.new("Sun", "SUN")
sun_data.energy = 4.2
sun_data.angle = math.radians(2.5)
sun = bpy.data.objects.new("Sun", sun_data)
scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(32), math.radians(10), math.radians(35))
world = bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (lin(150), lin(200), lin(245), 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 64
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 4
scene.render.resolution_x = 1600
scene.render.resolution_y = 900
scene.view_settings.view_transform = "Standard"

cam_data = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam


def rb(x, y, z):
    return P @ Vector((x, y, z))


def look(from_rb, to_rb, lens=35):
    cam.location = rb(*from_rb)
    d = rb(*to_rb) - cam.location
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam_data.lens = lens


def visible(pred):
    for o, p in objs:
        hide = not pred(p)
        o.hide_render = hide


def shot(name, pred, frm, to, lens=35, samples=64):
    if ONLY and not any(name.startswith(o) for o in ONLY):
        return
    visible(pred)
    look(frm, to, lens)
    scene.cycles.samples = samples
    scene.render.filepath = os.path.join(OUT, name)
    bpy.ops.render.render(write_still=True)
    print("rendered", name)


ROOFS = ("Roof", "Ceiling", "ACUnit", "ACFan", "FacadeTrim", "FacadeGlow")


def no_roof(p):
    return not any(k in p["n"] for k in ROOFS)


above = lambda p: p["p"][1] > -6
# 1) aerial overview (everything above ground, roofs on)
shot("01_overview.png", above, (330, 260, 420), (-20, 0, 40), lens=28)
# 2) facility cutaway (roofs off)
shot("02_facility_cutaway.png", lambda p: above(p) and no_roof(p), (60, 190, 150), (0, 0, -5), lens=30)
# 3) lobby + mission board close-up (roofs off)
shot("03_lobby.png", lambda p: above(p) and no_roof(p), (20, 60, 70), (-45, 8, 38), lens=30)
# 4) sewer + secret lab cutaway (underground only, ceilings off)
shot("04_sewer_secret_lab.png", lambda p: p["p"][1] < -8 and "Ceiling" not in p["n"], (230, 110, 170), (80, -40, -10), lens=30)
# 5) hideout + outskirts (roofs off)
shot("05_hideout.png", lambda p: above(p) and no_roof(p) and "HideoutRoof" not in p["n"], (300, 90, 330), (200, 0, 255), lens=32)
# 6) lab district
shot("06_lab_district.png", above, (-150, 90, 190), (-300, 0, 20), lens=30)
