"""Render the fortress-village hub (Phase 2) as 2D sprites for Bloodveil.

Every asset shares one orthographic 3/4 camera and one pixel density (PPM), so
buildings, walls and props line up in Godot without per-asset scaling. Cycles
with a shadow catcher bakes soft contact shadows into each transparent PNG.

Output: assets/blender_renders/hub/<name>.png plus hub_manifest.json with the
pixel anchor of each asset's ground origin and its footprint in metres.

Run:
  blender --background --factory-startup --python blender/generate_hub_village.py
  blender --background --factory-startup --python blender/generate_hub_village.py -- --only=smithy,tavern
"""

import json
import math
import os
import random
import sys

import bpy
from mathutils import Euler, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "blender_renders", "hub")
BLEND_PATH = os.path.join(ROOT, "blender", "bloodveil_hub_village.blend")
os.makedirs(OUT_DIR, exist_ok=True)

PPM = 128                     # rendered pixels per metre (Godot shows them at 0.5 scale)
CAM_PITCH = math.radians(50)  # camera tilt away from straight down
SUN_DIR = Vector((-0.45, -0.6, 1.0)).normalized()  # points towards the sun
SAMPLES = 96

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = set()
for _arg in ARGS:
    if _arg.startswith("--only="):
        ONLY = set(filter(None, _arg.split("=", 1)[1].split(",")))

rng = random.Random(1907)


# ---------------------------------------------------------------- materials --

def material(name, color, metallic=0.0, roughness=0.7, emission=None, strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def noisy(mat, low, high, scale=6.0, bump=0.25, distance=0.05, coords="Object"):
    """Breaks up flat colours with object-space noise and matching bump."""
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    tex = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.62
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (*low, 1.0)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = (*high, 1.0)
    bump_node = nodes.new("ShaderNodeBump")
    bump_node.inputs["Strength"].default_value = bump
    bump_node.inputs["Distance"].default_value = distance
    links.new(tex.outputs[coords], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(noise.outputs["Fac"], bump_node.inputs["Height"])
    links.new(bump_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def bricks(mat, brick_a, brick_b, mortar, scale=3.0, width=0.5, height=0.25):
    """Masonry pattern for stone walls (object space, so it stays put per asset)."""
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    tex = nodes.new("ShaderNodeTexCoord")
    brick = nodes.new("ShaderNodeTexBrick")
    brick.inputs["Scale"].default_value = scale
    brick.inputs["Color1"].default_value = (*brick_a, 1.0)
    brick.inputs["Color2"].default_value = (*brick_b, 1.0)
    brick.inputs["Mortar"].default_value = (*mortar, 1.0)
    brick.inputs["Mortar Size"].default_value = 0.022
    brick.inputs["Brick Width"].default_value = width
    brick.inputs["Row Height"].default_value = height
    brick.offset = 0.5
    bump_node = nodes.new("ShaderNodeBump")
    bump_node.inputs["Strength"].default_value = 0.45
    bump_node.inputs["Distance"].default_value = 0.04
    # Brick rows must run along the height (Z) on both front and side walls,
    # so feed (x + y, z) instead of the raw object xy plane.
    # Floors (normal pointing up) keep the plain xy plane.
    split = nodes.new("ShaderNodeSeparateXYZ")
    add = nodes.new("ShaderNodeMath")
    add.operation = "ADD"
    join = nodes.new("ShaderNodeCombineXYZ")
    links.new(tex.outputs["Object"], split.inputs["Vector"])
    links.new(split.outputs["X"], add.inputs[0])
    links.new(split.outputs["Y"], add.inputs[1])
    links.new(add.outputs["Value"], join.inputs["X"])
    links.new(split.outputs["Z"], join.inputs["Y"])
    geo = nodes.new("ShaderNodeNewGeometry")
    normal = nodes.new("ShaderNodeSeparateXYZ")
    upward = nodes.new("ShaderNodeMath")
    upward.operation = "GREATER_THAN"
    upward.inputs[1].default_value = 0.6
    links.new(geo.outputs["Normal"], normal.inputs["Vector"])
    links.new(normal.outputs["Z"], upward.inputs[0])
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "VECTOR"
    links.new(upward.outputs["Value"], mix.inputs["Factor"])
    links.new(join.outputs["Vector"], mix.inputs["A"])
    links.new(tex.outputs["Object"], mix.inputs["B"])
    links.new(mix.outputs["Result"], brick.inputs["Vector"])
    links.new(brick.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(brick.outputs["Fac"], bump_node.inputs["Height"])
    links.new(bump_node.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def build_materials():
    m = {}
    m["stone"] = bricks(material("Fieldstone wall", (0.42, 0.4, 0.37), roughness=0.86),
                        (0.46, 0.43, 0.39), (0.36, 0.34, 0.33), (0.2, 0.19, 0.18), 2.2, 0.55, 0.28)
    m["stone_light"] = bricks(material("Pale ashlar", (0.6, 0.56, 0.5), roughness=0.8),
                              (0.64, 0.6, 0.53), (0.55, 0.51, 0.46), (0.33, 0.31, 0.29), 1.8, 0.6, 0.3)
    m["rock"] = noisy(material("Rough rock", (0.4, 0.39, 0.37), roughness=0.9),
                      (0.27, 0.27, 0.27), (0.5, 0.48, 0.45), 4.0, 0.5, 0.08)
    m["plaster"] = noisy(material("Lime plaster", (0.86, 0.8, 0.68), roughness=0.88),
                         (0.74, 0.68, 0.57), (0.9, 0.85, 0.74), 3.0, 0.15, 0.02)
    m["timber"] = noisy(material("Oak timber", (0.24, 0.14, 0.08), roughness=0.78),
                        (0.15, 0.085, 0.05), (0.3, 0.18, 0.1), 12.0, 0.3, 0.02)
    m["planks"] = noisy(material("Weathered planks", (0.42, 0.29, 0.17), roughness=0.82),
                        (0.3, 0.2, 0.12), (0.5, 0.36, 0.22), 9.0, 0.3, 0.02)
    m["roof_red"] = noisy(material("Clay roof tiles", (0.52, 0.2, 0.12), roughness=0.7),
                          (0.38, 0.13, 0.08), (0.6, 0.26, 0.16), 7.0, 0.2, 0.02)
    m["roof_slate"] = noisy(material("Slate roof", (0.2, 0.24, 0.3), roughness=0.55),
                            (0.13, 0.16, 0.21), (0.27, 0.31, 0.37), 8.0, 0.2, 0.02)
    m["roof_thatch"] = noisy(material("Thatch", (0.58, 0.46, 0.24), roughness=0.95),
                             (0.45, 0.34, 0.16), (0.68, 0.56, 0.3), 25.0, 0.6, 0.03)
    m["iron"] = material("Black iron", (0.06, 0.06, 0.065), metallic=0.85, roughness=0.42)
    m["steel"] = material("Polished steel", (0.62, 0.64, 0.68), metallic=0.95, roughness=0.22)
    m["gold"] = material("Brass trim", (0.78, 0.56, 0.22), metallic=0.95, roughness=0.3)
    m["window"] = material("Warm window glow", (1.0, 0.72, 0.38), roughness=0.3, emission=(1.0, 0.62, 0.26), strength=3.0)
    m["glass_dark"] = material("Leaded glass", (0.08, 0.1, 0.13), metallic=0.3, roughness=0.12)
    m["fire"] = material("Forge fire", (1.0, 0.35, 0.05), emission=(1.0, 0.32, 0.04), strength=12.0)
    m["coal"] = material("Glowing coal", (0.25, 0.04, 0.01), roughness=0.6, emission=(1.0, 0.18, 0.02), strength=4.0)
    m["water"] = material("Well water", (0.08, 0.2, 0.26), metallic=0.1, roughness=0.05)
    m["cloth_red"] = noisy(material("Crimson cloth", (0.6, 0.07, 0.08), roughness=0.85),
                           (0.45, 0.05, 0.06), (0.68, 0.1, 0.1), 15.0, 0.12, 0.01)
    m["cloth_blue"] = noisy(material("Royal blue cloth", (0.08, 0.18, 0.5), roughness=0.85),
                            (0.05, 0.12, 0.38), (0.1, 0.22, 0.58), 15.0, 0.12, 0.01)
    m["cloth_cream"] = noisy(material("Canvas", (0.86, 0.8, 0.66), roughness=0.9),
                             (0.75, 0.69, 0.56), (0.9, 0.85, 0.72), 15.0, 0.12, 0.01)
    m["cloth_green"] = material("Forest green cloth", (0.1, 0.32, 0.16), roughness=0.85)
    m["paper"] = material("Parchment", (0.9, 0.84, 0.66), roughness=0.92)
    m["leaves"] = noisy(material("Leaves", (0.16, 0.38, 0.12), roughness=0.75),
                        (0.08, 0.24, 0.07), (0.3, 0.52, 0.17), 4.0, 0.6, 0.06)
    m["leaves_dark"] = noisy(material("Pine needles", (0.06, 0.22, 0.12), roughness=0.75),
                             (0.03, 0.14, 0.08), (0.1, 0.3, 0.16), 6.0, 0.6, 0.05)
    m["bark"] = noisy(material("Bark", (0.22, 0.15, 0.1), roughness=0.95),
                      (0.12, 0.08, 0.05), (0.3, 0.21, 0.14), 18.0, 0.6, 0.03)
    m["hay"] = noisy(material("Hay", (0.78, 0.64, 0.3), roughness=0.95),
                     (0.62, 0.5, 0.2), (0.86, 0.74, 0.38), 30.0, 0.6, 0.02)
    m["sack"] = noisy(material("Burlap", (0.6, 0.5, 0.34), roughness=0.95),
                      (0.48, 0.38, 0.25), (0.66, 0.56, 0.4), 30.0, 0.3, 0.01)
    m["flower_red"] = material("Red petals", (0.8, 0.1, 0.12), roughness=0.6)
    m["flower_yellow"] = material("Yellow petals", (0.95, 0.78, 0.18), roughness=0.6)
    m["flower_violet"] = material("Violet petals", (0.48, 0.24, 0.78), roughness=0.6)
    m["rune"] = material("Portal runes", (0.55, 0.25, 1.0), emission=(0.6, 0.28, 1.0), strength=6.0)
    m["potion_red"] = material("Red potion", (0.8, 0.05, 0.1), roughness=0.1, emission=(0.9, 0.06, 0.1), strength=1.5)
    m["potion_blue"] = material("Blue potion", (0.1, 0.4, 0.9), roughness=0.1, emission=(0.15, 0.45, 1.0), strength=1.5)
    m["potion_green"] = material("Green potion", (0.2, 0.8, 0.2), roughness=0.1, emission=(0.25, 0.9, 0.25), strength=1.5)
    m["pottery"] = noisy(material("Terracotta", (0.62, 0.32, 0.18), roughness=0.85),
                         (0.5, 0.25, 0.14), (0.7, 0.38, 0.22), 10.0, 0.1, 0.01)
    m["bone"] = material("Ivory trophy", (0.88, 0.84, 0.74), roughness=0.5)
    m["statue"] = noisy(material("Marble statue", (0.78, 0.76, 0.72), roughness=0.45),
                        (0.66, 0.64, 0.6), (0.86, 0.85, 0.82), 3.0, 0.1, 0.01)
    return m


# ------------------------------------------------------------------- shapes --

def link_to(obj, col):
    for existing in list(obj.users_collection):
        existing.objects.unlink(obj)
    col.objects.link(obj)
    return obj


def box(col, loc, size, mat, bevel=0.03, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    return link_to(obj, col)


def cyl(col, loc, radius, depth, mat, verts=20, rot=(0.0, 0.0, 0.0), radius2=None, bevel=0.0):
    if radius2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=radius2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    return link_to(obj, col)


def sphere(col, loc, scale, mat, subdiv=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.scale = scale
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return link_to(obj, col)


def torus(col, loc, major, minor, mat, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=loc, rotation=rot,
                                     major_segments=32, minor_segments=10)
    obj = bpy.context.object
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return link_to(obj, col)


def beam(col, start, end, size, mat):
    """Square timber between two points."""
    a, b = Vector(start), Vector(end)
    d = b - a
    obj = box(col, (a + b) * 0.5, (size, size, d.length), mat, 0.012)
    obj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return obj


def mesh(col, verts, faces, mat, name="Mesh", smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.materials.append(mat)
    data.update()
    obj = bpy.data.objects.new(name, data)
    col.objects.link(obj)
    if smooth:
        for poly in obj.data.polygons:
            poly.use_smooth = True
    return obj


def gable_roof(col, cx, cy, z0, width, depth, height, mat, ridge_x=True, overhang=0.35, tiles=True):
    """Pitched roof with real tile rows so light catches every course."""
    w = width / 2 + overhang
    d = depth / 2 + overhang
    if ridge_x:
        verts = [(cx - w, cy - d, z0), (cx + w, cy - d, z0), (cx + w, cy + d, z0), (cx - w, cy + d, z0),
                 (cx - w, cy, z0 + height), (cx + w, cy, z0 + height)]
        faces = [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5)]
    else:
        verts = [(cx - w, cy - d, z0), (cx + w, cy - d, z0), (cx + w, cy + d, z0), (cx - w, cy + d, z0),
                 (cx, cy - d, z0 + height), (cx, cy + d, z0 + height)]
        faces = [(0, 4, 5, 3), (1, 2, 5, 4), (0, 1, 4), (2, 3, 5)]
    roof = mesh(col, verts, faces, mat, "Roof")
    solid = roof.modifiers.new("Thickness", "SOLIDIFY")
    solid.thickness = 0.12
    if not tiles:
        return roof
    half = d if ridge_x else w
    span = 2 * w if ridge_x else 2 * d
    run = half
    slope = math.atan2(height, run)
    rows = max(4, int(math.hypot(run, height) / 0.3))
    shingle = 0.42
    count = max(2, int(span / shingle))
    for side in (-1, 1):
        for i in range(rows):
            t = (i + 0.5) / rows
            along = (1.0 - t) * half * side
            z = z0 + t * height + 0.06
            stagger = (shingle / 2) if i % 2 else 0.0
            for k in range(count):
                offset = -span / 2 + (k + 0.5) * span / count + stagger
                if abs(offset) > span / 2 - 0.05:
                    continue
                tilt = rng.uniform(-0.03, 0.03)
                lift = rng.uniform(0.0, 0.02)
                if ridge_x:
                    loc = (cx + offset, cy + along, z + lift)
                    size = (span / count - 0.025, 0.34, 0.05)
                    rot = (-side * slope + tilt, 0.0, rng.uniform(-0.02, 0.02))
                else:
                    loc = (cx + along, cy + offset, z + lift)
                    size = (0.34, span / count - 0.025, 0.05)
                    rot = (0.0, side * slope + tilt, rng.uniform(-0.02, 0.02))
                box(col, loc, size, mat, 0.012, rot)
    ridge_len = 2 * w if ridge_x else 2 * d
    if ridge_x:
        cyl(col, (cx, cy, z0 + height + 0.06), 0.09, ridge_len, mat, 10, (0.0, math.pi / 2, 0.0))
    else:
        cyl(col, (cx, cy, z0 + height + 0.06), 0.09, ridge_len, mat, 10, (math.pi / 2, 0.0, 0.0))
    return roof


def window(col, m, x, y, z, w=0.7, h=0.9, lit=True, side="front"):
    """Framed window on the -Y facade (or a side facade) with shutters and sill."""
    if side == "front":
        box(col, (x, y - 0.02, z), (w + 0.16, 0.1, h + 0.16), m["timber"], 0.01)
        box(col, (x, y - 0.06, z), (w, 0.04, h), m["window"] if lit else m["glass_dark"], 0.0)
        box(col, (x, y - 0.09, z), (0.05, 0.03, h), m["timber"], 0.0)
        box(col, (x, y - 0.09, z), (w, 0.03, 0.05), m["timber"], 0.0)
        box(col, (x, y - 0.14, z - h / 2 - 0.08), (w + 0.3, 0.2, 0.08), m["timber"], 0.01)
        for s in (-1, 1):
            box(col, (x + s * (w / 2 + 0.2), y - 0.06, z), (0.34, 0.05, h + 0.06), m["cloth_green"] if s < 0 else m["planks"], 0.01)
    elif side == "back":
        box(col, (x, y + 0.02, z), (w + 0.16, 0.1, h + 0.16), m["timber"], 0.01)
        box(col, (x, y + 0.06, z), (w, 0.04, h), m["window"] if lit else m["glass_dark"], 0.0)
        box(col, (x, y + 0.09, z), (0.05, 0.03, h), m["timber"], 0.0)
        box(col, (x, y + 0.14, z - h / 2 - 0.08), (w + 0.3, 0.2, 0.08), m["timber"], 0.01)
    else:
        sx = 1 if side == "right" else -1
        box(col, (x + sx * 0.02, y, z), (0.1, w + 0.16, h + 0.16), m["timber"], 0.01)
        box(col, (x + sx * 0.06, y, z), (0.04, w, h), m["window"] if lit else m["glass_dark"], 0.0)


def door(col, m, x, y, z0, w=1.1, h=2.1, arch=True):
    box(col, (x, y - 0.03, z0 + h / 2), (w + 0.24, 0.12, h + 0.12), m["stone_light"], 0.02)
    planks = int(w / 0.18)
    for i in range(planks):
        px = x - w / 2 + (i + 0.5) * w / planks
        box(col, (px, y - 0.08, z0 + h / 2 - 0.04), (w / planks - 0.015, 0.06, h - 0.08), m["planks"], 0.008)
    for hz in (0.35, h - 0.45):
        box(col, (x, y - 0.12, z0 + hz), (w - 0.1, 0.03, 0.08), m["iron"], 0.005)
    sphere(col, (x + w * 0.32, y - 0.14, z0 + h * 0.5), (0.05, 0.05, 0.05), m["gold"], 1)
    if arch:
        cyl(col, (x, y - 0.03, z0 + h), w / 2 + 0.12, 0.12, m["stone_light"], 20, (math.pi / 2, 0.0, 0.0))


def timber_frame(col, m, cx, cy, width, depth, z0, height, posts=4):
    """Exposed half-timbering on the front facade and both sides."""
    fy = cy - depth / 2 - 0.06
    for i in range(posts + 1):
        x = cx - width / 2 + i * width / posts
        beam(col, (x, fy, z0), (x, fy, z0 + height), 0.16, m["timber"])
    for z in (z0 + 0.02, z0 + height * 0.5, z0 + height - 0.05):
        beam(col, (cx - width / 2, fy, z), (cx + width / 2, fy, z), 0.15, m["timber"])
    for i in range(posts):
        x0 = cx - width / 2 + i * width / posts
        x1 = x0 + width / posts
        if i % 2 == 0:
            beam(col, (x0, fy, z0 + height * 0.5), (x1, fy, z0 + height - 0.05), 0.12, m["timber"])
        else:
            beam(col, (x1, fy, z0 + height * 0.5), (x0, fy, z0 + height - 0.05), 0.12, m["timber"])
    for sx in (-1, 1):
        x = cx + sx * (width / 2 + 0.06)
        for j in range(3):
            y = cy - depth / 2 + j * depth / 2
            beam(col, (x, y, z0), (x, y, z0 + height), 0.15, m["timber"])
        beam(col, (x, cy - depth / 2, z0 + height * 0.5), (x, cy + depth / 2, z0 + height * 0.5), 0.14, m["timber"])


def barrel(col, m, loc, scale=1.0, lid_mat=None):
    x, y, z = loc
    h = 0.9 * scale
    r = 0.34 * scale
    cyl(col, (x, y, z + h * 0.25), r * 0.9, h * 0.5, m["planks"], 24, radius2=r)
    cyl(col, (x, y, z + h * 0.75), r, h * 0.5, m["planks"], 24, radius2=r * 0.9)
    for hz in (0.12, 0.5, 0.88):
        torus(col, (x, y, z + h * hz), r * (1.04 if hz == 0.5 else 0.98), 0.025 * scale, m["iron"])
    cyl(col, (x, y, z + h), r * 0.92, 0.03, lid_mat or m["timber"], 24)


def crate(col, m, loc, size=0.8, rot_z=0.0):
    x, y, z = loc
    box(col, (x, y, z + size / 2), (size, size, size), m["planks"], 0.02, (0.0, 0.0, rot_z))
    c, s = math.cos(rot_z), math.sin(rot_z)
    for dx, dy in ((0, -1), (0, 1), (-1, 0), (1, 0)):
        nx, ny = dx * c - dy * s, dx * s + dy * c
        fx, fy = x + nx * (size / 2 + 0.015), y + ny * (size / 2 + 0.015)
        rot = (0.0, 0.0, rot_z + (math.pi / 2 if dx else 0.0))
        box(col, (fx, fy, z + size / 2), (size * 0.98, 0.04, 0.1), m["timber"], 0.005, rot)
        diag = box(col, (fx, fy, z + size / 2), (size * 1.25, 0.035, 0.09), m["timber"], 0.005, rot)
        diag.rotation_euler.rotate_axis("Y", math.radians(45))


def sack(col, m, loc, scale=1.0):
    x, y, z = loc
    sphere(col, (x, y, z + 0.32 * scale), (0.3 * scale, 0.26 * scale, 0.34 * scale), m["sack"], 3)
    cyl(col, (x, y, z + 0.66 * scale), 0.08 * scale, 0.12 * scale, m["sack"], 10, radius2=0.12 * scale)


def lantern(col, m, loc, h=0.45):
    x, y, z = loc
    box(col, (x, y, z + h * 0.5), (0.22, 0.22, h * 0.7), m["window"], 0.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(col, (x + sx * 0.11, y + sy * 0.11, z + h * 0.5), (0.03, 0.03, h * 0.72), m["iron"], 0.0)
    cyl(col, (x, y, z + h * 0.92), 0.18, 0.12, m["iron"], 12, radius2=0.04)
    torus(col, (x, y, z + h + 0.04), 0.05, 0.012, m["iron"], (math.pi / 2, 0.0, 0.0))


def flowerbed(col, m, cx, cy, w, d, count=26):
    box(col, (cx, cy, 0.08), (w, d, 0.16), m["planks"], 0.02)
    box(col, (cx, cy, 0.17), (w - 0.1, d - 0.1, 0.04), m["bark"], 0.0)
    petals = [m["flower_red"], m["flower_yellow"], m["flower_violet"]]
    for _ in range(count):
        x = cx + rng.uniform(-w / 2 + 0.12, w / 2 - 0.12)
        y = cy + rng.uniform(-d / 2 + 0.1, d / 2 - 0.1)
        sphere(col, (x, y, 0.26), (0.09, 0.09, 0.07), m["leaves"], 1)
        sphere(col, (x, y, 0.33), (0.05, 0.05, 0.04), rng.choice(petals), 1)


# ---------------------------------------------------------------- buildings --

def build_smithy(col, m):
    """Blacksmith: stone workshop with an open forge lean-to, anvil and quench barrel."""
    w, d = 5.6, 3.6
    box(col, (0.6, 0.8, 0.25), (w, d, 0.5), m["stone"], 0.04)
    box(col, (0.6, 0.8, 1.9), (w - 0.2, d - 0.2, 2.8), m["stone"], 0.03)
    gable_roof(col, 0.6, 0.8, 3.3, w - 0.2, d - 0.2, 1.7, m["roof_slate"], ridge_x=True)
    door(col, m, 1.9, 0.8 - (d - 0.2) / 2, 0.5, 1.2, 2.1)
    window(col, m, -0.6, 0.8 - (d - 0.2) / 2, 2.2, 0.8, 0.9, lit=True)
    for x in (0.2, 2.2):  # back and side facades for the rotating 3D camera
        window(col, m, x, 0.8 + (d - 0.2) / 2, 2.2, 0.8, 0.9, lit=x > 1, side="back")
    window(col, m, 0.6 + (w - 0.2) / 2, 0.8, 2.2, 0.8, 0.9, lit=True, side="right")
    # chimney with a soot-dark top
    box(col, (-1.4, 1.5, 4.0), (0.8, 0.8, 3.6), m["stone"], 0.03)
    box(col, (-1.4, 1.5, 5.85), (0.95, 0.95, 0.18), m["stone_light"], 0.02)
    box(col, (-1.4, 1.5, 5.96), (0.6, 0.6, 0.06), m["coal"], 0.0)
    # open lean-to on the left over the forge
    for px, py in ((-3.6, -1.6), (-3.6, 0.6), (-1.6, -1.6)):
        beam(col, (px, py, 0.0), (px, py, 2.6), 0.2, m["timber"])
    lean = mesh(col, [(-4.0, -2.0, 2.5), (-1.5, -2.0, 2.5), (-1.5, 1.3, 3.2), (-4.0, 1.3, 3.2)],
                [(0, 1, 2, 3)], m["roof_slate"], "Lean-to")
    lean.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.1
    # forge hearth with glowing coals and a hood
    box(col, (-2.9, 0.2, 0.5), (1.6, 1.2, 1.0), m["stone"], 0.04)
    box(col, (-2.9, 0.15, 1.02), (1.2, 0.8, 0.06), m["coal"], 0.0)
    for i in range(14):
        sphere(col, (-2.9 + rng.uniform(-0.5, 0.5), 0.15 + rng.uniform(-0.3, 0.3), 1.08),
               (0.09, 0.08, 0.05), m["fire"] if i % 3 == 0 else m["coal"], 1)
    hood = mesh(col, [(-3.6, -0.4, 1.9), (-2.2, -0.4, 1.9), (-2.2, 0.8, 1.9), (-3.6, 0.8, 1.9),
                      (-3.1, 0.0, 2.9), (-2.7, 0.0, 2.9), (-2.7, 0.5, 2.9), (-3.1, 0.5, 2.9)],
                [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], m["stone"], "Hood")
    hood.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.08
    # bellows
    box(col, (-3.85, 0.2, 0.95), (0.5, 0.7, 0.2), m["sack"], 0.06)
    # anvil on a stump
    cyl(col, (-1.9, -1.1, 0.35), 0.32, 0.7, m["bark"], 16)
    box(col, (-1.9, -1.1, 0.78), (0.7, 0.3, 0.16), m["iron"], 0.02)
    box(col, (-1.9, -1.1, 0.9), (0.9, 0.34, 0.1), m["iron"], 0.02)
    cyl(col, (-1.33, -1.1, 0.9), 0.12, 0.3, m["iron"], 12, (0.0, math.pi / 2, 0.0), radius2=0.01)
    box(col, (-2.05, -1.12, 1.0), (0.5, 0.06, 0.06), m["timber"], 0.005, (0.0, 0.0, 0.4))
    box(col, (-1.82, -1.04, 1.02), (0.14, 0.12, 0.1), m["iron"], 0.01, (0.0, 0.0, 0.4))
    # quench barrel with water
    barrel(col, m, (-3.6, -1.3, 0.0), 0.95, m["water"])
    # grindstone
    cyl(col, (0.0, -1.6, 0.75), 0.48, 0.16, m["rock"], 28, (0.0, math.pi / 2, 0.0))
    for sx in (-0.18, 0.18):
        beam(col, (sx, -1.6, 0.0), (sx, -1.6, 0.78), 0.1, m["timber"])
    # weapon rack with swords and an axe
    for px in (2.7, 3.9):
        beam(col, (px, -1.4, 0.0), (px, -1.4, 1.5), 0.12, m["timber"])
    beam(col, (2.7, -1.4, 1.35), (3.9, -1.4, 1.35), 0.1, m["timber"])
    beam(col, (2.7, -1.4, 0.3), (3.9, -1.4, 0.3), 0.1, m["timber"])
    for i, px in enumerate((2.95, 3.3, 3.65)):
        box(col, (px, -1.46, 0.85), (0.07, 0.02, 1.0), m["steel"], 0.004, (0.0, 0.08 * (i - 1), 0.0))
        box(col, (px, -1.46, 1.38), (0.24, 0.05, 0.05), m["gold"], 0.004)
    # sign with crossed hammer
    beam(col, (2.95, 0.8 - (d - 0.2) / 2 - 0.1, 3.0), (2.95, 0.8 - (d - 0.2) / 2 - 0.9, 3.0), 0.08, m["iron"])
    box(col, (2.95, 0.8 - (d - 0.2) / 2 - 0.7, 2.6), (0.05, 0.6, 0.6), m["planks"], 0.01)
    box(col, (2.92, 0.8 - (d - 0.2) / 2 - 0.7, 2.6), (0.02, 0.4, 0.1), m["iron"], 0.0, (0.6, 0.0, 0.0))
    crate(col, m, (4.0, 1.9, 0.0), 0.7, 0.2)
    sack(col, m, (4.2, -0.3, 0.0), 0.9)
    return (9.2, 4.6)


def build_storehouse(col, m):
    """Storehouse (Lager): tall timber barn with double doors and a hoist."""
    w, d = 5.0, 5.4
    box(col, (0.0, 0.0, 0.25), (w + 0.2, d + 0.2, 0.5), m["stone"], 0.04)
    box(col, (0.0, 0.0, 2.25), (w, d, 3.5), m["planks"], 0.02)
    timber_frame(col, m, 0.0, 0.0, w, d, 0.5, 3.5, 4)
    gable_roof(col, 0.0, 0.0, 4.0, w, d, 2.4, m["roof_red"], ridge_x=False)
    # gable infill on the front triangle
    mesh(col, [(-w / 2, -d / 2 - 0.02, 4.0), (w / 2, -d / 2 - 0.02, 4.0), (0.0, -d / 2 - 0.02, 6.4)],
         [(0, 1, 2)], m["planks"], "Gable")
    # big double door
    for s in (-1, 1):
        planks = 5
        for i in range(planks):
            px = s * (0.12 + (i + 0.5) * 1.1 / planks)
            box(col, (px, -d / 2 - 0.08, 1.75), (1.1 / planks - 0.02, 0.06, 2.5), m["timber"], 0.006)
        beam(col, (s * 0.1, -d / 2 - 0.12, 0.7), (s * 1.2, -d / 2 - 0.12, 2.7), 0.08, m["planks"])
    box(col, (0.0, -d / 2 - 0.1, 3.08), (2.6, 0.14, 0.14), m["timber"], 0.01)
    # hayloft door + hoist beam
    box(col, (0.0, -d / 2 - 0.06, 4.75), (1.0, 0.05, 1.0), m["timber"], 0.01)
    beam(col, (0.0, -d / 2, 5.7), (0.0, -d / 2 - 1.0, 5.7), 0.16, m["timber"])
    cyl(col, (0.0, -d / 2 - 0.9, 5.45), 0.012, 0.45, m["sack"], 6)
    cyl(col, (0.0, -d / 2 - 0.9, 5.2), 0.09, 0.05, m["iron"], 12, (math.pi / 2, 0.0, 0.0))
    window(col, m, -w / 2 - 0.05, 0.6, 2.4, 0.6, 0.7, lit=False, side="left")
    window(col, m, w / 2 + 0.05, 0.6, 2.4, 0.6, 0.7, lit=True, side="right")
    # goods piled outside
    for i, (x, y, s) in enumerate([(-3.3, -2.0, 0.8), (-3.3, -1.1, 0.8), (-3.3, -1.55, 0.7)]):
        crate(col, m, (x, y, 0.0 if i < 2 else 0.8), s, 0.1 * i)
    for x, y in [(3.2, -2.3), (3.75, -1.9), (3.25, -1.5)]:
        barrel(col, m, (x, y, 0.0), 0.95)
    for x, y in [(-1.9, -3.4), (-1.45, -3.55), (-1.7, -3.1)]:
        sack(col, m, (x, y, 0.0), 0.95)
    # handcart
    box(col, (2.1, -3.6, 0.65), (1.3, 0.9, 0.12), m["planks"], 0.02)
    for s in (-1, 1):
        box(col, (2.1, -3.6 + s * 0.45, 0.85), (1.3, 0.06, 0.4), m["planks"], 0.01)
        cyl(col, (2.2, -3.6 + s * 0.52, 0.42), 0.42, 0.08, m["timber"], 20, (math.pi / 2, 0.0, 0.0))
    beam(col, (1.45, -3.4, 0.7), (0.6, -3.3, 0.35), 0.07, m["timber"])
    beam(col, (1.45, -3.8, 0.7), (0.6, -3.9, 0.35), 0.07, m["timber"])
    sack(col, m, (2.0, -3.6, 0.7), 0.7)
    return (6.0, 6.0)


def build_merchant(col, m):
    """Travelling merchant's stall with striped awning, wares and a cart."""
    for px, py in ((-1.8, -0.8), (1.8, -0.8), (-1.8, 0.9), (1.8, 0.9)):
        beam(col, (px, py, 0.0), (px, py, 2.4 if py < 0 else 2.9), 0.14, m["timber"])
    stripes = 9
    for i in range(stripes):
        x0 = -2.05 + i * 4.1 / stripes
        x1 = x0 + 4.1 / stripes
        mat = m["cloth_red"] if i % 2 == 0 else m["cloth_cream"]
        cloth = mesh(col, [(x0, -1.35, 2.2), (x1, -1.35, 2.2), (x1, 1.05, 3.0), (x0, 1.05, 3.0)], [(0, 1, 2, 3)], mat, "Awning")
        cloth.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.03
        flap = mesh(col, [(x0, -1.35, 2.2), (x1, -1.35, 2.2), (x1, -1.38, 1.95), (x0 + (x1 - x0) / 2, -1.39, 1.85), (x0, -1.38, 1.95)],
                    [(0, 1, 2, 3, 4)], mat, "Valance")
        flap.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.02
    # counter
    box(col, (0.0, -0.55, 0.5), (3.4, 0.8, 1.0), m["planks"], 0.02)
    box(col, (0.0, -0.58, 1.03), (3.6, 0.95, 0.08), m["timber"], 0.015)
    box(col, (0.0, -0.98, 0.5), (3.3, 0.04, 0.9), m["cloth_blue"], 0.0)
    # wares: potions, pots, cloth bolts, a gem box
    potions = [m["potion_red"], m["potion_blue"], m["potion_green"]]
    for i in range(7):
        x = -1.4 + i * 0.22
        cyl(col, (x, -0.7, 1.2), 0.07, 0.22, potions[i % 3], 12)
        cyl(col, (x, -0.7, 1.36), 0.025, 0.1, m["glass_dark"], 8)
    for i, x in enumerate((0.3, 0.7)):
        cyl(col, (x, -0.55, 1.28), 0.16, 0.38, m["pottery"], 18, radius2=0.1)
    for i, mat in enumerate((m["cloth_red"], m["cloth_blue"], m["cloth_green"])):
        cyl(col, (1.15 + i * 0.25, -0.5, 1.18), 0.11, 0.7, mat, 16, (math.pi / 2, 0.0, 0.0))
    box(col, (-0.3, -0.45, 1.15), (0.45, 0.3, 0.16), m["timber"], 0.02)
    for i in range(5):
        sphere(col, (-0.45 + i * 0.075, -0.45, 1.26), (0.035, 0.035, 0.035), potions[i % 3], 1)
    # back shelf with goods
    box(col, (0.0, 0.75, 1.0), (3.4, 0.4, 0.06), m["planks"], 0.01)
    box(col, (0.0, 0.75, 1.6), (3.4, 0.4, 0.06), m["planks"], 0.01)
    for i in range(9):
        x = -1.5 + i * 0.37
        if i % 2:
            cyl(col, (x, 0.75, 1.2), 0.12, 0.3, m["pottery"], 14, radius2=0.08)
        else:
            box(col, (x, 0.75, 1.15), (0.25, 0.25, 0.25), m["planks"], 0.01)
        sphere(col, (x, 0.75, 1.78), (0.1, 0.1, 0.12), potions[i % 3], 1)
    # hanging lantern and goods on the eaves
    lantern(col, m, (1.6, -1.25, 1.55), 0.38)
    for i, x in enumerate((-1.2, -0.7, -0.2)):
        cyl(col, (x, -1.25, 1.85), 0.01, 0.4, m["sack"], 6)
        sphere(col, (x, -1.25, 1.6), (0.1, 0.1, 0.14), m["pottery"] if i % 2 else m["sack"], 1)
    # crates and barrels beside
    crate(col, m, (2.6, -0.9, 0.0), 0.7, 0.3)
    crate(col, m, (2.65, 0.1, 0.0), 0.6, -0.2)
    barrel(col, m, (-2.6, -0.6, 0.0), 0.9)
    sack(col, m, (-2.6, 0.3, 0.0), 0.9)
    # rug in front
    box(col, (0.0, -1.9, 0.015), (2.4, 1.1, 0.02), m["cloth_red"], 0.0)
    box(col, (0.0, -1.9, 0.02), (2.0, 0.75, 0.02), m["cloth_blue"], 0.0)
    return (5.6, 2.6)


def build_tavern(col, m):
    """Tavern with the regulars' table (Stammtisch) on its terrace."""
    w, d = 7.2, 4.6
    box(col, (0.0, 0.6, 0.3), (w + 0.2, d + 0.2, 0.6), m["stone"], 0.04)
    box(col, (0.0, 0.6, 1.7), (w, d, 2.2), m["stone"], 0.03)
    box(col, (0.0, 0.5, 3.9), (w + 0.4, d + 0.4, 2.2), m["plaster"], 0.02)
    timber_frame(col, m, 0.0, 0.5, w + 0.4, d + 0.4, 2.8, 2.2, 6)
    gable_roof(col, 0.0, 0.5, 5.0, w + 0.4, d + 0.4, 2.3, m["roof_red"], ridge_x=True)
    # dormer
    box(col, (1.4, -1.0, 5.8), (1.3, 1.2, 1.2), m["plaster"], 0.02)
    gable_roof(col, 1.4, -1.0, 6.4, 1.3, 1.2, 0.7, m["roof_red"], ridge_x=False, overhang=0.15, tiles=False)
    window(col, m, 1.4, -1.62, 5.85, 0.6, 0.6, lit=True)
    fy = 0.6 - d / 2
    door(col, m, 0.0, fy, 0.6, 1.3, 2.2)
    for x in (-2.4, -1.2, 1.4, 2.6):
        window(col, m, x, fy, 1.9, 0.75, 0.95, lit=True)
    for x in (-2.6, -0.9, 0.9, 2.6):
        window(col, m, x, 0.5 - (d + 0.4) / 2, 4.0, 0.7, 0.8, lit=x != 0.9)
    for x in (-2.4, 0.0, 2.4):  # back and side facades
        window(col, m, x, 0.6 + d / 2, 1.9, 0.75, 0.95, lit=x != 0.0, side="back")
        window(col, m, x, 0.5 + (d + 0.4) / 2, 4.0, 0.7, 0.8, lit=x == 0.0, side="back")
    for sx in (-1, 1):
        window(col, m, sx * (w / 2), 0.6, 1.9, 0.75, 0.95, lit=True, side="right" if sx > 0 else "left")
        window(col, m, sx * ((w + 0.4) / 2), 0.5, 4.0, 0.7, 0.8, lit=sx < 0, side="right" if sx > 0 else "left")
    # chimney
    box(col, (-2.6, 1.6, 6.2), (0.8, 0.8, 2.6), m["stone"], 0.03)
    # hanging sign with a mug
    beam(col, (0.95, fy - 0.1, 3.4), (0.95, fy - 1.1, 3.4), 0.08, m["iron"])
    box(col, (0.95, fy - 0.85, 2.95), (0.06, 0.85, 0.65), m["planks"], 0.02)
    cyl(col, (0.91, fy - 0.85, 2.95), 0.13, 0.32, m["gold"], 14, (0.0, math.pi / 2, 0.0))
    # terrace: stone floor, regulars' table, benches, mugs and a keg
    box(col, (0.0, fy - 1.6, 0.06), (w + 0.6, 3.0, 0.12), m["stone_light"], 0.02)
    for tx in (-2.2, 2.4):
        box(col, (tx, fy - 1.7, 0.78), (2.4, 0.95, 0.1), m["planks"], 0.02)
        for lx in (-1.0, 1.0):
            for ly in (-0.35, 0.35):
                beam(col, (tx + lx, fy - 1.7 + ly, 0.12), (tx + lx, fy - 1.7 + ly, 0.74), 0.09, m["timber"])
        for side in (-1, 1):
            box(col, (tx, fy - 1.7 + side * 0.85, 0.45), (2.3, 0.34, 0.08), m["planks"], 0.015)
            for lx in (-0.95, 0.95):
                beam(col, (tx + lx, fy - 1.7 + side * 0.85, 0.12), (tx + lx, fy - 1.7 + side * 0.85, 0.42), 0.07, m["timber"])
        for i in range(5):
            mx = tx - 0.9 + i * 0.45
            my = fy - 1.7 + (0.2 if i % 2 else -0.2)
            cyl(col, (mx, my, 0.93), 0.07, 0.2, m["planks"], 12)
            torus(col, (mx + 0.08, my, 0.93), 0.05, 0.012, m["iron"], (math.pi / 2, 0.0, 0.0))
            cyl(col, (mx, my, 1.03), 0.06, 0.02, m["cloth_cream"], 12)
        cyl(col, (tx + 0.1, fy - 1.7, 0.86), 0.2, 0.06, m["pottery"], 18)
    barrel(col, m, (-3.9, fy - 0.5, 0.12), 1.0)
    barrel(col, m, (3.9, fy - 0.5, 0.12), 1.0)
    for x in (-3.4, 3.4):
        beam(col, (x, fy - 3.0, 0.12), (x, fy - 3.0, 2.1), 0.12, m["timber"])
        lantern(col, m, (x, fy - 3.0, 2.1), 0.42)
    flowerbed(col, m, -3.5, fy - 3.0 + 1.0, 0.8, 1.2, 10)
    return (8.4, 7.4)


def build_trophy_hall(col, m):
    """Hall of fame: pale ashlar hall with a portico, banners and braziers."""
    w, d = 7.0, 5.0
    box(col, (0.0, 0.8, 0.3), (w + 0.4, d + 0.4, 0.6), m["stone_light"], 0.03)
    box(col, (0.0, 0.8, 2.6), (w, d, 4.0), m["stone_light"], 0.02)
    gable_roof(col, 0.0, 0.8, 4.6, w, d, 1.6, m["roof_slate"], ridge_x=True, overhang=0.25)
    # portico: steps, columns, pediment
    for i in range(3):
        box(col, (0.0, -1.95 - i * 0.3, 0.1 + (2 - i) * 0.2), (5.6 - i * 0.0, 0.35, 0.2 + (2 - i) * 0.4), m["stone_light"], 0.02)
    box(col, (0.0, -1.3, 0.62), (5.6, 1.6, 0.08), m["stone_light"], 0.02)
    for x in (-2.4, -0.8, 0.8, 2.4):
        cyl(col, (x, -1.75, 0.82), 0.32, 0.25, m["stone_light"], 20)
        cyl(col, (x, -1.75, 2.6), 0.24, 3.4, m["stone_light"], 20, radius2=0.21)
        box(col, (x, -1.75, 4.36), (0.6, 0.6, 0.14), m["stone_light"], 0.02)
    box(col, (0.0, -1.5, 4.55), (6.0, 1.0, 0.28), m["stone_light"], 0.02)
    mesh(col, [(-3.0, -2.0, 4.69), (3.0, -2.0, 4.69), (0.0, -2.0, 5.7)], [(0, 1, 2)], m["stone_light"], "Pediment")
    box(col, (0.0, -1.45, 5.15), (6.2, 1.1, 0.12), m["roof_slate"], 0.01, (0.0, math.radians(18.4), 0.0)).location.x = -1.5
    box(col, (1.5, -1.45, 5.15), (3.2, 1.1, 0.12), m["roof_slate"], 0.01, (0.0, math.radians(-18.4), 0.0))
    # golden laurel emblem in the pediment
    torus(col, (0.0, -2.05, 5.05), 0.32, 0.05, m["gold"], (math.pi / 2, 0.0, 0.0))
    sphere(col, (0.0, -2.07, 5.05), (0.14, 0.04, 0.14), m["cloth_red"], 2)
    # big doors
    door(col, m, 0.0, 0.8 - d / 2, 0.6, 1.6, 2.6)
    for x in (-2.4, -0.8, 0.8, 2.4):  # tall back windows for the rotating 3D camera
        window(col, m, x, 0.8 + d / 2, 2.8, 0.6, 1.6, lit=True, side="back")
    # banners between columns
    for x, mat in ((-1.6, m["cloth_red"]), (1.6, m["cloth_blue"])):
        banner = mesh(col, [(x - 0.35, -1.62, 4.1), (x + 0.35, -1.62, 4.1), (x + 0.35, -1.62, 2.4), (x, -1.62, 2.1), (x - 0.35, -1.62, 2.4)],
                      [(0, 1, 2, 3, 4)], mat, "Banner")
        banner.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.03
        beam(col, (x - 0.45, -1.62, 4.12), (x + 0.45, -1.62, 4.12), 0.05, m["gold"])
        sphere(col, (x, -1.64, 3.3), (0.13, 0.02, 0.13), m["gold"], 2)
    # shields along the side walls
    for y in (0.0, 1.4, 2.6):
        for sx in (-1, 1):
            cyl(col, (sx * (w / 2 + 0.05), y, 2.9), 0.32, 0.06, m["cloth_red"] if y != 1.4 else m["cloth_blue"], 24, (0.0, math.pi / 2, 0.0))
            torus(col, (sx * (w / 2 + 0.09), y, 2.9), 0.32, 0.03, m["gold"], (0.0, math.pi / 2, 0.0))
    # braziers
    for x in (-3.6, 3.6):
        cyl(col, (x, -2.6, 0.5), 0.12, 1.0, m["iron"], 12)
        cyl(col, (x, -2.6, 1.1), 0.4, 0.3, m["iron"], 20, radius2=0.25)
        for i in range(6):
            sphere(col, (x + rng.uniform(-0.18, 0.18), -2.6 + rng.uniform(-0.18, 0.18), 1.28), (0.1, 0.1, 0.08), m["fire"] if i % 2 else m["coal"], 1)
    return (8.0, 6.6)


def build_portal_gate(col, m):
    """Gatehouse arch in the north wall. Godot draws the portal swirl behind it."""
    # flanking towers
    for sx in (-1, 1):
        x = sx * 2.9
        cyl(col, (x, 0.0, 3.2), 1.3, 6.4, m["stone"], 28)
        for i in range(10):
            a = i / 10 * math.tau
            box(col, (x + math.cos(a) * 1.25, math.sin(a) * 1.25, 6.65), (0.42, 0.42, 0.5), m["stone"], 0.03, (0.0, 0.0, a))
        cyl(col, (x, 0.0, 6.5), 1.38, 0.2, m["stone_light"], 28)
        window(col, m, x, -1.31, 4.2, 0.35, 0.8, lit=True)
        # banners on the towers
        banner = mesh(col, [(x - 0.4, -1.33, 5.8), (x + 0.4, -1.33, 5.8), (x + 0.4, -1.33, 3.0), (x, -1.33, 2.6), (x - 0.4, -1.33, 3.0)],
                      [(0, 1, 2, 3, 4)], m["cloth_red"], "Tower banner")
        banner.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.03
        sphere(col, (x, -1.36, 4.6), (0.2, 0.02, 0.2), m["gold"], 2)
    # wall block above the arch
    box(col, (0.0, 0.0, 5.3), (4.6, 2.0, 2.4), m["stone"], 0.03)
    for i in range(5):
        box(col, (-1.8 + i * 0.9, -0.55, 6.75), (0.5, 0.6, 0.5), m["stone"], 0.03)
    # arch: voussoirs around a semicircle plus jambs
    radius = 1.55
    for i in range(13):
        a = math.pi * i / 12
        x, z = math.cos(a) * radius, 2.6 + math.sin(a) * radius
        box(col, (x, -1.0, z), (0.5, 0.5, 0.34), m["stone_light"], 0.03, (0.0, -a + math.pi / 2, 0.0))
        if i % 3 == 0:
            box(col, (x * 0.88, -1.27, 2.6 + math.sin(a) * radius * 0.88), (0.14, 0.04, 0.14), m["rune"], 0.0)
    for sx in (-1, 1):
        box(col, (sx * 1.8, -0.6, 1.3), (0.55, 1.6, 2.6), m["stone_light"], 0.03)
        for z in (0.5, 1.2, 1.9):
            box(col, (sx * 1.55, -1.42, z), (0.06, 0.04, 0.22), m["rune"], 0.0)
    # keystone and lanterns
    box(col, (0.0, -1.2, 4.2), (0.5, 0.25, 0.55), m["stone_light"], 0.03)
    sphere(col, (0.0, -1.34, 4.2), (0.12, 0.03, 0.12), m["rune"], 2)
    for sx in (-1, 1):
        beam(col, (sx * 1.9, -1.4, 3.1), (sx * 1.9, -1.9, 3.1), 0.06, m["iron"])
        lantern(col, m, (sx * 1.9, -1.9, 2.55), 0.4)
    # rune circle on the ground in front
    torus(col, (0.0, -2.4, 0.02), 1.4, 0.05, m["rune"])
    torus(col, (0.0, -2.4, 0.02), 1.05, 0.025, m["rune"])
    for i in range(8):
        a = i / 8 * math.tau
        box(col, (math.cos(a) * 1.22, -2.4 + math.sin(a) * 1.22, 0.02), (0.16, 0.06, 0.02), m["rune"], 0.0, (0.0, 0.0, a))
    return (8.8, 2.6)


def build_wall_segment(col, m):
    """4 m straight curtain wall with crenellations, seen from the inner courtyard."""
    box(col, (0.0, 0.0, 2.4), (4.0, 1.4, 4.8), m["stone"], 0.03)
    box(col, (0.0, -0.72, 0.3), (4.0, 0.2, 0.6), m["stone_light"], 0.02)
    for i in range(4):
        box(col, (-1.5 + i * 1.0, -0.45, 5.1), (0.55, 0.5, 0.6), m["stone"], 0.03)
    box(col, (0.0, -0.75, 2.9), (0.18, 0.08, 0.7), m["glass_dark"], 0.0)
    return (4.0, 1.4)


def build_wall_tower(col, m):
    cyl(col, (0.0, 0.0, 3.0), 1.2, 6.0, m["stone"], 28)
    cyl(col, (0.0, 0.0, 6.1), 1.35, 0.25, m["stone_light"], 28)
    cyl(col, (0.0, 0.0, 7.4), 1.45, 2.4, m["roof_slate"], 28, radius2=0.05)
    beam(col, (0.0, 0.0, 8.5), (0.0, 0.0, 9.6), 0.05, m["iron"])
    flag = mesh(col, [(0.0, 0.0, 9.55), (0.9, -0.1, 9.4), (0.0, 0.0, 9.1)], [(0, 1, 2)], m["cloth_red"], "Pennant")
    flag.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.02
    window(col, m, 0.0, -1.21, 3.6, 0.3, 0.7, lit=True)
    return (2.4, 2.4)


def build_quest_board(col, m):
    """Expedition board: notices, a map and a small roof."""
    for x in (-1.1, 1.1):
        beam(col, (x, 0.0, 0.0), (x, 0.0, 2.5), 0.16, m["timber"])
    box(col, (0.0, 0.0, 1.5), (2.1, 0.1, 1.4), m["planks"], 0.02)
    roof = mesh(col, [(-1.4, -0.5, 2.45), (1.4, -0.5, 2.45), (1.4, 0.4, 2.85), (-1.4, 0.4, 2.85)], [(0, 1, 2, 3)], m["roof_red"], "Board roof")
    roof.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.08
    # world map
    box(col, (-0.45, -0.07, 1.6), (0.9, 0.02, 0.7), m["paper"], 0.0, (0.0, 0.03, 0.0))
    for i in range(6):
        box(col, (-0.45 + rng.uniform(-0.3, 0.3), -0.085, 1.6 + rng.uniform(-0.22, 0.22)), (0.06, 0.01, 0.06), m["cloth_red"], 0.0)
    for i in range(6):
        x = 0.25 + (i % 3) * 0.28
        z = 1.85 - (i // 3) * 0.5 + rng.uniform(-0.05, 0.05)
        box(col, (x, -0.07, z), (0.24, 0.02, 0.32), m["paper"], 0.0, (0.0, rng.uniform(-0.15, 0.15), 0.0))
        sphere(col, (x, -0.09, z + 0.13), (0.025, 0.02, 0.025), m["cloth_red"], 1)
    lantern(col, m, (1.25, -0.35, 2.0), 0.36)
    crate(col, m, (-1.55, -0.2, 0.0), 0.55, 0.3)
    return (2.6, 0.7)


def build_hero_monument(col, m):
    """Statue of the first hunter on a stepped plinth - the hero-switch station."""
    for i, s in enumerate((2.6, 2.1, 1.6)):
        box(col, (0.0, 0.0, 0.15 + i * 0.3), (s, s, 0.3), m["stone_light"], 0.03)
    box(col, (0.0, 0.0, 1.35), (1.1, 1.1, 1.0), m["stone_light"], 0.03)
    box(col, (0.0, -0.56, 1.35), (0.7, 0.03, 0.3), m["gold"], 0.005)
    # statue: legs, torso, cloak, head, raised sword
    for sx in (-0.18, 0.18):
        cyl(col, (sx, 0.0, 2.25), 0.12, 0.8, m["statue"], 14, radius2=0.1)
    sphere(col, (0.0, 0.0, 2.95), (0.34, 0.24, 0.45), m["statue"], 3)
    sphere(col, (0.0, 0.0, 3.55), (0.17, 0.17, 0.2), m["statue"], 3)
    cyl(col, (0.0, 0.0, 3.75), 0.2, 0.14, m["statue"], 16, radius2=0.08)
    cloak = mesh(col, [(-0.4, 0.2, 3.3), (0.4, 0.2, 3.3), (0.55, 0.45, 1.9), (-0.55, 0.45, 1.9)], [(0, 1, 2, 3)], m["statue"], "Cloak")
    cloak.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.06
    beam(col, (0.32, 0.0, 3.2), (0.55, -0.05, 3.85), 0.11, m["statue"])
    box(col, (0.62, -0.05, 4.5), (0.07, 0.04, 1.3), m["steel"], 0.005)
    box(col, (0.6, -0.05, 3.88), (0.34, 0.06, 0.06), m["gold"], 0.005)
    beam(col, (-0.32, 0.0, 3.2), (-0.45, -0.1, 2.65), 0.11, m["statue"])
    cyl(col, (-0.55, -0.2, 2.6), 0.3, 0.06, m["statue"], 20, (math.pi / 2 - 0.2, 0.0, 0.3))
    # wreaths and candles
    for x in (-0.95, 0.95):
        torus(col, (x, -0.95, 0.65), 0.18, 0.05, m["leaves"], (math.pi / 2, 0.0, 0.0))
        cyl(col, (x, -1.1, 0.7), 0.05, 0.25, m["cloth_cream"], 10)
        sphere(col, (x, -1.1, 0.86), (0.03, 0.03, 0.06), m["fire"], 1)
    flowerbed(col, m, 0.0, -1.6, 2.4, 0.5, 14)
    return (2.6, 3.0)


def build_chest(col, m):
    """Treasure chest for the hero's loot (Truhe)."""
    box(col, (0.0, 0.0, 0.35), (1.3, 0.8, 0.7), m["planks"], 0.03)
    lid = cyl(col, (0.0, 0.0, 0.7), 0.4, 1.3, m["planks"], 24, (0.0, math.pi / 2, 0.0))
    lid.scale = (1.0, 1.0, 1.0)
    box(col, (0.0, 0.0, 0.7), (1.3, 0.8, 0.01), m["planks"], 0.0)
    for x in (-0.5, 0.0, 0.5):
        box(col, (x, 0.0, 0.36), (0.09, 0.84, 0.72), m["iron"], 0.008)
        torus(col, (x, 0.0, 0.7), 0.41, 0.03, m["iron"], (0.0, math.pi / 2, 0.0))
    box(col, (0.0, -0.42, 0.62), (0.24, 0.05, 0.3), m["gold"], 0.01)
    sphere(col, (0.0, -0.45, 0.6), (0.05, 0.02, 0.05), m["potion_red"], 1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(col, (sx * 0.63, sy * 0.38, 0.35), (0.08, 0.08, 0.72), m["gold"], 0.008)
    for i in range(7):
        sphere(col, (rng.uniform(-0.8, 0.8), -0.6 + rng.uniform(-0.15, 0.1), 0.03), (0.06, 0.06, 0.02), m["gold"], 1)
    return (1.4, 0.9)


def build_well(col, m):
    cyl(col, (0.0, 0.0, 0.45), 0.95, 0.9, m["stone"], 32)
    cyl(col, (0.0, 0.0, 0.88), 0.75, 0.05, m["water"], 32)
    torus(col, (0.0, 0.0, 0.92), 0.92, 0.1, m["stone_light"])
    for sx in (-1, 1):
        beam(col, (sx * 0.85, 0.0, 0.9), (sx * 0.85, 0.0, 2.5), 0.14, m["timber"])
    beam(col, (-1.0, 0.0, 2.15), (1.0, 0.0, 2.15), 0.1, m["timber"])
    cyl(col, (0.0, 0.0, 1.4), 0.008, 1.5, m["sack"], 6)
    cyl(col, (0.0, 0.0, 1.0), 0.16, 0.25, m["planks"], 12, radius2=0.13)
    roof = mesh(col, [(-1.2, -0.75, 2.4), (1.2, -0.75, 2.4), (1.2, 0.0, 3.0), (-1.2, 0.0, 3.0)], [(0, 1, 2, 3)], m["roof_red"], "Well roof A")
    roof.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.07
    roof = mesh(col, [(-1.2, 0.75, 2.4), (1.2, 0.75, 2.4), (1.2, 0.0, 3.0), (-1.2, 0.0, 3.0)], [(0, 1, 2, 3)], m["roof_red"], "Well roof B")
    roof.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.07
    flowerbed(col, m, -1.45, -0.3, 0.5, 1.0, 8)
    return (2.0, 2.0)


def build_campfire(col, m):
    """Stone fire ring with logs; Godot adds flames, sparks and light."""
    for i in range(12):
        a = i / 12 * math.tau
        sphere(col, (math.cos(a) * 0.75, math.sin(a) * 0.75, 0.12), (0.2, 0.16, 0.14), m["rock"], 1)
    for i in range(5):
        a = i / 5 * math.tau + 0.3
        log = cyl(col, (math.cos(a) * 0.25, math.sin(a) * 0.25, 0.22), 0.08, 0.8, m["bark"], 10)
        log.rotation_euler = (math.radians(70), 0.0, a + math.pi / 2)
    for i in range(10):
        sphere(col, (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0.08), (0.08, 0.08, 0.04), m["coal"], 1)
    # log seats around
    for a in (math.radians(200), math.radians(340)):
        seat = cyl(col, (math.cos(a) * 1.7, math.sin(a) * 1.7, 0.2), 0.2, 1.3, m["bark"], 14)
        seat.rotation_euler = (0.0, math.pi / 2, a + math.pi / 2)
    cyl(col, (0.0, 1.7, 0.25), 0.28, 0.5, m["bark"], 14)
    return (1.8, 1.8)


# ------------------------------------------------------------------- props ---

def build_prop_barrels(col, m):
    barrel(col, m, (-0.35, 0.0, 0.0), 1.0)
    barrel(col, m, (0.4, 0.15, 0.0), 1.0)
    barrel(col, m, (0.05, -0.5, 0.0), 0.9)
    return (1.6, 1.3)


def build_prop_crates(col, m):
    crate(col, m, (-0.4, 0.0, 0.0), 0.8, 0.1)
    crate(col, m, (0.45, 0.1, 0.0), 0.75, -0.15)
    crate(col, m, (0.0, 0.05, 0.8), 0.7, 0.35)
    sack(col, m, (0.2, -0.65, 0.0), 0.9)
    return (1.8, 1.4)


def build_prop_cart(col, m):
    box(col, (0.0, 0.0, 0.85), (2.4, 1.3, 0.12), m["planks"], 0.02)
    for s in (-1, 1):
        box(col, (0.0, s * 0.65, 1.1), (2.4, 0.06, 0.5), m["planks"], 0.01)
        box(col, (s * 1.2, 0.0, 1.1), (0.06, 1.3, 0.5), m["planks"], 0.01)
        cyl(col, (0.2, s * 0.72, 0.55), 0.55, 0.1, m["timber"], 24, (math.pi / 2, 0.0, 0.0))
        torus(col, (0.2, s * 0.78, 0.55), 0.55, 0.03, m["iron"], (math.pi / 2, 0.0, 0.0))
        for k in range(6):
            a = k / 6 * math.pi
            beam(col, (0.2 + math.cos(a) * 0.5, s * 0.77, 0.55 + math.sin(a) * 0.5),
                 (0.2 - math.cos(a) * 0.5, s * 0.77, 0.55 - math.sin(a) * 0.5), 0.04, m["timber"])
    beam(col, (-1.2, 0.3, 0.85), (-2.4, 0.3, 0.3), 0.08, m["timber"])
    beam(col, (-1.2, -0.3, 0.85), (-2.4, -0.3, 0.3), 0.08, m["timber"])
    sphere(col, (0.2, 0.0, 1.35), (0.95, 0.5, 0.45), m["hay"], 2)
    sack(col, m, (0.8, 0.2, 0.9), 0.8)
    return (3.6, 1.6)


def build_prop_lamppost(col, m):
    cyl(col, (0.0, 0.0, 0.15), 0.22, 0.3, m["stone"], 16)
    cyl(col, (0.0, 0.0, 1.5), 0.07, 2.6, m["iron"], 12)
    beam(col, (0.0, 0.0, 2.75), (0.0, -0.45, 2.75), 0.05, m["iron"])
    lantern(col, m, (0.0, -0.45, 2.25), 0.44)
    return (0.5, 0.5)


def build_prop_banner(col, m):
    cyl(col, (0.0, 0.0, 0.12), 0.25, 0.24, m["stone"], 16)
    cyl(col, (0.0, 0.0, 2.0), 0.06, 3.8, m["timber"], 10)
    beam(col, (-0.55, 0.0, 3.7), (0.55, 0.0, 3.7), 0.06, m["timber"])
    banner = mesh(col, [(-0.5, -0.03, 3.68), (0.5, -0.03, 3.68), (0.5, -0.03, 1.9), (0.0, -0.03, 1.55), (-0.5, -0.03, 1.9)],
                  [(0, 1, 2, 3, 4)], m["cloth_red"], "Banner")
    banner.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.03
    sphere(col, (0.0, -0.06, 2.9), (0.22, 0.02, 0.22), m["gold"], 2)
    sphere(col, (0.0, 0.0, 3.95), (0.08, 0.08, 0.08), m["gold"], 1)
    return (0.6, 0.6)


def build_prop_fence(col, m):
    for i in range(4):
        x = -1.5 + i
        beam(col, (x, 0.0, 0.0), (x, 0.0, 1.05), 0.12, m["timber"])
        sphere(col, (x, 0.0, 1.08), (0.07, 0.07, 0.05), m["timber"], 1)
    for z in (0.4, 0.85):
        beam(col, (-1.6, 0.0, z), (1.6, 0.0, z), 0.08, m["planks"])
    return (3.2, 0.3)


def build_prop_fence_side(col, m):
    for i in range(4):
        y = -1.5 + i
        beam(col, (0.0, y, 0.0), (0.0, y, 1.05), 0.12, m["timber"])
        sphere(col, (0.0, y, 1.08), (0.07, 0.07, 0.05), m["timber"], 1)
    for z in (0.4, 0.85):
        beam(col, (0.0, -1.6, z), (0.0, 1.6, z), 0.08, m["planks"])
    return (0.3, 3.2)


def build_prop_tree(col, m):
    trunk = [(0.0, 0.0, 0.0), (0.05, 0.0, 1.2), (-0.05, 0.05, 2.2)]
    for i in range(len(trunk) - 1):
        cyl(col, ((trunk[i][0] + trunk[i + 1][0]) / 2, (trunk[i][1] + trunk[i + 1][1]) / 2, (trunk[i][2] + trunk[i + 1][2]) / 2),
            0.26 - i * 0.06, 1.2, m["bark"], 12, radius2=0.2 - i * 0.06)
    for a, r in ((0.3, 0.9), (2.4, 0.8), (4.3, 0.85)):
        beam(col, (0.0, 0.0, 1.9), (math.cos(a) * r, math.sin(a) * r, 2.7), 0.1, m["bark"])
    for i in range(9):
        a = i / 9 * math.tau
        r = rng.uniform(0.6, 1.1)
        sphere(col, (math.cos(a) * r, math.sin(a) * r, rng.uniform(2.6, 3.4)), (rng.uniform(0.7, 0.95),) * 2 + (rng.uniform(0.6, 0.8),),
               m["leaves"], 2)
    sphere(col, (0.0, 0.0, 3.6), (1.0, 1.0, 0.8), m["leaves"], 2)
    for i in range(3):
        sphere(col, (rng.uniform(-0.5, 0.5), -0.3, 0.1), (0.3, 0.3, 0.18), m["leaves"], 1)
    return (1.0, 1.0)


def build_prop_pine(col, m):
    cyl(col, (0.0, 0.0, 0.6), 0.2, 1.2, m["bark"], 12, radius2=0.15)
    for i, (r, z) in enumerate(((1.5, 1.4), (1.25, 2.3), (1.0, 3.1), (0.7, 3.8), (0.4, 4.4))):
        cone = cyl(col, (0.0, 0.0, z), r, 1.3, m["leaves_dark"], 14, radius2=0.05)
        cone.rotation_euler.z = i * 0.4
    return (1.0, 1.0)


def build_prop_bush(col, m):
    for i in range(6):
        a = i / 6 * math.tau
        sphere(col, (math.cos(a) * 0.4, math.sin(a) * 0.3, 0.45), (0.5, 0.45, 0.42), m["leaves"], 2)
    sphere(col, (0.0, 0.0, 0.7), (0.55, 0.5, 0.45), m["leaves"], 2)
    for i in range(8):
        a = rng.uniform(0, math.tau)
        sphere(col, (math.cos(a) * 0.6, math.sin(a) * 0.45 - 0.2, rng.uniform(0.4, 0.95)), (0.06, 0.06, 0.06), m["flower_yellow"], 1)
    return (1.6, 1.2)


def build_prop_haybale(col, m):
    for i, (x, y, z) in enumerate(((-0.55, 0.0, 0.0), (0.55, 0.1, 0.0), (0.0, 0.05, 0.75))):
        b = box(col, (x, y, z + 0.38), (1.05, 0.75, 0.75), m["hay"], 0.12)
        for bx in (-0.25, 0.25):
            box(col, (x + bx, y - 0.39, z + 0.38), (0.04, 0.02, 0.77), m["sack"], 0.0)
    return (2.2, 0.9)


def build_prop_bench(col, m):
    box(col, (0.0, 0.0, 0.45), (2.0, 0.45, 0.08), m["planks"], 0.015)
    box(col, (0.0, 0.2, 0.8), (2.0, 0.06, 0.4), m["planks"], 0.015, (0.25, 0.0, 0.0))
    for sx in (-0.85, 0.85):
        box(col, (sx, 0.0, 0.22), (0.1, 0.45, 0.45), m["iron"], 0.01)
    return (2.0, 0.5)


def build_prop_weapon_rack(col, m):
    for px in (-0.8, 0.8):
        beam(col, (px, 0.0, 0.0), (px, 0.0, 1.6), 0.12, m["timber"])
    for z in (0.35, 1.4):
        beam(col, (-0.8, 0.0, z), (0.8, 0.0, z), 0.09, m["timber"])
    for i in range(4):
        x = -0.55 + i * 0.37
        cyl(col, (x, -0.06, 0.95), 0.025, 1.6, m["timber"], 8, (0.08 * (i - 1.5), 0.0, 0.0))
        if i % 2:
            cyl(col, (x, -0.06, 1.75), 0.06, 0.28, m["steel"], 4, radius2=0.0)
        else:
            box(col, (x + 0.08, -0.06, 1.6), (0.18, 0.02, 0.26), m["steel"], 0.004)
    cyl(col, (1.15, -0.1, 0.45), 0.4, 0.06, m["cloth_blue"], 24, (math.pi / 2, 0.0, 0.0))
    torus(col, (1.15, -0.14, 0.45), 0.4, 0.03, m["iron"], (math.pi / 2, 0.0, 0.0))
    return (2.2, 0.4)


def build_prop_rocks(col, m):
    for i in range(5):
        sphere(col, (rng.uniform(-0.6, 0.6), rng.uniform(-0.3, 0.3), 0.15), (rng.uniform(0.25, 0.45), rng.uniform(0.2, 0.35), rng.uniform(0.15, 0.32)), m["rock"], 1)
    for i in range(4):
        sphere(col, (rng.uniform(-0.8, 0.8), rng.uniform(-0.45, 0.2), 0.08), (0.2, 0.2, 0.12), m["leaves"], 1)
    return (1.6, 0.9)


def build_wall_side(col, m):
    """The same curtain wall turned 90 degrees, for the west and east edges."""
    box(col, (0.0, 0.0, 2.4), (1.4, 4.0, 4.8), m["stone"], 0.03)
    for i in range(4):
        box(col, (0.45, -1.5 + i * 1.0, 5.1), (0.5, 0.55, 0.6), m["stone"], 0.03)
    return (1.4, 4.0)


def villager(col, m, body_mat, apron_mat=None, hat=None, beard=False, skin=(0.86, 0.66, 0.52), hair=(0.25, 0.15, 0.08)):
    """Stylised townsperson about 1.8 m tall, facing the camera (-Y)."""
    skin_mat = material("Skin", skin, roughness=0.55)
    hair_mat = material("Hair", hair, roughness=0.7)
    for sx in (-0.13, 0.13):
        cyl(col, (sx, 0.0, 0.42), 0.09, 0.84, m["timber"], 12, radius2=0.08)
        box(col, (sx, -0.04, 0.05), (0.16, 0.28, 0.1), m["timber"], 0.03)
    torso = cyl(col, (0.0, 0.0, 1.15), 0.27, 0.75, body_mat, 20, radius2=0.22)
    torso.scale = (1.0, 0.75, 1.0)
    sphere(col, (0.0, 0.0, 0.86), (0.3, 0.22, 0.16), body_mat, 2)
    if apron_mat is not None:
        box(col, (0.0, -0.21, 0.95), (0.4, 0.03, 0.75), apron_mat, 0.02)
    box(col, (0.0, 0.0, 0.86), (0.5, 0.36, 0.07), m["timber"], 0.02)
    box(col, (0.0, -0.19, 0.86), (0.09, 0.02, 0.08), m["gold"], 0.005)
    for sx in (-1, 1):
        beam(col, (sx * 0.3, 0.0, 1.45), (sx * 0.38, -0.08, 0.98), 0.13, body_mat)
        sphere(col, (sx * 0.39, -0.1, 0.92), (0.07, 0.07, 0.08), skin_mat, 2)
    sphere(col, (0.0, 0.0, 1.62), (0.14, 0.12, 0.08), skin_mat, 2)
    sphere(col, (0.0, 0.0, 1.78), (0.17, 0.16, 0.19), skin_mat, 3)
    sphere(col, (0.0, 0.03, 1.86), (0.18, 0.16, 0.14), hair_mat, 3)
    for sx in (-0.06, 0.06):
        sphere(col, (sx, -0.155, 1.8), (0.022, 0.01, 0.025), m["iron"], 1)
    if beard:
        sphere(col, (0.0, -0.11, 1.68), (0.13, 0.07, 0.13), hair_mat, 2)
    if hat == "cap":
        cyl(col, (0.0, 0.0, 1.95), 0.18, 0.12, m["cloth_red"], 16, radius2=0.15)
    elif hat == "turban":
        sphere(col, (0.0, 0.0, 1.97), (0.21, 0.2, 0.12), m["cloth_cream"], 2)
        sphere(col, (0.0, -0.18, 1.98), (0.04, 0.02, 0.04), m["potion_blue"], 1)
    elif hat == "hood":
        sphere(col, (0.0, 0.04, 1.86), (0.21, 0.2, 0.22), body_mat, 2)
    return skin_mat


def build_npc_smith(col, m):
    villager(col, m, material("Smith shirt", (0.45, 0.38, 0.3), roughness=0.9), m["sack"], None, False,
             hair=(0.55, 0.25, 0.1))
    beam(col, (0.39, -0.12, 0.92), (0.45, -0.2, 0.55), 0.04, m["timber"])
    box(col, (0.45, -0.22, 0.52), (0.18, 0.1, 0.1), m["iron"], 0.01)
    return (0.6, 0.4)


def build_npc_merchant(col, m):
    villager(col, m, m["cloth_blue"], m["cloth_cream"], "turban", False, skin=(0.62, 0.43, 0.3), hair=(0.08, 0.05, 0.04))
    box(col, (-0.42, -0.2, 1.0), (0.24, 0.16, 0.2), m["timber"], 0.02)
    sphere(col, (-0.42, -0.29, 1.08), (0.05, 0.02, 0.05), m["gold"], 1)
    return (0.6, 0.4)


def build_npc_innkeeper(col, m):
    villager(col, m, material("Innkeeper vest", (0.42, 0.16, 0.1), roughness=0.85), m["cloth_cream"], None, True,
             hair=(0.4, 0.3, 0.22))
    cyl(col, (0.4, -0.16, 1.02), 0.08, 0.2, m["planks"], 12)
    cyl(col, (0.4, -0.16, 1.13), 0.07, 0.03, m["cloth_cream"], 12)
    return (0.6, 0.4)


def build_npc_quartermaster(col, m):
    villager(col, m, m["cloth_green"], m["sack"], "cap", False, hair=(0.3, 0.2, 0.12))
    box(col, (-0.38, -0.2, 1.05), (0.26, 0.04, 0.34), m["planks"], 0.01, (0.3, 0.0, 0.0))
    box(col, (-0.38, -0.23, 1.06), (0.2, 0.01, 0.26), m["paper"], 0.0, (0.3, 0.0, 0.0))
    return (0.6, 0.4)


def build_npc_curator(col, m):
    villager(col, m, material("Curator robe", (0.32, 0.12, 0.38), roughness=0.85), None, "hood", True,
             hair=(0.85, 0.85, 0.82))
    box(col, (0.38, -0.2, 1.02), (0.28, 0.2, 0.08), m["cloth_red"], 0.02, (0.4, 0.0, 0.0))
    box(col, (0.38, -0.21, 1.02), (0.24, 0.17, 0.085), m["paper"], 0.0, (0.4, 0.0, 0.0))
    return (0.6, 0.4)


ASSETS = [
    ("wall_side", build_wall_side),
    ("npc_smith", build_npc_smith),
    ("npc_merchant", build_npc_merchant),
    ("npc_innkeeper", build_npc_innkeeper),
    ("npc_quartermaster", build_npc_quartermaster),
    ("npc_curator", build_npc_curator),
    ("smithy", build_smithy),
    ("storehouse", build_storehouse),
    ("merchant", build_merchant),
    ("tavern", build_tavern),
    ("trophy_hall", build_trophy_hall),
    ("portal_gate", build_portal_gate),
    ("wall_segment", build_wall_segment),
    ("wall_tower", build_wall_tower),
    ("quest_board", build_quest_board),
    ("hero_monument", build_hero_monument),
    ("chest", build_chest),
    ("well", build_well),
    ("campfire", build_campfire),
    ("prop_barrels", build_prop_barrels),
    ("prop_crates", build_prop_crates),
    ("prop_cart", build_prop_cart),
    ("prop_lamppost", build_prop_lamppost),
    ("prop_banner", build_prop_banner),
    ("prop_fence", build_prop_fence),
    ("prop_fence_side", build_prop_fence_side),
    ("prop_tree", build_prop_tree),
    ("prop_pine", build_prop_pine),
    ("prop_bush", build_prop_bush),
    ("prop_haybale", build_prop_haybale),
    ("prop_bench", build_prop_bench),
    ("prop_weapon_rack", build_prop_weapon_rack),
    ("prop_rocks", build_prop_rocks),
]


# -------------------------------------------------------------- scene/render --

def enable_gpu(scene):
    scene.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        for backend in ("OPTIX", "CUDA", "HIP", "ONEAPI"):
            try:
                prefs.compute_device_type = backend
            except TypeError:
                continue
            prefs.get_devices()
            gpus = [d for d in prefs.devices if d.type == backend]
            if gpus:
                for d in prefs.devices:
                    d.use = d.type == backend
                scene.cycles.device = "GPU"
                print(f"HUB_RENDER_DEVICE: {backend} {[d.name for d in gpus]}")
                return
    except Exception as exc:  # pragma: no cover - depends on the machine
        print(f"HUB_RENDER_DEVICE: CPU fallback ({exc})")
    scene.cycles.device = "CPU"


def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    enable_gpu(scene)
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Punchy"
    scene.view_settings.exposure = -0.6
    world = bpy.data.worlds.new("Hub daylight")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.55, 0.64, 0.82, 1.0)
    bg.inputs[1].default_value = 0.45
    scene.world = world

    studio = bpy.data.collections.new("Studio")
    scene.collection.children.link(studio)
    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 3.6
    sun_data.angle = math.radians(4.0)
    sun_data.color = (1.0, 0.93, 0.82)
    sun = bpy.data.objects.new("Sun", sun_data)
    studio.objects.link(sun)
    sun.rotation_euler = SUN_DIR.to_track_quat("Z", "Y").to_euler()

    bpy.ops.mesh.primitive_plane_add(size=80.0, location=(0.0, 0.0, 0.0))
    catcher = bpy.context.object
    catcher.name = "Shadow catcher"
    catcher.is_shadow_catcher = True
    link_to(catcher, studio)

    cam_data = bpy.data.cameras.new("Hub camera")
    cam_data.type = "ORTHO"
    cam_data.clip_end = 200.0
    cam = bpy.data.objects.new("Hub camera", cam_data)
    studio.objects.link(cam)
    cam.rotation_euler = Euler((CAM_PITCH, 0.0, 0.0))
    scene.camera = cam
    return scene, studio, cam


def frame_collection(scene, cam, col):
    """Fit the camera to the asset and its sun shadow at a fixed pixel density."""
    rot = cam.rotation_euler.to_matrix()
    inv = rot.transposed()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    xs, ys = [], []
    for obj in col.all_objects:
        if obj.type not in {"MESH", "CURVE"}:
            continue
        ev = obj.evaluated_get(depsgraph)
        for corner in ev.bound_box:
            p = ev.matrix_world @ Vector(corner)
            shadow = Vector((p.x - SUN_DIR.x * p.z / SUN_DIR.z, p.y - SUN_DIR.y * p.z / SUN_DIR.z, 0.0))
            for q in (p, shadow):
                c = inv @ q
                xs.append(c.x)
                ys.append(c.y)
    pad = 0.2
    x0, x1 = min(xs) - pad, max(xs) + pad
    y0, y1 = min(ys) - pad, max(ys) + pad
    w, h = x1 - x0, y1 - y0
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    scene.render.resolution_x = max(8, math.ceil(w * PPM))
    scene.render.resolution_y = max(8, math.ceil(h * PPM))
    cam.data.ortho_scale = max(scene.render.resolution_x, scene.render.resolution_y) / PPM
    cam.location = rot @ Vector((cx, cy, 80.0))
    # pixel position of the asset's ground origin (0, 0, 0)
    anchor_x = scene.render.resolution_x / 2 - cx * PPM
    anchor_y = scene.render.resolution_y / 2 + cy * PPM
    return scene.render.resolution_x, scene.render.resolution_y, anchor_x, anchor_y


def main():
    scene, studio, cam = setup_scene()
    mats = build_materials()
    manifest_path = os.path.join(OUT_DIR, "hub_manifest.json")
    manifest = {}
    if os.path.exists(manifest_path):
        with open(manifest_path, "r", encoding="utf-8") as f:
            manifest = json.load(f).get("assets", {})
    built = []
    for name, builder in ASSETS:
        if ONLY and name not in ONLY:
            continue
        col = bpy.data.collections.new(name)
        scene.collection.children.link(col)
        footprint = builder(col, mats)
        built.append((name, col, footprint))
    for name, col, footprint in built:
        for child in scene.collection.children:
            child.hide_render = child not in (studio, col)
        w, h, ax, ay = frame_collection(scene, cam, col)
        scene.render.filepath = os.path.join(OUT_DIR, name + ".png")
        bpy.ops.render.render(write_still=True)
        manifest[name] = {"size": [w, h], "anchor": [round(ax, 1), round(ay, 1)], "footprint_m": list(footprint)}
        print(f"HUB_RENDERED: {name} {w}x{h}")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump({
            "ppm": PPM,
            "camera_pitch_deg": math.degrees(CAM_PITCH),
            "ground_depth_factor": round(math.cos(CAM_PITCH), 4),
            "height_factor": round(math.sin(CAM_PITCH), 4),
            "assets": manifest,
        }, f, indent=2, sort_keys=True)
    for child in scene.collection.children:
        child.hide_render = False
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"HUB_MANIFEST: {manifest_path}")


if __name__ == "__main__":
    main()
