"""ALIEN LAB alien family — procedural Blender models.

Run:  blender -b -P tools/blender/aliens.py -- <out_dir>

Builds the five variants (Basic, Fast, Strong, Flying, Teleport) from one shared base
(skin-modifier body + egg head + big dark eyes), renders a lineup, and exports each
variant as FBX + GLB for the Roblox 3D Importer. 1 Blender unit = 1 stud (~5.6 studs tall).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "art/aliens"
os.makedirs(OUT, exist_ok=True)


def srgb(r, g, b):
    def lin(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (lin(r), lin(g), lin(b), 1.0)


VARIANTS = {
    "Basic": dict(skin=(110, 205, 60), dark=(62, 140, 40), glow=(150, 255, 90), h=1.0, w=1.0, d=1.0, head=1.0),
    "Fast": dict(skin=(30, 95, 235), dark=(14, 40, 120), glow=(60, 210, 255), h=1.02, w=0.86, d=0.86, head=0.98),
    "Strong": dict(skin=(215, 35, 45), dark=(45, 22, 30), glow=(255, 90, 50), h=1.1, w=1.32, d=1.2, head=1.0),
    "Flying": dict(skin=(120, 50, 200), dark=(50, 22, 90), glow=(205, 120, 255), h=1.0, w=0.95, d=0.95, head=1.0),
    "Teleport": dict(skin=(240, 185, 30), dark=(120, 80, 10), glow=(255, 235, 120), h=0.98, w=0.92, d=0.92, head=1.02),
}

# ------------------------------------------------------------------ scene setup


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, rough=0.45, emission=None, strength=0.0, metallic=0.0, spec=0.4):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec
    if emission is not None:
        key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        bsdf.inputs[key].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = strength
    return m


def link(obj, coll):
    coll.objects.link(obj)
    return obj


def assign(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def shade_smooth(obj):
    for p in obj.data.polygons:
        p.use_smooth = True


def uv_sphere(name, coll, loc, scale, mat, segs=32, rings=16, rot=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=0.5)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    link(obj, coll)
    obj.location = loc
    obj.scale = scale
    obj.rotation_euler = Euler(rot)
    assign(obj, mat)
    shade_smooth(obj)
    return obj


def box(name, coll, loc, scale, mat, rot=(0, 0, 0), bevel=0.0):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    link(obj, coll)
    obj.location = loc
    obj.scale = scale
    obj.rotation_euler = Euler(rot)
    assign(obj, mat)
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 3
        shade_smooth(obj)
    return obj


def torus(name, coll, loc, major, minor, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    for c in obj.users_collection:
        c.objects.unlink(obj)
    link(obj, coll)
    assign(obj, mat)
    shade_smooth(obj)
    return obj


# ------------------------------------------------------------------ the alien


def skin_body(name, coll, v, mat):
    """Organic body from a skeleton + Skin modifier + Subdivision (shared by all variants)."""
    w, d, h = v["w"], v["d"], v["h"]
    # (x, y, z) Blender coords: -Y is the front. radii (rx, ry)
    pts = {
        "pelvis": ((0, 0, 2.55), (0.55, 0.42)),
        "belly": ((0, 0, 3.15), (0.5, 0.38)),
        "chest": ((0, 0, 3.85), (0.68, 0.45)),
        "neck": ((0, 0, 4.55), (0.2, 0.2)),
        "shL": ((-0.92, 0, 4.2), (0.27, 0.27)),
        "elL": ((-1.2, 0.02, 3.35), (0.2, 0.2)),
        "wrL": ((-1.3, -0.05, 2.5), (0.21, 0.21)),
        "shR": ((0.92, 0, 4.2), (0.27, 0.27)),
        "elR": ((1.2, 0.02, 3.35), (0.2, 0.2)),
        "wrR": ((1.3, -0.05, 2.5), (0.21, 0.21)),
        "hpL": ((-0.38, 0, 2.4), (0.3, 0.3)),
        "knL": ((-0.45, -0.04, 1.35), (0.24, 0.24)),
        "anL": ((-0.48, 0, 0.42), (0.24, 0.24)),
        "hpR": ((0.38, 0, 2.4), (0.3, 0.3)),
        "knR": ((0.45, -0.04, 1.35), (0.24, 0.24)),
        "anR": ((0.48, 0, 0.42), (0.24, 0.24)),
    }
    edges = [
        ("pelvis", "belly"), ("belly", "chest"), ("chest", "neck"),
        ("chest", "shL"), ("shL", "elL"), ("elL", "wrL"),
        ("chest", "shR"), ("shR", "elR"), ("elR", "wrR"),
        ("pelvis", "hpL"), ("hpL", "knL"), ("knL", "anL"),
        ("pelvis", "hpR"), ("hpR", "knR"), ("knR", "anR"),
    ]
    names = list(pts.keys())
    mesh = bpy.data.meshes.new(name)
    verts = [Vector((p[0][0] * w, p[0][1] * d, p[0][2] * h)) for p in pts.values()]
    mesh.from_pydata(verts, [(names.index(a), names.index(b)) for a, b in edges], [])
    obj = bpy.data.objects.new(name, mesh)
    link(obj, coll)
    skin = obj.modifiers.new("Skin", "SKIN")
    skin.use_smooth_shade = True
    for i, (key, (_, r)) in enumerate(pts.items()):
        sv = mesh.skin_vertices[0].data[i]
        sv.radius = (r[0] * w, r[1] * d)
        if key == "pelvis":
            sv.use_root = True
    sub = obj.modifiers.new("Subdiv", "SUBSURF")
    sub.levels = 2
    sub.render_levels = 2
    assign(obj, mat)
    return obj


def build_alien(key, coll, x_offset=0.0):
    v = VARIANTS[key]
    skin = material(f"{key}_Skin", srgb(*v["skin"]), rough=0.42)
    dark = material(f"{key}_Dark", srgb(*v["dark"]), rough=0.5)
    glow = material(f"{key}_Glow", srgb(*v["glow"]), rough=0.3, emission=srgb(*v["glow"]), strength=6.0)
    eye = material("Eye", srgb(8, 8, 12), rough=0.08, spec=0.8)
    glint = material("Glint", srgb(255, 255, 255), emission=srgb(255, 255, 255), strength=8.0)

    body_mat = dark if key == "Strong" else skin
    parts = []
    w, d, h, hs = v["w"], v["d"], v["h"], v["head"]
    parts.append(skin_body(f"{key}_Body", coll, v, body_mat))

    # chunky feet & mitten hands (reference: big rounded feet, chunky three-finger hands)
    for side in (-1, 1):
        parts.append(box(f"{key}_Foot", coll, (side * 0.48 * w, -0.22 * d, 0.3), (0.66 * w, 1.1 * d, 0.6), body_mat, bevel=0.2))
        hand_s = 1.4 if key == "Strong" else 1.0
        parts.append(uv_sphere(f"{key}_Hand", coll, (side * 1.3 * w, -0.06 * d, 2.28 * h), (0.5 * w * hand_s, 0.42 * d * hand_s, 0.6 * hand_s), body_mat))
        # three chunky fingers
        for f in (-1, 0, 1):
            parts.append(uv_sphere(f"{key}_Finger", coll, (side * 1.3 * w + f * 0.13 * w * hand_s, -0.12 * d, 1.98 * h - abs(f) * 0.04),
                                   (0.13 * hand_s, 0.13 * hand_s, 0.3 * hand_s), body_mat))

    # head: egg cranium + narrow jaw
    hz = 4.55 * h
    H = 2.35 * hs
    head_mat = skin
    parts.append(uv_sphere(f"{key}_Cranium", coll, (0, 0, hz + 0.95), (H * 0.86, H * 0.84, H * 0.74), head_mat, segs=48, rings=24))
    parts.append(uv_sphere(f"{key}_Jaw", coll, (0, -0.06, hz + 0.25), (H * 0.42, H * 0.44, H * 0.42), head_mat))
    # eyes: big, dark, tilted
    for side in (-1, 1):
        e = uv_sphere(f"{key}_Eye", coll, (side * H * 0.2, -H * 0.36, hz + 0.72), (H * 0.34, H * 0.12, H * 0.19), eye,
                      rot=(math.radians(-8), math.radians(side * -28), math.radians(side * -18)))
        parts.append(e)
        parts.append(uv_sphere(f"{key}_Glint", coll, (side * H * 0.17, -H * 0.43, hz + 0.78), (H * 0.09, H * 0.05, H * 0.06), glint))

    if key == "Basic":
        # darker organic spots
        for (sx, sz, sc) in ((0.25, 3.9, 0.35), (-0.3, 3.4, 0.28), (-0.4, 1.9, 0.25), (0.42, 1.1, 0.22), (0.85, 4.15, 0.2)):
            parts.append(uv_sphere(f"{key}_Spot", coll, (sx * w, -0.43 * d, sz * h), (sc, 0.08, sc * 0.8), dark))
        parts.append(uv_sphere(f"{key}_Spot", coll, (0.35, -0.2, hz + 1.65), (0.45, 0.4, 0.12), dark, rot=(0.3, 0.2, 0)))
    else:
        # glowing chevrons: chest V + forearms + shins, head stripes
        def chevron(cx, cy, cz, size, facing_y=-1):
            for side in (-1, 1):
                parts.append(box(f"{key}_Chevron", coll, (cx + side * size * 0.32, cy, cz), (size * 0.72, 0.06, size * 0.2), glow,
                                 rot=(0, math.radians(-side * 38), 0)))

        chevron(0, -0.47 * d, 3.75 * h, 0.9 * w)
        for side in (-1, 1):
            chevron(side * 1.25 * w, -0.24 * d, 3.0 * h, 0.4)
            chevron(side * 0.46 * w, -0.27 * d, 0.95 * h, 0.42)
        for side in (-1, 1):
            parts.append(box(f"{key}_HeadStripe", coll, (side * H * 0.15, -H * 0.3, hz + 1.45), (0.12, 0.06, 0.6), glow,
                             rot=(math.radians(-40), 0, math.radians(side * 14))))

    if key == "Strong":
        for side in (-1, 1):
            parts.append(uv_sphere(f"{key}_ShoulderPad", coll, (side * 1.0 * w, 0, 4.3 * h), (0.95, 0.85, 0.7), skin))
    if key == "Flying":
        for side in (-1, 1):
            mesh = bpy.data.meshes.new(f"{key}_Wing")
            verts = [(0, 0, 0), (side * 1.9, 0.25, 0.55), (side * 1.4, 0.2, -0.9), (side * 0.6, 0.1, -0.5)]
            mesh.from_pydata(verts, [], [(0, 1, 2, 3)])
            wing = bpy.data.objects.new(f"{key}_Wing", mesh)
            link(wing, coll)
            wing.location = (side * 0.55 * w, 0.38 * d, 4.0 * h)
            sol = wing.modifiers.new("Solid", "SOLIDIFY")
            sol.thickness = 0.06
            assign(wing, dark)
            parts.append(wing)
            edge = box(f"{key}_WingEdge", coll, (side * (0.55 * w + 0.95), 0.52 * d, 4.28 * h), (1.95, 0.05, 0.07), glow,
                       rot=(0, math.radians(side * -16), 0))
            parts.append(edge)
    if key == "Teleport":
        parts.append(torus(f"{key}_Halo", coll, (0, 0, hz + 1.95), 0.85, 0.05, glow))
        for i in range(3):
            a = i / 3 * math.tau
            parts.append(uv_sphere(f"{key}_Mote", coll, (math.cos(a) * 1.4, math.sin(a) * 1.4, hz + 1.2), (0.18, 0.18, 0.18), glow))

    root = bpy.data.objects.new(f"{key}Alien", None)
    link(root, coll)
    for p in parts:
        p.parent = root
    root.location = (x_offset, 0, 0)
    return root, parts


# ------------------------------------------------------------------ render + export


def setup_render(scene, w=1800, h=900, samples=160):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False  # the distro Blender build has no OpenImageDenoise
    scene.cycles.max_bounces = 6
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 90
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = srgb(16, 26, 48)
    bg.inputs["Strength"].default_value = 0.6


def light(name, kind, loc, energy, color=(1, 1, 1), size=3.0, rot=(0, 0, 0)):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = color
    if kind == "AREA":
        data.size = size
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = Euler(rot)
    return obj


def look_at(obj, target):
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def main():
    reset()
    scene = bpy.context.scene
    coll = bpy.data.collections.new("Aliens")
    scene.collection.children.link(coll)
    order = ["Basic", "Fast", "Strong", "Flying", "Teleport"]
    roots = {}
    for i, key in enumerate(order):
        root, parts = build_alien(key, coll, x_offset=(i - 2) * 3.6)
        roots[key] = (root, parts)

    # floor
    floor_mat = material("Floor", srgb(28, 40, 70), rough=0.35)
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
    floor = bpy.context.active_object
    assign(floor, floor_mat)
    glow_ring = material("RingGlow", srgb(0, 190, 255), emission=srgb(0, 190, 255), strength=3.0)
    for i in range(5):
        torus(f"Pad{i}", scene.collection, ((i - 2) * 3.6, 0, 0.02), 1.3, 0.04, glow_ring)

    setup_render(scene)
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 42
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (3.5, -21, 6.2)
    look_at(cam, (0.4, 0, 3.0))
    scene.camera = cam
    light("Key", "AREA", (6, -10, 12), 2600, size=8, rot=(math.radians(40), 0, math.radians(30)))
    look_at(bpy.data.objects["Key"], (0, 0, 3))
    light("Fill", "AREA", (-10, -8, 6), 900, color=(0.7, 0.85, 1.0), size=8)
    look_at(bpy.data.objects["Fill"], (0, 0, 3))
    light("Rim", "AREA", (0, 10, 9), 2200, color=(0.6, 0.8, 1.0), size=10)
    look_at(bpy.data.objects["Rim"], (0, 0, 3))

    scene.render.filepath = os.path.join(OUT, "alien_family_lineup.jpg")
    bpy.ops.render.render(write_still=True)
    print("rendered lineup")

    # close-up of the approved blue Fast alien
    cam.location = (roots["Fast"][0].location.x + 2.2, -7.0, 5.4)
    look_at(cam, (roots["Fast"][0].location.x, 0, 4.3))
    cam_data.lens = 50
    scene.render.resolution_x = 1200
    scene.render.resolution_y = 1200
    scene.render.filepath = os.path.join(OUT, "fast_alien_closeup.jpg")
    bpy.ops.render.render(write_still=True)
    print("rendered closeup")

    # export each variant (modifiers applied by the exporters)
    for key in order:
        root, parts = roots[key]
        bpy.ops.object.select_all(action="DESELECT")
        old = root.location.copy()
        root.location = (0, 0, 0)
        bpy.context.view_layer.update()
        for p in parts:
            p.select_set(True)
        root.select_set(True)
        bpy.context.view_layer.objects.active = root
        fbx = os.path.join(OUT, f"{key}Alien.fbx")
        bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                                 use_mesh_modifiers=True, mesh_smooth_type="FACE", add_leaf_bones=False, axis_forward="-Z", axis_up="Y")
        glb = os.path.join(OUT, f"{key}Alien.glb")
        bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_apply=True, export_format="GLB")
        root.location = old
        print("exported", key)

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "alien_family.blend"))


main()
