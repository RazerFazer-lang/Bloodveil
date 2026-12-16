"""Build the four main heroes (Krieger, Priester, Bogenschütze, Schurke) as rigged,
animated 3D models for Godot.

All heroes share one skeleton and one set of animations, so code in Godot can
play the same clip names on every hero. Body and armour parts are rigid pieces
that each follow exactly one bone (like plate armour or an action figure):
no weight painting, no stretching artefacts. Weapons are parented to the hand
bones; Godot imports them as BoneAttachment3D nodes and can swap them.

Blender: Z up, heroes face -Y (Godot: +Z after export), feet at z = 0.

Output: assets/models/heroes/<hero_id>.glb   (blood_knight, crimson_cleric,
        woodland_archer, shadow_assassin)

Run:
  blender --background --factory-startup --python blender/generate_heroes_3d.py
  blender --background --factory-startup --python blender/generate_heroes_3d.py -- --only=blood_knight
"""

import math
import os
import sys

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "models", "heroes")
BLEND_PATH = os.path.join(ROOT, "blender", "bloodveil_heroes_3d.blend")
FPS = 30

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = set()
for _arg in ARGS:
    if _arg.startswith("--only="):
        ONLY = set(filter(None, _arg.split("=", 1)[1].split(",")))


# ---------------------------------------------------------------- skeleton --

# name: (head, tail, parent)
BONES = {
    "root": ((0, 0, 0), (0, 0.25, 0), None),
    "hips": ((0, 0, 0.98), (0, 0, 1.1), "root"),
    "spine": ((0, 0, 1.1), (0, 0, 1.27), "hips"),
    "chest": ((0, 0, 1.27), (0, 0, 1.5), "spine"),
    "neck": ((0, 0, 1.5), (0, 0, 1.6), "chest"),
    "head": ((0, 0, 1.6), (0, 0, 1.86), "neck"),
}
for side, sx in (("L", 1), ("R", -1)):
    BONES.update({
        f"shoulder.{side}": ((0.06 * sx, 0, 1.45), (0.19 * sx, 0, 1.45), "chest"),
        f"upper_arm.{side}": ((0.2 * sx, 0, 1.45), (0.25 * sx, 0.01, 1.17), f"shoulder.{side}"),
        f"forearm.{side}": ((0.25 * sx, 0.01, 1.17), (0.28 * sx, -0.02, 0.92), f"upper_arm.{side}"),
        f"hand.{side}": ((0.28 * sx, -0.02, 0.92), (0.29 * sx, -0.03, 0.81), f"forearm.{side}"),
        f"thigh.{side}": ((0.1 * sx, 0, 0.98), (0.11 * sx, -0.01, 0.53), "hips"),
        f"shin.{side}": ((0.11 * sx, -0.01, 0.53), (0.11 * sx, 0.02, 0.1), f"thigh.{side}"),
        f"foot.{side}": ((0.11 * sx, 0.02, 0.1), (0.11 * sx, -0.13, 0.03), f"shin.{side}"),
    })


def build_armature(name):
    data = bpy.data.armatures.new(name + "_rig")
    arm = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for bone_name, (head, tail, parent) in BONES.items():
        eb = data.edit_bones.new(bone_name)
        eb.head = head
        eb.tail = tail
        eb.roll = 0.0
        if parent:
            eb.parent = data.edit_bones[parent]
            eb.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return arm


# --------------------------------------------------------------- materials --

def mat(name, color, metallic=0.0, roughness=0.6, emission=None, strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return m


def materials():
    return {
        "steel": mat("Hero steel", (0.56, 0.56, 0.58), 0.9, 0.42),
        "steel_dark": mat("Hero blackened steel", (0.16, 0.16, 0.18), 0.88, 0.4),
        "chain": mat("Hero chainmail", (0.34, 0.34, 0.36), 0.85, 0.55),
        "gold": mat("Hero gold trim", (0.83, 0.6, 0.24), 0.95, 0.28),
        "leather": mat("Hero leather", (0.3, 0.18, 0.1), 0.0, 0.7),
        "leather_dark": mat("Hero dark leather", (0.12, 0.08, 0.06), 0.0, 0.65),
        "crimson": mat("Hero crimson cloth", (0.5, 0.05, 0.07), 0.0, 0.85),
        "white": mat("Hero white linen", (0.86, 0.83, 0.76), 0.0, 0.9),
        "cream": mat("Hero cream wool", (0.72, 0.64, 0.5), 0.0, 0.9),
        "green": mat("Hero forest cloth", (0.14, 0.26, 0.12), 0.0, 0.88),
        "green_dark": mat("Hero moss cloth", (0.08, 0.15, 0.08), 0.0, 0.88),
        "black": mat("Hero black cloth", (0.05, 0.05, 0.06), 0.0, 0.8),
        "purple": mat("Hero night violet", (0.18, 0.08, 0.24), 0.0, 0.8),
        "skin": mat("Hero skin", (0.78, 0.56, 0.44), 0.0, 0.55),
        "hair": mat("Hero dark hair", (0.12, 0.08, 0.05), 0.0, 0.6),
        "wood": mat("Hero yew wood", (0.36, 0.2, 0.1), 0.0, 0.55),
        "visor": mat("Hero visor shadow", (0.01, 0.01, 0.012), 0.2, 0.5),
        "shade": mat("Hero face shade", (0.09, 0.065, 0.055), 0.0, 0.8),
        "eye_glow": mat("Hero eye glow", (1.0, 0.75, 0.4), 0.0, 0.4, (1.0, 0.7, 0.35), 3.0),
        "holy": mat("Hero holy light", (1.0, 0.9, 0.55), 0.0, 0.3, (1.0, 0.85, 0.45), 6.0),
        "blood_glow": mat("Hero blood edge", (0.8, 0.05, 0.08), 0.3, 0.2, (1.0, 0.06, 0.1), 3.0),
        "string": mat("Hero bowstring", (0.85, 0.82, 0.7), 0.0, 0.5),
    }


# ------------------------------------------------------------------ shapes --

class Builder:
    """Collects rigid parts per bone, then joins them into one skinned mesh."""

    def __init__(self, name, arm):
        self.name = name
        self.arm = arm
        self.parts = []      # (object, bone)
        self.props = []      # (object, bone): weapons, kept as separate meshes

    def _finish(self, obj, bone, bevel=0.0, smooth=True, prop=False):
        if bevel > 0.0:
            mod = obj.modifiers.new("Bevel", "BEVEL")
            mod.width = bevel
            mod.segments = 2
            mod.limit_method = "ANGLE"
        if smooth:
            for poly in obj.data.polygons:
                poly.use_smooth = True
        (self.props if prop else self.parts).append((obj, bone))
        return obj

    def _new(self, op, mat_, loc, rot, scale, **kw):
        op(location=loc, rotation=rot, **kw)
        obj = bpy.context.object
        obj.scale = scale
        obj.data.materials.append(mat_)
        return obj

    def box(self, bone, loc, size, m, rot=(0, 0, 0), bevel=0.012, prop=False):
        obj = self._new(bpy.ops.mesh.primitive_cube_add, m, loc, rot, (size[0] / 2, size[1] / 2, size[2] / 2), size=1.0)
        obj.scale = (size[0], size[1], size[2])
        return self._finish(obj, bone, bevel, smooth=False, prop=prop)

    def cyl(self, bone, loc, r, depth, m, rot=(0, 0, 0), r2=None, verts=20, bevel=0.0, prop=False):
        if r2 is None:
            bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
        else:
            bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth, location=loc, rotation=rot)
        obj = bpy.context.object
        obj.data.materials.append(m)
        return self._finish(obj, bone, bevel, prop=prop)

    def sphere(self, bone, loc, scale, m, rot=(0, 0, 0), segs=24, prop=False):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=segs // 2, radius=1.0, location=loc, rotation=rot)
        obj = bpy.context.object
        obj.scale = scale
        obj.data.materials.append(m)
        return self._finish(obj, bone, prop=prop)

    def torus(self, bone, loc, major, minor, m, rot=(0, 0, 0), scale=(1, 1, 1), prop=False):
        bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=28, minor_segments=10, location=loc, rotation=rot)
        obj = bpy.context.object
        obj.scale = scale
        obj.data.materials.append(m)
        return self._finish(obj, bone, prop=prop)

    def mesh(self, bone, verts, faces, m, thickness=0.0, smooth=False, prop=False):
        me = bpy.data.meshes.new("part")
        me.from_pydata(verts, [], faces)
        me.update()
        obj = bpy.data.objects.new("part", me)
        bpy.context.scene.collection.objects.link(obj)
        obj.data.materials.append(m)
        if thickness:
            sol = obj.modifiers.new("Thickness", "SOLIDIFY")
            sol.thickness = thickness
            sol.offset = 0.0
        return self._finish(obj, bone, smooth=smooth, prop=prop)

    def lathe(self, bone, center_xy, profile, m, segs=28, scale=(1.0, 1.0, 1.0)):
        """Surface of revolution around a vertical axis: profile = [(radius, z), ...]."""
        cx, cy = center_xy
        verts, faces = [], []
        for r, z in profile:
            for i in range(segs):
                a = i / segs * math.tau
                verts.append((cx + math.cos(a) * r * scale[0], cy + math.sin(a) * r * scale[1], z))
        for k in range(len(profile) - 1):
            for i in range(segs):
                a0, a1 = k * segs + i, k * segs + (i + 1) % segs
                faces.append((a0, a1, a1 + segs, a0 + segs))
        if profile[-1][0] > 0.0:   # cap the top ring so open ends do not show the inside
            faces.append(tuple(range((len(profile) - 1) * segs, len(profile) * segs)))
        return self.mesh(bone, verts, faces, m, smooth=True)

    def sheet(self, bone, top, top_w, bottom, bottom_w, m, bulge=0.0, thickness=0.01, rows=4, cols=8, wave=0.0):
        """Cloth panel from a top edge to a bottom edge, curved by bulge (+Y = back)."""
        verts, faces = [], []
        for r in range(rows + 1):
            t = r / rows
            w = top_w + (bottom_w - top_w) * t
            cx = top[0] + (bottom[0] - top[0]) * t
            cy = top[1] + (bottom[1] - top[1]) * t
            cz = top[2] + (bottom[2] - top[2]) * t
            for c in range(cols + 1):
                u = c / cols * 2.0 - 1.0
                y = cy + bulge * (1.0 - u * u) + wave * math.sin(u * 7.0) * t
                verts.append((cx + u * w / 2, y, cz))
        for r in range(rows):
            for c in range(cols):
                a = r * (cols + 1) + c
                faces.append((a, a + 1, a + cols + 2, a + cols + 1))
        return self.mesh(bone, verts, faces, m, thickness=thickness, smooth=True)

    def limb(self, bone, r_top, r_bottom, m, pad=0.0, verts=16):
        """Tapered cylinder along a bone, slightly longer than the bone so joints overlap."""
        head, tail, _ = BONES[bone]
        a, b = Vector(head), Vector(tail)
        axis = b - a
        length = axis.length + pad * 2
        mid = (a + b) / 2
        rot = axis.to_track_quat("Z", "Y").to_euler()
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r_top, radius2=r_bottom, depth=length, location=mid, rotation=rot)
        obj = bpy.context.object  # radius1 sits at -Z, which the track puts at the bone head
        obj.data.materials.append(m)
        return self._finish(obj, bone)

    def joint(self, bone, at, radius, m, squash=(1, 1, 1)):
        return self.sphere(bone, at, (radius * squash[0], radius * squash[1], radius * squash[2]), m, segs=16)

    # ------------------------------------------------------------ finish --

    def build(self):
        """Apply modifiers, tag each part with its bone, join, skin and parent."""
        arm = self.arm
        bpy.ops.object.select_all(action="DESELECT")
        for obj, bone in self.parts + self.props:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = self.parts[0][0]
        bpy.ops.object.convert(target="MESH")
        for obj, bone in self.parts:
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            vg = obj.vertex_groups.new(name=bone)
            vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        bpy.ops.object.select_all(action="DESELECT")
        for obj, _ in self.parts:
            obj.select_set(True)
        body = self.parts[0][0]
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.join()
        body.name = self.name + "_body"
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        mod = body.modifiers.new("Armature", "ARMATURE")
        mod.object = arm
        body.parent = arm
        # weapons and shields: one mesh per hand bone, rigidly attached
        by_bone = {}
        for obj, bone in self.props:
            by_bone.setdefault(bone, []).append(obj)
        props = []
        for bone, objs in by_bone.items():
            bpy.ops.object.select_all(action="DESELECT")
            for obj in objs:
                obj.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            if len(objs) > 1:
                bpy.ops.object.join()
            prop = bpy.context.view_layer.objects.active
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            prop.name = f"{self.name}_{bone.replace('.', '_')}_item"
            mw = prop.matrix_world.copy()
            prop.parent = arm
            prop.parent_type = "BONE"
            prop.parent_bone = bone
            prop.matrix_world = mw
            props.append(prop)
        return body, props


def bone_mid(name, t=0.5):
    head, tail, _ = BONES[name]
    return tuple(Vector(head).lerp(Vector(tail), t))


def mirror(fn):
    """Call fn(side, sx) for the left (+X) and right (-X) side."""
    for side, sx in (("L", 1), ("R", -1)):
        fn(side, sx)


# ------------------------------------------------------------- base body --

def base_body(b, m, skin=True, boots="leather_dark", legs="leather", arms="leather", hands="leather_dark", feet=True):
    """Shared anatomy under the costume: legs, arms, torso core, neck and head."""
    def side(s, sx):
        b.limb(f"thigh.{s}", 0.085, 0.065, m[legs], pad=0.03)
        b.limb(f"shin.{s}", 0.062, 0.05, m[legs], pad=0.02)
        b.joint(f"shin.{s}", BONES[f"shin.{s}"][0], 0.066, m[legs])
        # boot: shaft plus foot
        b.cyl(f"shin.{s}", (0.11 * sx, 0.015, 0.24), 0.07, 0.3, m[boots], r2=0.062)
        if feet:
            b.sphere(f"foot.{s}", (0.11 * sx, -0.05, 0.05), (0.058, 0.13, 0.05), m[boots])
            b.sphere(f"foot.{s}", (0.11 * sx, 0.03, 0.06), (0.058, 0.07, 0.06), m[boots])
        b.limb(f"upper_arm.{s}", 0.06, 0.05, m[arms], pad=0.03)
        b.limb(f"forearm.{s}", 0.05, 0.042, m[arms], pad=0.02)
        b.joint(f"forearm.{s}", BONES[f"forearm.{s}"][0], 0.052, m[arms])
        b.joint(f"upper_arm.{s}", BONES[f"upper_arm.{s}"][0], 0.07, m[arms])
        # hand: palm plus a closed finger block, slightly forward to hold grips
        hx, hy, hz = BONES[f"hand.{s}"][0]
        b.box(f"hand.{s}", (hx, hy - 0.01, hz - 0.05), (0.06, 0.09, 0.1), m[hands], bevel=0.02)
        b.box(f"hand.{s}", (hx - 0.01 * sx, hy - 0.035, hz - 0.1), (0.05, 0.06, 0.06), m[hands], bevel=0.02)
    mirror(side)
    b.sphere("hips", (0, 0.01, 1.0), (0.17, 0.12, 0.11), m[legs])
    b.cyl("spine", (0, 0.0, 1.18), 0.14, 0.22, m[arms], r2=0.16)
    b.sphere("chest", (0, 0.0, 1.38), (0.2, 0.13, 0.16), m[arms])
    b.cyl("neck", (0, 0.0, 1.56), 0.055, 0.14, m["skin"] if skin else m[arms])
    if skin:
        b.sphere("head", (0, -0.005, 1.7), (0.1, 0.11, 0.125), m["skin"])


# ------------------------------------------------------------------ heroes --

def build_blood_knight(b, m):
    """Blood Knight: open-faced black steel plate, shoulder-length hair and crimson mantle."""
    base_body(b, m, skin=True, boots="steel_dark", legs="chain", arms="chain", hands="steel_dark", feet=False)
    face(b, m, beard=False)
    # Shoulder-length locks frame the face and sit clear of the collar and pauldrons.
    b.sphere("head", (0.0, 0.075, 1.665), (0.095, 0.06, 0.145), m["hair"], segs=16)
    for sx in (-1, 1):
        b.sphere("head", (0.092 * sx, -0.005, 1.69), (0.024, 0.045, 0.115), m["hair"], rot=(0, 0, 0.10 * sx), segs=16)
        b.sphere("head", (0.073 * sx, -0.048, 1.755), (0.028, 0.055, 0.075), m["hair"], rot=(0, -0.35 * sx, 0), segs=16)
    # A narrow, broken steel circlet keeps the head armor readable without hiding the face.
    b.torus("head", (0.0, 0.0, 1.825), 0.102, 0.012, m["steel_dark"], scale=(0.88, 1.0, 0.52))
    b.sphere("head", (0.0, -0.101, 1.82), (0.018, 0.012, 0.025), m["blood_glow"], segs=12)
    def side(s, sx):
        # greaves, knee cops, rounded sabatons with a toe plate
        b.lathe(f"shin.{s}", (0.11 * sx, 0.01), [(0.056, 0.1), (0.068, 0.2), (0.074, 0.34), (0.066, 0.47)], m["steel_dark"])
        b.sphere(f"shin.{s}", (0.11 * sx, -0.05, 0.53), (0.068, 0.05, 0.064), m["steel_dark"])
        b.torus(f"shin.{s}", (0.11 * sx, -0.05, 0.53), 0.05, 0.008, m["steel"], rot=(math.pi / 2, 0, 0), scale=(1, 1, 1))
        b.sphere(f"foot.{s}", (0.11 * sx, -0.045, 0.055), (0.068, 0.14, 0.055), m["steel_dark"])
        b.sphere(f"foot.{s}", (0.11 * sx, 0.04, 0.06), (0.064, 0.07, 0.06), m["steel_dark"])
        # cuisses
        b.lathe(f"thigh.{s}", (0.105 * sx, -0.01), [(0.072, 0.6), (0.085, 0.72), (0.094, 0.88), (0.09, 0.93)], m["steel_dark"])
        # layered pauldrons: dome plus two lames, gold rim
        px = 0.215 * sx
        pauldron_mat = m["steel"] if s == "L" else m["steel_dark"]
        b.sphere(f"shoulder.{s}", (px, 0.0, 1.465), (0.105, 0.11, 0.075), pauldron_mat)
        b.sphere(f"shoulder.{s}", (px + 0.02 * sx, 0.0, 1.425), (0.1, 0.105, 0.06), m["steel_dark"])
        b.sphere(f"shoulder.{s}", (px + 0.035 * sx, 0.0, 1.39), (0.09, 0.1, 0.05), pauldron_mat)
        b.torus(f"shoulder.{s}", (px, 0.0, 1.465), 0.098, 0.008, m["steel"], scale=(1.0, 1.08, 0.7))
        if s == "L":
            b.sphere(f"shoulder.{s}", (px, -0.105, 1.465), (0.035, 0.012, 0.035), m["blood_glow"], segs=12)
        # rerebrace, couter, vambrace
        ua = Vector(BONES[f"upper_arm.{s}"][1]) - Vector(BONES[f"upper_arm.{s}"][0])
        fa = Vector(BONES[f"forearm.{s}"][1]) - Vector(BONES[f"forearm.{s}"][0])
        b.cyl(f"upper_arm.{s}", bone_mid(f"upper_arm.{s}", 0.55), 0.064, 0.17, m["steel_dark"], r2=0.058, rot=ua.to_track_quat("Z", "Y").to_euler())
        b.sphere(f"forearm.{s}", BONES[f"forearm.{s}"][0], (0.058, 0.066, 0.056), m["steel"])
        b.cyl(f"forearm.{s}", bone_mid(f"forearm.{s}", 0.6), 0.054, 0.19, m["steel_dark"], r2=0.066, rot=fa.to_track_quat("Z", "Y").to_euler())
    mirror(side)
    # breastplate (lathe, flattened), central ridge, gorget and fauld lames
    b.lathe("chest", (0.0, -0.01), [(0.15, 1.24), (0.19, 1.3), (0.205, 1.38), (0.19, 1.46), (0.12, 1.5), (0.08, 1.51)],
            m["steel_dark"], scale=(1.0, 0.72, 1.0))
    b.box("chest", (0, -0.15, 1.37), (0.018, 0.02, 0.22), m["steel"], rot=(0.12, 0, 0), bevel=0.008)
    b.lathe("neck", (0.0, 0.0), [(0.105, 1.47), (0.09, 1.52), (0.074, 1.57), (0.068, 1.6)], m["steel_dark"])
    b.torus("neck", (0.0, 0.0, 1.49), 0.092, 0.009, m["steel"], scale=(1.0, 0.8, 0.72))
    for i in range(3):
        b.lathe("spine", (0.0, 0.0), [(0.16 + i * 0.008, 1.24 - i * 0.05), (0.168 + i * 0.008, 1.2 - i * 0.05),
                                      (0.162 + i * 0.008, 1.18 - i * 0.05)], m["steel"], scale=(1.0, 0.78, 1.0))
    b.torus("hips", (0, 0.0, 1.06), 0.17, 0.02, m["leather_dark"], scale=(1.0, 0.8, 1.0))      # belt
    b.box("hips", (0, -0.14, 1.06), (0.07, 0.03, 0.06), m["steel"], bevel=0.008)               # buckle
    # Split crimson tassets follow the thighs so the cloth stays clear while running.
    for s, sx in (("L", 1), ("R", -1)):
        cx = 0.105 * sx
        panel = [(cx - 0.068, -0.125, 0.99), (cx + 0.068, -0.125, 0.99),
                 (cx + 0.062, -0.15, 0.78), (cx + 0.044, -0.16, 0.72),
                 (cx, -0.16, 0.66), (cx - 0.044, -0.16, 0.72), (cx - 0.062, -0.15, 0.78)]
        b.mesh(f"thigh.{s}", panel, [(0, 6, 5, 4, 3, 2, 1)], m["crimson"], thickness=0.018)
        trim = [(cx - 0.008, -0.145, 0.97), (cx + 0.008, -0.145, 0.97),
                (cx + 0.006, -0.17, 0.78), (cx, -0.175, 0.735), (cx - 0.006, -0.17, 0.78)]
        b.mesh(f"thigh.{s}", trim, [(0, 4, 3, 2, 1)], m["steel"], thickness=0.006)
    # A diagonal mantle strap keeps the breastplate readable and matches the concept art.
    b.sheet("chest", (-0.15, -0.135, 1.49), 0.075, (0.09, -0.17, 1.24), 0.07,
            m["crimson"], bulge=-0.02, thickness=0.018, rows=7, cols=4)
    b.sphere("chest", (0, -0.187, 1.385), (0.035, 0.012, 0.045), m["blood_glow"], segs=12)
    b.sphere("chest", (0, -0.197, 1.385), (0.012, 0.006, 0.022), m["steel"], segs=10)
    # cape: gathered at the shoulders, wrapping the back, flaring out at the bottom
    b.sheet("chest", (0.0, 0.11, 1.49), 0.36, (0.0, 0.34, 0.5), 0.62, m["crimson"], bulge=0.09, thickness=0.014,
            rows=8, cols=10, wave=0.025)
    b.sheet("chest", (0.0, 0.105, 1.5), 0.4, (0.0, 0.14, 1.43), 0.44, m["steel_dark"], bulge=0.08, thickness=0.02, rows=1, cols=10)

    # --- broadsword in the right hand: blade points forward-down from the fist
    hx, hy, hz = BONES["hand.R"][0]
    grip = Vector((hx - 0.005, hy - 0.04, hz - 0.1))
    blade_dir = Vector((0.0, -0.35, -1.0)).normalized()   # rest pose: tip forward and down
    rot = blade_dir.to_track_quat("Z", "Y").to_euler()
    def along(t):
        return tuple(grip + blade_dir * t)
    b.cyl("hand.R", along(0.0), 0.017, 0.2, m["leather_dark"], rot=rot, verts=10, prop=True)               # grip
    b.sphere("hand.R", along(-0.115), (0.03, 0.03, 0.03), m["gold"], prop=True)                           # pommel
    b.box("hand.R", along(0.11), (0.26, 0.04, 0.035), m["gold"], rot=rot, bevel=0.01, prop=True)          # crossguard
    blade_len = 0.78
    tip = Vector(along(0.12 + blade_len))
    base = Vector(along(0.12))
    side_v = Vector((1, 0, 0))
    flat = blade_dir.cross(side_v).normalized()
    w = 0.038
    t = 0.008
    vs = [base + side_v * w + flat * 0, base - side_v * w, tip - blade_dir * 0.12 - side_v * w * 0.9, tip,
          tip - blade_dir * 0.12 + side_v * w * 0.9]
    verts = [tuple(v + flat * t) for v in vs] + [tuple(v - flat * t) for v in vs] + [tuple((base + tip) / 2 * 0 + base + blade_dir * 0.02)]
    faces = [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5), (0, 5, 6, 1), (1, 6, 7, 2), (2, 7, 8, 3), (3, 8, 9, 4), (4, 9, 5, 0)]
    b.mesh("hand.R", verts[:10], faces, m["steel"], prop=True)
    b.box("hand.R", tuple(base + blade_dir * 0.4), (0.012, 0.004, 0.7), m["blood_glow"],
          rot=blade_dir.to_track_quat("Z", "Y").to_euler(), bevel=0.0, prop=True)                      # fuller glow

    # --- heater shield on the left forearm, facing outwards-forward
    fx, fy, fz = bone_mid("forearm.L", 0.55)
    center = Vector((fx + 0.07, fy - 0.04, fz))
    pts = [(-0.23, 0, 0.22), (0.23, 0, 0.22), (0.22, 0, 0.0), (0.16, 0, -0.18), (0.0, 0, -0.32), (-0.16, 0, -0.18), (-0.22, 0, 0.0)]
    rotm = Euler((0.0, 0.0, math.radians(70))).to_matrix()
    world = [tuple(center + rotm @ Vector(p)) for p in pts]
    b.mesh("forearm.L", world, [tuple(range(len(world)))], m["steel_dark"], thickness=0.04, prop=True)
    rim = [tuple(center + rotm @ (Vector(p) * 1.07) + rotm @ Vector((0, 0.018, 0))) for p in pts]
    b.mesh("forearm.L", rim, [tuple(range(len(rim)))], m["steel"], thickness=0.03, prop=True)
    b.sphere("forearm.L", tuple(center + rotm @ Vector((0, -0.045, 0.02))), (0.06, 0.02, 0.06), m["steel"], prop=True)  # boss
    rune = [tuple(center + rotm @ Vector(p)) for p in ((0, -0.067, 0.19), (0.07, -0.067, 0.02),
                                                        (0, -0.067, -0.16), (-0.07, -0.067, 0.02))]
    b.mesh("forearm.L", rune, [(0, 1, 2, 3)], m["blood_glow"], thickness=0.012, prop=True)


def bone_dir_euler(name):
    head, tail, _ = BONES[name]
    return (Vector(tail) - Vector(head)).to_track_quat("Z", "Y").to_euler()


def hood(b, m, cloth, face="shade", eyes="eye_glow", peak=True, size=1.0):
    """Deep hood around a shadowed face with two faint eye glints."""
    b.sphere("head", (0, 0.02, 1.715), (0.122 * size, 0.13 * size, 0.142 * size), m[cloth])
    b.sphere("head", (0, -0.06, 1.7), (0.068, 0.05, 0.078), m[face])          # face in the hood's shadow
    b.torus("head", (0, -0.098, 1.7), 0.078, 0.016, m[cloth], rot=(math.pi / 2, 0, 0), scale=(0.95, 1.0, 1.2))
    if peak:
        b.cyl("head", (0, 0.07, 1.84), 0.07, 0.16, m[cloth], r2=0.0, rot=(-0.7, 0, 0))
    # hood drapes onto the shoulders
    b.lathe("neck", (0.0, 0.01), [(0.2, 1.44), (0.16, 1.52), (0.1, 1.6)], m[cloth], scale=(1.0, 0.85, 1.0))
    if eyes:
        for sx in (-1, 1):
            b.sphere("head", (0.03 * sx, -0.105, 1.72), (0.012, 0.006, 0.006), m[eyes], segs=8)


def face(b, m, beard=True):
    """Simple readable face: nose, brows, eyes, optional beard and moustache."""
    b.sphere("head", (0, -0.112, 1.69), (0.018, 0.025, 0.028), m["skin"], segs=10)        # nose
    for sx in (-1, 1):
        b.sphere("head", (0.038 * sx, -0.1, 1.72), (0.014, 0.008, 0.01), m["visor"], segs=8)   # eyes
        b.box("head", (0.04 * sx, -0.104, 1.745), (0.04, 0.012, 0.012), m["hair"], rot=(0, -0.15 * sx, 0), bevel=0.004)
        b.sphere("head", (0.1 * sx, -0.005, 1.7), (0.016, 0.03, 0.035), m["skin"], segs=8)        # ears
    b.sphere("head", (0, 0.02, 1.765), (0.104, 0.11, 0.09), m["hair"])                         # hair cap
    if beard:
        b.sphere("head", (0, -0.075, 1.6), (0.075, 0.06, 0.085), m["hair"])
        b.box("head", (0, -0.11, 1.655), (0.07, 0.02, 0.016), m["hair"], bevel=0.006)


def build_crimson_cleric(b, m):
    """Priester: white robe with a crimson stole, gold trim, staff with holy light."""
    base_body(b, m, skin=True, boots="leather", legs="white", arms="white", hands="skin")
    face(b, m, beard=True)
    def side(s, sx):
        # wide sleeves over the forearms
        b.cyl(f"forearm.{s}", bone_mid(f"forearm.{s}", 0.6), 0.06, 0.2, m["white"], r2=0.085, rot=bone_dir_euler(f"forearm.{s}"))
        b.torus(f"forearm.{s}", bone_mid(f"forearm.{s}", 0.98), 0.082, 0.01, m["gold"], rot=bone_dir_euler(f"forearm.{s}"))
        b.sphere(f"shoulder.{s}", (0.2 * sx, 0.0, 1.45), (0.075, 0.085, 0.06), m["white"])
        # robe halves follow each thigh so the legs never cut through
        b.sheet(f"thigh.{s}", (0.1 * sx, -0.005, 1.0), 0.26, (0.12 * sx, 0.0, 0.18), 0.34, m["white"], bulge=-0.03,
                thickness=0.012, rows=5, cols=6)
        b.sheet(f"thigh.{s}", (0.1 * sx, 0.06, 1.0), 0.24, (0.12 * sx, 0.12, 0.18), 0.32, m["white"], bulge=0.06,
                thickness=0.012, rows=5, cols=6)
    mirror(side)
    # upper robe, belt with a holy book, stole with gold crosses
    b.lathe("chest", (0.0, 0.0), [(0.15, 1.22), (0.2, 1.32), (0.205, 1.4), (0.17, 1.48), (0.09, 1.53)], m["white"], scale=(1.0, 0.78, 1.0))
    b.lathe("spine", (0.0, 0.0), [(0.17, 1.02), (0.165, 1.14), (0.155, 1.26)], m["white"], scale=(1.0, 0.8, 1.0))
    b.torus("hips", (0, 0.0, 1.05), 0.165, 0.018, m["crimson"], scale=(1.0, 0.8, 1.0))
    b.box("hips", (0.15, -0.06, 0.98), (0.05, 0.12, 0.15), m["leather_dark"], rot=(0, 0, 0.4), bevel=0.01)   # prayer book
    b.box("hips", (0.152, -0.06, 0.98), (0.052, 0.1, 0.13), m["cream"], rot=(0, 0, 0.4), bevel=0.0)
    for sx in (-1, 1):
        b.sheet("chest", (0.07 * sx, -0.12, 1.5), 0.07, (0.075 * sx, -0.15, 1.02), 0.08, m["crimson"], bulge=-0.01, thickness=0.01, rows=4, cols=2)
        b.box("chest", (0.075 * sx, -0.165, 1.12), (0.035, 0.01, 0.06), m["gold"], bevel=0.003)
        b.box("chest", (0.075 * sx, -0.165, 1.13), (0.012, 0.01, 0.09), m["gold"], bevel=0.003)
    b.sheet("chest", (0.0, 0.1, 1.5), 0.34, (0.0, 0.2, 0.55), 0.46, m["cream"], bulge=0.08, thickness=0.012, rows=6, cols=8)
    # circlet with a holy gem
    b.torus("head", (0, 0.0, 1.765), 0.105, 0.008, m["gold"], scale=(1.0, 1.05, 1.0))
    b.sphere("head", (0, -0.105, 1.77), (0.016, 0.01, 0.02), m["holy"], segs=10)
    # staff: oak shaft through the right fist, gold ring and a glowing reliquary
    hx, hy, hz = BONES["hand.R"][0]
    gx, gy = hx - 0.005, hy - 0.05
    b.cyl("hand.R", (gx, gy, 0.98), 0.018, 1.75, m["wood"], verts=12, prop=True)
    b.cyl("hand.R", (gx, gy, 0.12), 0.024, 0.06, m["gold"], verts=12, prop=True)
    b.torus("hand.R", (gx, gy, 1.92), 0.09, 0.012, m["gold"], rot=(math.pi / 2, 0, 0), prop=True)
    b.box("hand.R", (gx, gy, 1.92), (0.012, 0.012, 0.2), m["gold"], prop=True)
    b.box("hand.R", (gx, gy, 1.95), (0.12, 0.012, 0.012), m["gold"], prop=True)
    b.sphere("hand.R", (gx, gy, 1.92), (0.045, 0.045, 0.045), m["holy"], prop=True)


def build_woodland_archer(b, m):
    """Bogenschütze: leather armour, green hooded cloak with scarf, longbow and quiver."""
    base_body(b, m, skin=False, boots="leather_dark", legs="green_dark", arms="leather", hands="leather_dark")
    hood(b, m, "green")
    b.lathe("head", (0.0, -0.01), [(0.1, 1.6), (0.105, 1.64), (0.095, 1.68)], m["green_dark"])       # scarf over the mouth
    def side(s, sx):
        b.lathe(f"shin.{s}", (0.11 * sx, 0.015), [(0.062, 0.12), (0.07, 0.26), (0.074, 0.38), (0.068, 0.42)], m["leather_dark"])
        b.torus(f"shin.{s}", (0.11 * sx, 0.015, 0.4), 0.07, 0.01, m["leather"])
        b.cyl(f"forearm.{s}", bone_mid(f"forearm.{s}", 0.6), 0.054, 0.16, m["leather_dark"], r2=0.06, rot=bone_dir_euler(f"forearm.{s}"))
        b.sphere(f"shoulder.{s}", (0.2 * sx, 0.0, 1.45), (0.085, 0.09, 0.065), m["leather"])
    mirror(side)
    b.lathe("chest", (0.0, 0.0), [(0.15, 1.22), (0.19, 1.32), (0.195, 1.4), (0.16, 1.48), (0.09, 1.52)], m["green_dark"], scale=(1.0, 0.76, 1.0))
    b.sheet("chest", (0.0, -0.13, 1.46), 0.22, (0.0, -0.15, 1.2), 0.26, m["leather"], bulge=-0.05, thickness=0.02, rows=3, cols=6)   # jerkin
    b.box("chest", (0, -0.15, 1.35), (0.24, 0.012, 0.02), m["leather_dark"], rot=(0, 0, 0.6), bevel=0.003)   # bandolier
    b.lathe("spine", (0.0, 0.0), [(0.165, 1.02), (0.16, 1.14), (0.15, 1.26)], m["green_dark"], scale=(1.0, 0.8, 1.0))
    b.torus("hips", (0, 0.0, 1.04), 0.16, 0.018, m["leather_dark"], scale=(1.0, 0.8, 1.0))
    for sx in (-1, 1):
        b.box("hips", (0.13 * sx, -0.08, 0.97), (0.06, 0.05, 0.08), m["leather"], bevel=0.012)   # pouches
    # short tunic flaps
    b.sheet("hips", (0.0, -0.12, 1.03), 0.24, (0.0, -0.15, 0.8), 0.24, m["green"], bulge=-0.03, thickness=0.01, rows=2, cols=4)
    # cloak and quiver
    b.sheet("chest", (0.0, 0.11, 1.48), 0.36, (0.0, 0.3, 0.58), 0.56, m["green"], bulge=0.09, thickness=0.012, rows=8, cols=10, wave=0.03)
    qx, qy = -0.08, 0.17
    b.cyl("chest", (qx, qy, 1.35), 0.055, 0.5, m["leather"], rot=(0.25, 0.35, 0), verts=14)
    for i in range(5):
        ax = qx + 0.06 + (i - 2) * 0.014
        b.cyl("chest", (ax, qy - 0.04 + (i % 2) * 0.02, 1.66), 0.005, 0.2, m["wood"], rot=(0.25, 0.35, 0), verts=6)
        b.box("chest", (ax + 0.03, qy - 0.05 + (i % 2) * 0.02, 1.75), (0.006, 0.03, 0.06), m["white"], rot=(0.25, 0.35, 0), bevel=0.0)
    # longbow in the left hand, limbs along Y; arm raised forward makes it vertical
    hx, hy, hz = BONES["hand.L"][0]
    gx, gz = hx + 0.005, hz - 0.08
    segs = 14
    pts = []
    for i in range(segs + 1):
        t = i / segs * 2 - 1
        pts.append(Vector((gx, -0.03 + t * 0.72, gz + 0.16 * t * t - 0.02 * (1 - t * t))))
    for i in range(segs):
        a, c = pts[i], pts[i + 1]
        r = 0.016 - abs(i / segs * 2 - 1) * 0.008
        mid = (a + c) / 2
        b.cyl("hand.L", tuple(mid), r, (c - a).length + 0.01, m["wood"], rot=(c - a).to_track_quat("Z", "Y").to_euler(), verts=8, prop=True)
    b.cyl("hand.L", tuple((pts[0] + pts[-1]) / 2), 0.003, (pts[-1] - pts[0]).length, m["string"],
          rot=(pts[-1] - pts[0]).to_track_quat("Z", "Y").to_euler(), verts=6, prop=True)
    b.cyl("hand.L", tuple(pts[segs // 2]), 0.02, 0.1, m["leather_dark"], rot=(pts[segs // 2 + 1] - pts[segs // 2 - 1]).to_track_quat("Z", "Y").to_euler(),
          verts=10, prop=True)


def build_shadow_assassin(b, m):
    """Schurke: dark leathers, violet sash, masked hood, a dagger in each hand."""
    base_body(b, m, skin=False, boots="black", legs="black", arms="leather_dark", hands="black")
    hood(b, m, "black", eyes=None, peak=False, size=0.95)
    for sx in (-1, 1):
        b.sphere("head", (0.03 * sx, -0.106, 1.725), (0.014, 0.006, 0.006), m["blood_glow"], segs=8)
    b.lathe("head", (0.0, -0.01), [(0.1, 1.6), (0.105, 1.64), (0.097, 1.69)], m["purple"])            # face mask
    def side(s, sx):
        b.lathe(f"shin.{s}", (0.11 * sx, 0.015), [(0.06, 0.1), (0.068, 0.26), (0.072, 0.44), (0.078, 0.5)], m["leather_dark"])
        b.cyl(f"forearm.{s}", bone_mid(f"forearm.{s}", 0.6), 0.052, 0.18, m["leather_dark"], r2=0.058, rot=bone_dir_euler(f"forearm.{s}"))
        for k in range(3):
            b.torus(f"forearm.{s}", bone_mid(f"forearm.{s}", 0.35 + k * 0.2), 0.058, 0.006, m["steel_dark"], rot=bone_dir_euler(f"forearm.{s}"))
        b.torus(f"thigh.{s}", bone_mid(f"thigh.{s}", 0.5), 0.085, 0.008, m["leather"], rot=bone_dir_euler(f"thigh.{s}"))
    mirror(side)
    # one spiked pauldron on the left
    b.sphere("shoulder.L", (0.21, 0.0, 1.46), (0.095, 0.1, 0.07), m["steel_dark"])
    for i in range(3):
        b.cyl("shoulder.L", (0.2 + i * 0.03, 0.0, 1.53 - i * 0.02), 0.014, 0.07, m["steel"], r2=0.0, rot=(0, 0.5 + i * 0.3, 0), verts=8)
    b.lathe("chest", (0.0, 0.0), [(0.14, 1.22), (0.18, 1.32), (0.19, 1.4), (0.16, 1.48), (0.09, 1.52)], m["leather_dark"], scale=(1.0, 0.75, 1.0))
    for k in range(4):
        b.box("chest", (0, -0.14, 1.26 + k * 0.05), (0.2, 0.012, 0.01), m["black"], bevel=0.002)       # quilted straps
    b.lathe("spine", (0.0, 0.0), [(0.16, 1.02), (0.155, 1.14), (0.145, 1.26)], m["black"], scale=(1.0, 0.8, 1.0))
    b.torus("hips", (0, 0.0, 1.04), 0.16, 0.022, m["purple"], scale=(1.0, 0.8, 1.0))                  # sash
    b.sheet("hips", (0.13, -0.05, 1.03), 0.07, (0.16, -0.05, 0.72), 0.06, m["purple"], bulge=0.0, thickness=0.008, rows=4, cols=2, wave=0.02)
    b.box("hips", (-0.14, -0.06, 0.98), (0.05, 0.08, 0.1), m["leather"], bevel=0.012)                   # pouch
    for i in range(4):                                                                                    # throwing knives
        b.box("chest", (-0.06 + i * 0.04, -0.15, 1.42 - i * 0.03), (0.012, 0.012, 0.09), m["steel"], rot=(0, 0.6, 0), bevel=0.0)
    # tattered short cape
    b.sheet("chest", (0.0, 0.11, 1.48), 0.32, (0.0, 0.26, 0.78), 0.42, m["black"], bulge=0.08, thickness=0.01, rows=6, cols=10, wave=0.04)
    # two daggers, blades forward and down
    for s, sx in (("R", -1), ("L", 1)):
        hx, hy, hz = BONES[f"hand.{s}"][0]
        grip = Vector((hx - 0.005 * sx, hy - 0.045, hz - 0.1))
        d = Vector((0.0, -0.6, -0.8)).normalized()
        rot = d.to_track_quat("Z", "Y").to_euler()
        b.cyl(f"hand.{s}", tuple(grip), 0.014, 0.12, m["leather_dark"], rot=rot, verts=8, prop=True)
        b.box(f"hand.{s}", tuple(grip + d * 0.07), (0.1, 0.02, 0.02), m["steel_dark"], rot=rot, bevel=0.005, prop=True)
        b.cyl(f"hand.{s}", tuple(grip + d * 0.2), 0.022, 0.26, m["steel"], r2=0.002, rot=rot, verts=4, prop=True)
        b.cyl(f"hand.{s}", tuple(grip + d * 0.19), 0.006, 0.2, m["blood_glow"], r2=0.001, rot=rot, verts=4, prop=True)


HEROES = {
    "blood_knight": build_blood_knight,
    "crimson_cleric": build_crimson_cleric,
    "woodland_archer": build_woodland_archer,
    "shadow_assassin": build_shadow_assassin,
}


# -------------------------------------------------------------- animation --

def world_rot(arm, bone, rx=0.0, ry=0.0, rz=0.0):
    """Rotation about world axes (degrees, in the rest pose) as the bone's local quaternion."""
    rest = arm.data.bones[bone].matrix_local.to_quaternion()
    q = Quaternion((0, 0, 1), math.radians(rz)) @ Quaternion((0, 1, 0), math.radians(ry)) @ Quaternion((1, 0, 0), math.radians(rx))
    return rest.inverted() @ q @ rest


def key_pose(arm, frame, pose, root_z=0.0, root_y=0.0):
    """pose: {bone: (rx, ry, rz)} in degrees around world axes; others reset."""
    for pb in arm.pose.bones:
        angles = pose.get(pb.name, (0.0, 0.0, 0.0))
        pb.rotation_quaternion = world_rot(arm, pb.name, *angles)
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        if pb.name == "hips":
            pb.location = (0.0, 0.0, 0.0)
            # hips bob: bone-local Y is world Z for the vertical hips bone
            pb.location = (0.0, root_z, -root_y)
            pb.keyframe_insert("location", frame=frame)


def make_action(arm, name, keys, loop=True):
    """keys: list of (frame, pose, root_z)."""
    act = bpy.data.actions.new(name)
    arm.animation_data_create()
    arm.animation_data.action = act
    for frame, pose, rz in keys:
        key_pose(arm, frame, pose, rz)
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, int(keys[0][0]), act)
    arm.animation_data.action = None
    return act


def walk_pose(phase, stride=28.0, arm_swing=22.0, knee=38.0, lean=4.0):
    s = math.sin(phase)
    c = math.cos(phase)
    pose = {
        "thigh.L": (-s * stride, 0, 0),
        "thigh.R": (s * stride, 0, 0),
        # the knee bends while the leg passes under the body
        "shin.L": (max(0.0, c) * knee + 6, 0, 0),
        "shin.R": (max(0.0, -c) * knee + 6, 0, 0),
        "foot.L": (-max(0.0, s) * 12, 0, 0),
        "foot.R": (-max(0.0, -s) * 12, 0, 0),
        "upper_arm.L": (s * arm_swing, 0, -6),
        "upper_arm.R": (-s * arm_swing, 0, 6),
        "forearm.L": (-12 - max(0.0, -s) * 18, 0, 0),
        "forearm.R": (-12 - max(0.0, s) * 18, 0, 0),
        "spine": (-lean, 0, s * 4),
        "chest": (0, 0, -s * 5),
        "hips": (0, 0, s * 4),
    }
    return pose, abs(c) * 0.035


def animate(arm):
    acts = []
    # idle: breathing and a slow weight shift
    keys = []
    for f in range(0, 61, 10):
        p = f / 60 * math.tau
        keys.append((f + 1, {
            "chest": (math.sin(p) * 1.5, 0, 0), "head": (-math.sin(p) * 1.5, 0, math.sin(p * 0.5) * 3),
            "upper_arm.L": (0, 0, -5 - math.sin(p) * 1.5), "upper_arm.R": (0, 0, 5 + math.sin(p) * 1.5),
            "forearm.L": (-14, 0, 0), "forearm.R": (-14, 0, 0),
            "shin.L": (4, 0, 0), "shin.R": (4, 0, 0), "thigh.L": (-2, 0, 0), "thigh.R": (-2, 0, 0),
        }, -0.01 + math.sin(p) * 0.004))
    acts.append(make_action(arm, "idle", keys))
    # walk: 1 s cycle
    keys = []
    for i in range(9):
        pose, bob = walk_pose(i / 8 * math.tau)
        keys.append((1 + i * 30 / 8, pose, -bob))
    acts.append(make_action(arm, "walk", keys))
    # run: 0.6 s cycle, deeper lean
    keys = []
    for i in range(9):
        pose, bob = walk_pose(i / 8 * math.tau, stride=42, arm_swing=40, knee=70, lean=12)
        pose["forearm.L"] = (-60, 0, 0)
        pose["forearm.R"] = (-60, 0, 0)
        keys.append((1 + i * 18 / 8, pose, -bob * 1.6))
    acts.append(make_action(arm, "run", keys))
    # attack_melee: wind up over the right shoulder, diagonal cut
    keys = [
        (1, {"upper_arm.R": (0, 0, 6), "forearm.R": (-14, 0, 0)}, 0),
        (6, {"upper_arm.R": (-150, 0, 40), "forearm.R": (-50, 0, 0), "chest": (0, 0, 25), "spine": (6, 0, 10),
             "upper_arm.L": (-30, 0, -10), "forearm.L": (-50, 0, 0)}, 0),
        (10, {"upper_arm.R": (-40, 0, -50), "forearm.R": (-5, 0, 0), "chest": (0, 0, -30), "spine": (-12, 0, -12),
              "thigh.R": (-20, 0, 0), "shin.R": (20, 0, 0), "upper_arm.L": (10, 0, -15)}, -0.04),
        (14, {"upper_arm.R": (-20, 0, -30), "forearm.R": (-10, 0, 0), "chest": (0, 0, -18), "spine": (-6, 0, -6)}, -0.02),
        (20, {"upper_arm.R": (0, 0, 6), "forearm.R": (-14, 0, 0)}, 0),
    ]
    acts.append(make_action(arm, "attack_melee", keys, loop=False))
    # attack_bow: left arm forward, right hand draws to the cheek
    keys = [
        (1, {}, 0),
        (6, {"upper_arm.L": (-85, 0, -10), "forearm.L": (0, 0, 0), "upper_arm.R": (-85, 0, 30), "forearm.R": (-120, 0, 0),
             "chest": (0, 0, 30), "head": (0, 0, -25)}, 0),
        (12, {"upper_arm.L": (-88, 0, -10), "forearm.L": (0, 0, 0), "upper_arm.R": (-80, 0, 45), "forearm.R": (-140, 0, 0),
              "chest": (0, 0, 32), "head": (0, 0, -28)}, 0),
        (14, {"upper_arm.L": (-85, 0, -10), "forearm.L": (0, 0, 0), "upper_arm.R": (-60, 0, 60), "forearm.R": (-60, 0, 0),
              "chest": (0, 0, 28), "head": (0, 0, -25)}, 0),
        (22, {}, 0),
    ]
    acts.append(make_action(arm, "attack_bow", keys, loop=False))
    # cast: both arms rise forward, then push
    keys = [
        (1, {}, 0),
        (8, {"upper_arm.L": (-70, 0, -25), "upper_arm.R": (-70, 0, 25), "forearm.L": (-40, 0, 0), "forearm.R": (-40, 0, 0),
             "chest": (-8, 0, 0), "head": (-10, 0, 0)}, 0.02),
        (14, {"upper_arm.L": (-100, 0, -10), "upper_arm.R": (-100, 0, 10), "forearm.L": (-5, 0, 0), "forearm.R": (-5, 0, 0),
              "chest": (6, 0, 0)}, 0),
        (24, {}, 0),
    ]
    acts.append(make_action(arm, "cast", keys, loop=False))
    # hit: short recoil
    keys = [(1, {}, 0), (4, {"chest": (14, 0, 6), "head": (12, 0, 0), "upper_arm.L": (20, 0, -20), "upper_arm.R": (20, 0, 20)}, -0.02), (10, {}, 0)]
    acts.append(make_action(arm, "hit", keys, loop=False))
    # dash: low forward lean
    keys = [(1, {}, 0), (4, {"spine": (-30, 0, 0), "chest": (-10, 0, 0), "thigh.L": (-50, 0, 0), "shin.L": (60, 0, 0),
                             "thigh.R": (30, 0, 0), "shin.R": (40, 0, 0), "upper_arm.L": (40, 0, -20), "upper_arm.R": (40, 0, 20)}, -0.12),
            (10, {}, 0)]
    acts.append(make_action(arm, "dash", keys, loop=False))
    # die: knees buckle, fall backwards
    keys = [(1, {}, 0),
            (10, {"thigh.L": (-60, 0, 0), "thigh.R": (-60, 0, 0), "shin.L": (110, 0, 0), "shin.R": (110, 0, 0),
                  "spine": (20, 0, 0), "upper_arm.L": (20, 0, -30), "upper_arm.R": (20, 0, 30)}, -0.45),
            (24, {"thigh.L": (-80, 0, 0), "thigh.R": (-70, 0, 0), "shin.L": (90, 0, 0), "shin.R": (100, 0, 0),
                  "spine": (60, 0, 0), "chest": (20, 0, 0), "head": (15, 0, 0), "upper_arm.L": (40, 0, -70), "upper_arm.R": (40, 0, 70)}, -0.78)]
    acts.append(make_action(arm, "die", keys, loop=False))
    return acts


# ------------------------------------------------------------------ export --

def export_hero(hero_id, builder_fn, m):
    arm = build_armature(hero_id)
    b = Builder(hero_id, arm)
    builder_fn(b, m)
    body, props = b.build()
    animate(arm)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in [arm, body] + props:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = os.path.join(OUT_DIR, hero_id + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_skins=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_frame_step=1,
        export_lights=False,
        export_cameras=False,
    )
    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    print(f"HERO_GLB: {hero_id} tris={tris} props={[p.name for p in props]}")
    # park this hero beside the next one in the .blend
    arm.location.x = 0.0 if ONLY else (len(bpy.data.armatures) - 1) * 1.5


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    m = materials()
    for hero_id, fn in HEROES.items():
        if ONLY and hero_id not in ONLY:
            continue
        export_hero(hero_id, fn, m)
    blend_path = BLEND_PATH
    if ONLY:
        only_name = "_".join(sorted(ONLY))
        blend_path = os.path.join(ROOT, "blender", "characters", only_name + ".blend")
    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)


if __name__ == "__main__":
    # Keep the original command working without replacing the new party with prototypes.
    import runpy
    runpy.run_path(os.path.join(ROOT, "blender", "veil_party.py"), run_name="__main__")
