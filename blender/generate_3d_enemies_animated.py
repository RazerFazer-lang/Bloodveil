"""
Bloodveil 3D Articulated & Animated Characters + Enemies Pipeline (Blender 5.2)
- Models 8 dark-fantasy characters/monsters with hierarchical limb pivots & weapons
- Keyframes a 12-frame animation timeline on EVERY rig:
    Frames 1..6  (Row 0): Seamless Walk / Fly / Gallop / Hover cycle
    Frames 7..12 (Row 1): ferocious Melee Slash / Cast / Lunge / Swell animation
- Renders each frame as RGBA and stitches a crisp 6x2 SpriteSheet PNG via NumPy!
- Saves 'bloodveil_characters_and_enemies.blend' so pressing SPACE in Blender animates all 8 rigs in 3D!
"""
import os
import math
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector

OUT_DIR = r"C:\Users\nicoh\.gemini\antigravity\scratch\bloodveil\assets\blender_renders"
BLEND_OUT = r"C:\Users\nicoh\.gemini\antigravity\scratch\bloodveil\blender\bloodveil_characters_and_enemies.blend"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def setup_studio():
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 12
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.exposure = 0.22
    scene.frame_start = 1
    scene.frame_end = 12

    world = bpy.data.worlds.new("DarkFantasyWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.10, 0.06, 0.14, 1.0)
        bg.inputs[1].default_value = 0.55

    studio = bpy.data.collections.new("StudioRig")
    scene.collection.children.link(studio)

    def add_light(name, loc, rot_deg, col, energy, size=4.0):
        ld = bpy.data.lights.new(name, type='AREA')
        ld.color = col
        ld.energy = energy
        ld.size = size
        ob = bpy.data.objects.new(name, ld)
        ob.location = loc
        ob.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        studio.objects.link(ob)

    add_light("WarmKey", (3.8, -4.5, 5.5), (44, 0, 38), (1.0, 0.90, 0.80), 360.0, 4.5)
    add_light("MoonRim", (-4.2, 3.8, 5.0), (48, 0, -135), (0.48, 0.72, 1.0), 310.0, 4.0)
    add_light("CrimsonFill", (0.0, -5.2, 0.5), (85, 0, 0), (1.0, 0.16, 0.24), 135.0, 5.0)

    cam_d = bpy.data.cameras.new("AnimCam")
    cam_d.type = 'ORTHO'
    cam_d.ortho_scale = 3.2
    cam_o = bpy.data.objects.new("AnimCam", cam_d)
    cam_o.location = (0.0, -6.2, 5.0)
    cam_o.rotation_euler = (math.radians(51), 0.0, 0.0)
    studio.objects.link(cam_o)
    scene.camera = cam_o
    return cam_o, cam_d

def make_mat(name, col, metallic=0.0, rough=0.45, emit_col=None, emit_str=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    if b:
        b.inputs["Base Color"].default_value = (*col, 1.0)
        b.inputs["Metallic"].default_value = metallic
        b.inputs["Roughness"].default_value = rough
        if emit_col and emit_str > 0.0:
            b.inputs["Emission Color"].default_value = (*emit_col, 1.0)
            b.inputs["Emission Strength"].default_value = emit_str
    return m

def make_empty(col, name, loc=(0,0,0), rot=(0,0,0), parent=None):
    ob = bpy.data.objects.new(name, None)
    ob.empty_display_size = 0.2
    ob.location = loc
    ob.rotation_euler = rot
    if parent:
        ob.parent = parent
    col.objects.link(ob)
    return ob

def link_mesh(col, name, bm, mat, loc=(0,0,0), rot=(0,0,0), scale=(1,1,1), parent=None):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, mesh)
    ob.location = loc
    ob.rotation_euler = rot
    ob.scale = scale
    if mat:
        ob.data.materials.append(mat)
    if parent:
        ob.parent = parent
    col.objects.link(ob)
    return ob

def part_box(col, name, size, mat, loc=(0,0,0), rot=(0,0,0), parent=None, bevel=0.04):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    return link_mesh(col, name, bm, mat, loc, rot, (1,1,1), parent)

def part_cone(col, name, r1, r2, depth, segs, mat, loc=(0,0,0), rot=(0,0,0), scale=(1,1,1), parent=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    return link_mesh(col, name, bm, mat, loc, rot, scale, parent)

def part_sphere(col, name, rad, segs, mat, loc=(0,0,0), scale=(1,1,1), parent=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(6, segs//2), radius=rad)
    return link_mesh(col, name, bm, mat, loc, (0,0,0), scale, parent)

def part_arc(col, name, major_r, minor_r, arc_deg, mat, loc=(0,0,0), rot=(0,0,0), parent=None):
    bm = bmesh.new()
    segs = 18
    rsegs = 8
    half = math.radians(arc_deg) * 0.5
    rings = []
    for i in range(segs + 1):
        t = i / float(segs)
        ang = -half + t * 2.0 * half
        mr = max(0.008, minor_r * math.sin(t * math.pi))
        c = Vector((math.cos(ang)*major_r, math.sin(ang)*major_r, 0))
        rad_v = Vector((math.cos(ang), math.sin(ang), 0))
        up_v = Vector((0, 0, 1))
        ring = [bm.verts.new(c + rad_v*(math.cos(j/rsegs*math.tau)*mr*1.5) + up_v*(math.sin(j/rsegs*math.tau)*mr*0.45)) for j in range(rsegs)]
        rings.append(ring)
    for i in range(segs):
        for j in range(rsegs):
            j2 = (j + 1) % rsegs
            bm.faces.new((rings[i][j], rings[i+1][j], rings[i+1][j2], rings[i][j2]))
    return link_mesh(col, name, bm, mat, loc, rot, (1,1,1), parent)

def part_wing(col, name, side, span, height, mat_bone, mat_mem, parent):
    # side: +1 (right/+X) or -1 (left/-X)
    piv = make_empty(col, f"{name}_Pivot", loc=(side * 0.18, 0.12, 0.15), parent=parent)
    # Upper bone strut
    part_cone(col, f"{name}_Bone1", 0.06, 0.04, span * 0.55, 8, mat_bone,
              loc=(side * span * 0.26, 0.0, height * 0.18),
              rot=(0, math.radians(side * 68), 0), parent=piv)
    part_cone(col, f"{name}_Bone2", 0.045, 0.015, span * 0.55, 8, mat_bone,
              loc=(side * span * 0.72, 0.0, height * 0.12),
              rot=(0, math.radians(side * 96), 0), parent=piv)
    # Wing claw tip
    part_cone(col, f"{name}_Claw", 0.04, 0.005, 0.22, 6, mat_bone,
              loc=(side * span * 0.50, -0.05, height * 0.34),
              rot=(math.radians(-20), 0, 0), parent=piv)
    # Jagged Bat Wing Membrane polygon!
    bm = bmesh.new()
    pts = [
        (0.0, 0.0, 0.05),
        (side * span * 0.48, 0.0, height * 0.30),
        (side * span * 0.98, 0.0, height * 0.04),
        (side * span * 0.76, 0.02, -height * 0.42),
        (side * span * 0.48, 0.02, -height * 0.18),
        (side * span * 0.32, 0.02, -height * 0.48),
        (side * span * 0.10, 0.02, -height * 0.25),
    ]
    verts = [bm.verts.new(p) for p in pts]
    bm.faces.new(verts)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.03)
    link_mesh(col, f"{name}_Membrane", bm, mat_mem, parent=piv)
    return piv

def kf(obj, frame, loc=None, rot_deg=None, scale=None):
    if loc is not None:
        obj.location = loc
        obj.keyframe_insert(data_path="location", frame=frame)
    if rot_deg is not None:
        obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        obj.keyframe_insert(data_path="rotation_euler", frame=frame)
    if scale is not None:
        obj.scale = scale
        obj.keyframe_insert(data_path="scale", frame=frame)

def animate_biped(root, torso, arm_l, arm_r, leg_l, leg_r, cape=None, base_yaw=52.0, stride_deg=34.0, bob=0.10, slash_style="scythe"):
    # Frames 1..6: Seamless 6-frame Walk Cycle (facing Front-Right: +X / -Y)
    for f in range(1, 7):
        ph = ((f - 1) / 6.0) * math.tau
        s = math.sin(ph)
        c = math.cos(ph)
        z_bob = abs(s) * bob
        kf(root, f, loc=(0, 0, z_bob), rot_deg=(0, 0, base_yaw + s * 5.0))
        kf(torso, f, rot_deg=(8.0 + abs(s)*4.0, 0, -s * 7.0))
        kf(leg_l, f, rot_deg=(s * stride_deg, 0, 0))
        kf(leg_r, f, rot_deg=(-s * stride_deg, 0, 0))
        kf(arm_l, f, rot_deg=(-s * stride_deg * 0.7, 0, -12))
        kf(arm_r, f, rot_deg=(s * stride_deg * 0.5 - 18, 0, 14))
        if cape:
            kf(cape, f, rot_deg=(18.0 + abs(c)*14.0, 0, s * 8.0))

    # Frames 7..12: Ferocious 6-frame Attack / Cast Animation!
    # 7-8: Windup, 9-10: Full Strike, 11-12: Follow-through recovery
    atk_poses = [
        # (root_z, yaw_off, torso_pitch, torso_twist, arm_r_rot, arm_l_rot, leg_l_p, leg_r_p, cape_p)
        (0.02, -14, -6,  22, (-55, -25, 35),  (20, 0, -20), -18, 22, 22),
        (0.05, -26, -12, 36, (-85, -35, 50),  (30, 0, -28), -26, 28, 30),
        (0.10,  18,  18, -32, (52,  25, -35), (-35, 0, -15), 28, -24, 46),
        (0.06,  28,  22, -42, (74,  30, -52), (-42, 0, -10), 32, -28, 52),
        (0.03,  12,  12, -18, (35,  12, -20), (-18, 0, -14), 16, -14, 32),
        (0.01,   0,   6,   0, (-12,  0,  12), (  0, 0, -12),  0,   0, 20),
    ]
    for idx, pose in enumerate(atk_poses):
        f = 7 + idx
        rz, yoff, tp, tw, ar, al, ll, lr, cp = pose
        if slash_style == "cast":
            ar = (-75 + idx*10 if idx >= 2 else -35 - idx*25, 0, 15)
            al = (-75 + idx*10 if idx >= 2 else -35 - idx*25, 0, -15)
        kf(root, f, loc=(0, 0, rz), rot_deg=(0, 0, base_yaw + yoff))
        kf(torso, f, rot_deg=(tp, 0, tw))
        kf(arm_r, f, rot_deg=ar)
        kf(arm_l, f, rot_deg=al)
        kf(leg_l, f, rot_deg=(ll, 0, 0))
        kf(leg_r, f, rot_deg=(lr, 0, 0))
        if cape:
            kf(cape, f, rot_deg=(cp, 0, -tw * 0.3))

def build_all_characters():
    clear_scene()
    cam_o, cam_d = setup_studio()

    # Shared Dark-Fantasy PBR Materials
    m_obsidian = make_mat("ObsidianArmor", (0.08, 0.07, 0.11), metallic=0.88, rough=0.28)
    m_cloth_dark = make_mat("DarkCoat", (0.10, 0.06, 0.13), metallic=0.05, rough=0.78)
    m_crimson_cloth = make_mat("CrimsonCape", (0.52, 0.03, 0.08), metallic=0.08, rough=0.62)
    m_purple_robe = make_mat("CultistRobe", (0.20, 0.06, 0.30), metallic=0.05, rough=0.72)
    m_silver = make_mat("BrightSilver", (0.78, 0.81, 0.90), metallic=0.95, rough=0.18)
    m_rust = make_mat("RustedIron", (0.32, 0.20, 0.16), metallic=0.78, rough=0.52)
    m_gold = make_mat("RoyalGold", (0.90, 0.66, 0.18), metallic=0.95, rough=0.22)
    m_bone = make_mat("UndeadBone", (0.76, 0.72, 0.62), metallic=0.05, rough=0.48)
    m_ghoul_flesh = make_mat("GhoulFlesh", (0.34, 0.40, 0.34), metallic=0.02, rough=0.65)
    m_plague_flesh = make_mat("PlagueFlesh", (0.26, 0.34, 0.22), metallic=0.05, rough=0.58)
    m_hound_hide = make_mat("HoundHide", (0.28, 0.05, 0.07), metallic=0.12, rough=0.55)
    m_bat_fur = make_mat("BatFur", (0.16, 0.06, 0.14), metallic=0.05, rough=0.70)
    m_bat_mem = make_mat("BatMembrane", (0.46, 0.04, 0.12), metallic=0.15, rough=0.45)

    m_eye_red = make_mat("EyeCrimson", (0.95, 0.02, 0.06), emit_col=(1.0, 0.05, 0.08), emit_str=2.6)
    m_eye_fire = make_mat("EyeFire", (1.0, 0.38, 0.02), emit_col=(1.0, 0.42, 0.04), emit_str=2.8)
    m_eye_violet = make_mat("EyeViolet", (0.72, 0.10, 1.0), emit_col=(0.80, 0.15, 1.0), emit_str=2.6)
    m_toxic_boil = make_mat("ToxicBoil", (0.18, 0.95, 0.22), emit_col=(0.22, 1.0, 0.25), emit_str=2.4)

    jobs = []

    # =========================================================================
    # 1. VAMPIRE HUNTER HERO (Hooded Coat + Crimson Cape + 3D Blood Scythe)
    # =========================================================================
    c = bpy.data.collections.new("Char_Hero")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Hero_Root")
    torso = make_empty(c, "Hero_Torso", loc=(0, 0, 0.85), parent=root)
    part_cone(c, "Hero_Chest", 0.34, 0.42, 0.78, 12, m_obsidian, loc=(0, 0, 0.22), parent=torso)
    part_box(c, "Hero_CrossV", (0.08, 0.08, 0.42), m_silver, loc=(0, -0.37, 0.25), parent=torso, bevel=0.01)
    part_box(c, "Hero_CrossH", (0.24, 0.08, 0.08), m_silver, loc=(0, -0.37, 0.32), parent=torso, bevel=0.01)
    part_cone(c, "Hero_CoatSkirt", 0.58, 0.32, 0.72, 14, m_cloth_dark, loc=(0, 0.04, -0.22), parent=torso)
    # Pointed Gothic Hood & Glowing Eyes
    part_cone(c, "Hero_Hood", 0.34, 0.04, 0.62, 12, m_cloth_dark, loc=(0, 0.02, 0.84), rot=(math.radians(-12), 0, 0), parent=torso)
    part_sphere(c, "Hero_Face", 0.22, 14, m_obsidian, loc=(0, -0.06, 0.74), parent=torso)
    part_sphere(c, "Hero_EyeL", 0.055, 8, m_eye_red, loc=(-0.09, -0.25, 0.75), parent=torso)
    part_sphere(c, "Hero_EyeR", 0.055, 8, m_eye_red, loc=(0.09, -0.25, 0.75), parent=torso)
    # Pauldrons & Crimson Cape
    part_sphere(c, "Hero_PauldL", 0.20, 12, m_obsidian, loc=(-0.42, 0, 0.48), scale=(1.1, 0.9, 0.8), parent=torso)
    part_sphere(c, "Hero_PauldR", 0.20, 12, m_obsidian, loc=(0.42, 0, 0.48), scale=(1.1, 0.9, 0.8), parent=torso)
    cape = make_empty(c, "Hero_CapePiv", loc=(0, 0.24, 0.52), parent=torso)
    part_box(c, "Hero_Cape", (0.74, 0.08, 1.15), m_crimson_cloth, loc=(0, 0.14, -0.52), parent=cape, bevel=0.03)
    # Legs
    leg_l = make_empty(c, "Hero_LegL", loc=(-0.18, 0, 0.72), parent=root)
    part_cone(c, "Hero_BootL", 0.13, 0.15, 0.72, 10, m_obsidian, loc=(0, 0, -0.36), parent=leg_l)
    leg_r = make_empty(c, "Hero_LegR", loc=(0.18, 0, 0.72), parent=root)
    part_cone(c, "Hero_BootR", 0.13, 0.15, 0.72, 10, m_obsidian, loc=(0, 0, -0.36), parent=leg_r)
    # Arms + Held 3D Blood Scythe!
    arm_l = make_empty(c, "Hero_ArmL", loc=(-0.44, 0, 0.44), parent=torso)
    part_cone(c, "Hero_GauntL", 0.11, 0.13, 0.58, 10, m_obsidian, loc=(0, -0.10, -0.26), rot=(math.radians(22), 0, 0), parent=arm_l)
    arm_r = make_empty(c, "Hero_ArmR", loc=(0.44, 0, 0.44), parent=torso)
    part_cone(c, "Hero_GauntR", 0.11, 0.13, 0.58, 10, m_obsidian, loc=(0, -0.14, -0.24), rot=(math.radians(32), 0, 0), parent=arm_r)
    part_cone(c, "Hero_ScythePole", 0.045, 0.055, 1.95, 10, m_obsidian, loc=(0.06, -0.42, 0.05), rot=(math.radians(65), 0, 0), parent=arm_r)
    part_arc(c, "Hero_ScytheBlade", 0.58, 0.11, 115.0, m_eye_red, loc=(0.06, -1.15, 0.35), rot=(math.radians(25), math.radians(90), 0), parent=arm_r)
    animate_biped(root, torso, arm_l, arm_r, leg_l, leg_r, cape, base_yaw=50.0, stride_deg=36.0, bob=0.10)
    jobs.append((c, "sheet_hero.png", 112, 112, 3.1))

    # =========================================================================
    # 2. SKELETON GHOUL WARRIOR (Hunched Ribcage + Skull + Butcher Cleaver)
    # =========================================================================
    c = bpy.data.collections.new("Enemy_Ghoul")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Ghoul_Root")
    torso = make_empty(c, "Ghoul_Torso", loc=(0, 0, 0.78), parent=root)
    part_cone(c, "Ghoul_Spine", 0.22, 0.32, 0.65, 10, m_ghoul_flesh, loc=(0, 0, 0.20), parent=torso)
    for rz in [0.12, 0.26, 0.40]:
        part_box(c, f"Ghoul_Rib_{rz}", (0.54, 0.38, 0.06), m_bone, loc=(0, -0.04, rz), parent=torso, bevel=0.02)
    part_sphere(c, "Ghoul_Skull", 0.27, 14, m_bone, loc=(0, -0.14, 0.70), scale=(0.92, 1.05, 1.0), parent=torso)
    part_box(c, "Ghoul_Jaw", (0.26, 0.24, 0.14), m_bone, loc=(0, -0.20, 0.50), parent=torso, bevel=0.03)
    part_sphere(c, "Ghoul_EyeL", 0.06, 8, m_eye_red, loc=(-0.10, -0.37, 0.70), parent=torso)
    part_sphere(c, "Ghoul_EyeR", 0.06, 8, m_eye_red, loc=(0.10, -0.37, 0.70), parent=torso)
    shroud = make_empty(c, "Ghoul_ShroudP", loc=(0, 0.18, 0.42), parent=torso)
    part_box(c, "Ghoul_Shroud", (0.58, 0.07, 0.78), m_cloth_dark, loc=(0, 0.10, -0.32), parent=shroud, bevel=0.02)
    leg_l = make_empty(c, "Ghoul_LegL", loc=(-0.17, 0, 0.68), parent=root)
    part_cone(c, "Ghoul_BoneLegL", 0.09, 0.12, 0.68, 8, m_bone, loc=(0, 0, -0.34), parent=leg_l)
    leg_r = make_empty(c, "Ghoul_LegR", loc=(0.17, 0, 0.68), parent=root)
    part_cone(c, "Ghoul_BoneLegR", 0.09, 0.12, 0.68, 8, m_bone, loc=(0, 0, -0.34), parent=leg_r)
    arm_l = make_empty(c, "Ghoul_ArmL", loc=(-0.36, -0.05, 0.42), parent=torso)
    part_cone(c, "Ghoul_ClawL", 0.08, 0.10, 0.58, 8, m_ghoul_flesh, loc=(0, -0.16, -0.22), rot=(math.radians(40), 0, 0), parent=arm_l)
    arm_r = make_empty(c, "Ghoul_ArmR", loc=(0.36, -0.05, 0.42), parent=torso)
    part_cone(c, "Ghoul_ClawR", 0.08, 0.10, 0.58, 8, m_ghoul_flesh, loc=(0, -0.16, -0.22), rot=(math.radians(40), 0, 0), parent=arm_r)
    part_box(c, "Ghoul_Cleaver", (0.07, 0.72, 0.28), m_rust, loc=(0.04, -0.58, -0.25), rot=(math.radians(25), 0, 0), parent=arm_r, bevel=0.02)
    part_box(c, "Ghoul_CleaverEdge", (0.08, 0.68, 0.06), m_eye_red, loc=(0.04, -0.58, -0.38), rot=(math.radians(25), 0, 0), parent=arm_r, bevel=0.01)
    animate_biped(root, torso, arm_l, arm_r, leg_l, leg_r, shroud, base_yaw=54.0, stride_deg=40.0, bob=0.12)
    jobs.append((c, "sheet_ghoul.png", 96, 96, 2.8))

    # =========================================================================
    # 3. GIANT CRIMSON VAMPIRE BAT (Full 3D Wing-Flap Cycle + Sonic Dive Bite!)
    # =========================================================================
    c = bpy.data.collections.new("Enemy_Bat")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Bat_Root")
    body = make_empty(c, "Bat_Body", loc=(0, 0, 1.05), parent=root)
    part_sphere(c, "Bat_Torso", 0.36, 14, m_bat_fur, loc=(0, 0, 0), scale=(0.95, 1.25, 0.9), parent=body)
    part_sphere(c, "Bat_Head", 0.26, 14, m_bat_fur, loc=(0, -0.38, 0.16), parent=body)
    part_cone(c, "Bat_EarL", 0.10, 0.01, 0.36, 6, m_bat_mem, loc=(-0.15, -0.35, 0.42), rot=(0, math.radians(-18), 0), parent=body)
    part_cone(c, "Bat_EarR", 0.10, 0.01, 0.36, 6, m_bat_mem, loc=(0.15, -0.35, 0.42), rot=(0, math.radians(18), 0), parent=body)
    part_sphere(c, "Bat_EyeL", 0.065, 8, m_eye_red, loc=(-0.10, -0.60, 0.20), parent=body)
    part_sphere(c, "Bat_EyeR", 0.065, 8, m_eye_red, loc=(0.10, -0.60, 0.20), parent=body)
    part_cone(c, "Bat_FangL", 0.035, 0.005, 0.14, 6, m_bone, loc=(-0.07, -0.58, 0.02), rot=(math.radians(180), 0, 0), parent=body)
    part_cone(c, "Bat_FangR", 0.035, 0.005, 0.14, 6, m_bone, loc=(0.07, -0.58, 0.02), rot=(math.radians(180), 0, 0), parent=body)
    wing_l = part_wing(c, "Bat_WingL", -1, 1.25, 0.85, m_obsidian, m_bat_mem, body)
    wing_r = part_wing(c, "Bat_WingR",  1, 1.25, 0.85, m_obsidian, m_bat_mem, body)
    for f in range(1, 7):
        ph = ((f - 1) / 6.0) * math.tau
        flap = math.sin(ph) * 48.0
        kf(root, f, loc=(0, 0, -math.sin(ph) * 0.18), rot_deg=(0, 0, 42.0))
        kf(wing_l, f, rot_deg=(0, flap, -math.cos(ph) * 12.0))
        kf(wing_r, f, rot_deg=(0, -flap, math.cos(ph) * 12.0))
    for idx in range(6):
        f = 7 + idx
        lunge_y = -0.28 if idx in (2, 3) else (0.15 if idx < 2 else 0.0)
        flap = -52.0 if idx < 2 else (45.0 if idx in (2, 3) else 0.0)
        kf(root, f, loc=(0, lunge_y, 0.12 if idx < 2 else -0.10), rot_deg=(18 if idx in (2,3) else -12, 0, 42.0))
        kf(wing_l, f, rot_deg=(0, flap, -15 if idx in (2,3) else 10))
        kf(wing_r, f, rot_deg=(0, -flap, 15 if idx in (2,3) else -10))
    jobs.append((c, "sheet_bat.png", 96, 96, 3.1))

    # =========================================================================
    # 4. DARK CULTIST MAGE (Occult Hood + Robes + Skull Staff + Arcane Orb!)
    # =========================================================================
    c = bpy.data.collections.new("Enemy_Mage")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Mage_Root")
    torso = make_empty(c, "Mage_Torso", loc=(0, 0, 0.88), parent=root)
    part_cone(c, "Mage_Robe", 0.56, 0.28, 1.35, 14, m_purple_robe, loc=(0, 0, -0.10), parent=torso)
    part_box(c, "Mage_GoldStole", (0.24, 0.36, 0.95), m_gold, loc=(0, -0.16, 0.02), parent=torso, bevel=0.02)
    part_cone(c, "Mage_Hood", 0.35, 0.03, 0.72, 12, m_purple_robe, loc=(0, 0, 0.82), rot=(math.radians(-14), 0, 0), parent=torso)
    part_sphere(c, "Mage_VoidFace", 0.22, 12, m_obsidian, loc=(0, -0.08, 0.68), parent=torso)
    part_sphere(c, "Mage_EyeL", 0.06, 8, m_eye_violet, loc=(-0.09, -0.28, 0.69), parent=torso)
    part_sphere(c, "Mage_EyeR", 0.06, 8, m_eye_violet, loc=(0.09, -0.28, 0.69), parent=torso)
    leg_l = make_empty(c, "Mage_LegL", loc=(-0.15, 0, 0.4), parent=root)
    leg_r = make_empty(c, "Mage_LegR", loc=(0.15, 0, 0.4), parent=root)
    arm_l = make_empty(c, "Mage_ArmL", loc=(-0.38, 0, 0.40), parent=torso)
    part_cone(c, "Mage_SleeveL", 0.16, 0.10, 0.55, 10, m_purple_robe, loc=(0, -0.16, -0.18), rot=(math.radians(45), 0, 0), parent=arm_l)
    orb = part_sphere(c, "Mage_CastOrb", 0.18, 12, m_eye_violet, loc=(0, -0.45, -0.22), parent=arm_l)
    arm_r = make_empty(c, "Mage_ArmR", loc=(0.38, 0, 0.40), parent=torso)
    part_cone(c, "Mage_SleeveR", 0.16, 0.10, 0.55, 10, m_purple_robe, loc=(0, -0.16, -0.18), rot=(math.radians(45), 0, 0), parent=arm_r)
    part_cone(c, "Mage_Staff", 0.045, 0.055, 1.85, 10, m_obsidian, loc=(0.05, -0.35, 0.18), rot=(math.radians(15), 0, 0), parent=arm_r)
    part_sphere(c, "Mage_StaffGem", 0.20, 12, m_eye_violet, loc=(0.05, -0.58, 1.05), parent=arm_r)
    animate_biped(root, torso, arm_l, arm_r, leg_l, leg_r, None, base_yaw=50.0, stride_deg=18.0, bob=0.14, slash_style="cast")
    for f in range(1, 13):
        sc = 1.65 if f in (9, 10) else (0.85 + 0.15 * math.sin(f))
        kf(orb, f, scale=(sc, sc, sc))
    jobs.append((c, "sheet_mage.png", 104, 104, 3.0))

    # =========================================================================
    # 5. ARMORED CRIMSON HELLHOUND (Quadruped Gallop Cycle + Pounce Lunge!)
    # =========================================================================
    c = bpy.data.collections.new("Enemy_Hellhound")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Hound_Root")
    body = make_empty(c, "Hound_Body", loc=(0, 0, 0.72), parent=root)
    part_sphere(c, "Hound_Chest", 0.40, 14, m_hound_hide, loc=(0, -0.24, 0.08), scale=(0.92, 1.15, 0.98), parent=body)
    part_sphere(c, "Hound_Haunch", 0.34, 14, m_hound_hide, loc=(0, 0.32, 0.04), scale=(0.88, 1.1, 0.92), parent=body)
    part_cone(c, "Hound_Collar", 0.42, 0.40, 0.22, 12, m_obsidian, loc=(0, -0.44, 0.22), rot=(math.radians(55), 0, 0), parent=body)
    for sy in [-0.28, 0.0, 0.26]:
        part_cone(c, f"Hound_Spine_{sy}", 0.08, 0.01, 0.34, 6, m_eye_fire, loc=(0, sy, 0.46), rot=(math.radians(-18), 0, 0), parent=body)
    # Wolf Head & Snout
    part_sphere(c, "Hound_Head", 0.28, 14, m_hound_hide, loc=(0, -0.64, 0.36), parent=body)
    part_cone(c, "Hound_Snout", 0.20, 0.10, 0.44, 10, m_obsidian, loc=(0, -0.92, 0.30), rot=(math.radians(82), 0, 0), parent=body)
    part_sphere(c, "Hound_EyeL", 0.065, 8, m_eye_fire, loc=(-0.14, -0.80, 0.44), parent=body)
    part_sphere(c, "Hound_EyeR", 0.065, 8, m_eye_fire, loc=(0.14, -0.80, 0.44), parent=body)
    part_cone(c, "Hound_Tail", 0.08, 0.01, 0.62, 8, m_eye_fire, loc=(0, 0.68, 0.22), rot=(math.radians(-55), 0, 0), parent=body)
    fl = make_empty(c, "Hound_FL", loc=(-0.24, -0.32, 0.62), parent=root)
    fr = make_empty(c, "Hound_FR", loc=( 0.24, -0.32, 0.62), parent=root)
    bl = make_empty(c, "Hound_BL", loc=(-0.22,  0.34, 0.62), parent=root)
    br = make_empty(c, "Hound_BR", loc=( 0.22,  0.34, 0.62), parent=root)
    for nm, lp in [("FL", fl), ("FR", fr), ("BL", bl), ("BR", br)]:
        part_cone(c, f"Hound_Leg_{nm}", 0.10, 0.13, 0.64, 8, m_obsidian, loc=(0, 0, -0.32), parent=lp)
    # Quadruped Gallop (1..6) + Ferocious Lunge (7..12)
    for f in range(1, 7):
        ph = ((f - 1) / 6.0) * math.tau
        s = math.sin(ph)
        kf(root, f, loc=(0, 0, abs(s)*0.14), rot_deg=(s * 9.0, 0, 58.0))
        kf(fl, f, rot_deg=(s * 42.0, 0, 0))
        kf(fr, f, rot_deg=(math.sin(ph + 0.5) * 42.0, 0, 0))
        kf(bl, f, rot_deg=(-s * 42.0, 0, 0))
        kf(br, f, rot_deg=(-math.sin(ph + 0.5) * 42.0, 0, 0))
    for idx in range(6):
        f = 7 + idx
        leap = 0.26 if idx in (2, 3) else (-0.08 if idx < 2 else 0.0)
        pitch = -18.0 if idx < 2 else (16.0 if idx in (2, 3) else 0.0)
        kf(root, f, loc=(0, 0, leap), rot_deg=(pitch, 0, 58.0))
        fg = 48.0 if idx in (2, 3) else -25.0
        kf(fl, f, rot_deg=(fg, 0, 0)); kf(fr, f, rot_deg=(fg, 0, 0))
        kf(bl, f, rot_deg=(-fg, 0, 0)); kf(br, f, rot_deg=(-fg, 0, 0))
    jobs.append((c, "sheet_hellhound.png", 104, 104, 2.9))

    # =========================================================================
    # 6. PLAGUE EXPLODER ABOMINATION (Pulsing Toxic Pustules + Violent Swell!)
    # =========================================================================
    c = bpy.data.collections.new("Enemy_Exploder")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Exp_Root")
    torso = make_empty(c, "Exp_Torso", loc=(0, 0, 0.82), parent=root)
    belly = part_sphere(c, "Exp_Belly", 0.56, 16, m_plague_flesh, loc=(0, 0, 0.14), scale=(1.08, 1.05, 0.96), parent=torso)
    part_sphere(c, "Exp_Head", 0.24, 12, m_bone, loc=(0, -0.34, 0.64), parent=torso)
    part_sphere(c, "Exp_EyeL", 0.06, 8, m_toxic_boil, loc=(-0.09, -0.54, 0.66), parent=torso)
    part_sphere(c, "Exp_EyeR", 0.06, 8, m_toxic_boil, loc=(0.09, -0.54, 0.66), parent=torso)
    boils = []
    for bi, (bx, by, bz, br) in enumerate([(-0.36, -0.25, 0.35, 0.22), (0.38, -0.20, 0.28, 0.25), (0.0, -0.46, 0.18, 0.20), (-0.25, 0.30, 0.42, 0.24), (0.28, 0.26, 0.46, 0.21)]):
        boils.append(part_sphere(c, f"Exp_Boil_{bi}", br, 12, m_toxic_boil, loc=(bx, by, bz), parent=torso))
    leg_l = make_empty(c, "Exp_LegL", loc=(-0.24, 0, 0.58), parent=root)
    part_cone(c, "Exp_StumpL", 0.16, 0.18, 0.58, 10, m_plague_flesh, loc=(0, 0, -0.29), parent=leg_l)
    leg_r = make_empty(c, "Exp_LegR", loc=(0.24, 0, 0.58), parent=root)
    part_cone(c, "Exp_StumpR", 0.16, 0.18, 0.58, 10, m_plague_flesh, loc=(0, 0, -0.29), parent=leg_r)
    arm_l = make_empty(c, "Exp_ArmL", loc=(-0.54, 0, 0.32), parent=torso)
    part_cone(c, "Exp_ClubL", 0.14, 0.16, 0.56, 10, m_plague_flesh, loc=(0, -0.10, -0.26), parent=arm_l)
    arm_r = make_empty(c, "Exp_ArmR", loc=(0.54, 0, 0.32), parent=torso)
    part_cone(c, "Exp_ClubR", 0.14, 0.16, 0.56, 10, m_plague_flesh, loc=(0, -0.10, -0.26), parent=arm_r)
    animate_biped(root, torso, arm_l, arm_r, leg_l, leg_r, None, base_yaw=48.0, stride_deg=26.0, bob=0.08)
    for f in range(1, 13):
        swell = (1.0 + 0.12 * math.sin(f * 1.4)) if f <= 6 else (1.0 + 0.28 * math.sin((f - 7) / 5.0 * math.pi))
        kf(belly, f, scale=(1.08 * swell, 1.05 * swell, 0.96 * swell))
        for bi, b_ob in enumerate(boils):
            bs = swell * (1.0 + 0.18 * math.sin(f * 2.1 + bi))
            kf(b_ob, f, scale=(bs, bs, bs))
    jobs.append((c, "sheet_exploder.png", 104, 104, 2.9))

    # =========================================================================
    # 7. BONE DREAD-KNIGHT TANK (Horned Helm + Tower Shield + Runed Greatsword!)
    # =========================================================================
    c = bpy.data.collections.new("Enemy_Knight")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Knight_Root")
    torso = make_empty(c, "Knight_Torso", loc=(0, 0, 0.92), parent=root)
    part_box(c, "Knight_Plate", (0.86, 0.56, 0.86), m_obsidian, loc=(0, 0, 0.26), parent=torso, bevel=0.08)
    part_box(c, "Knight_GoldTrim", (0.90, 0.58, 0.10), m_gold, loc=(0, 0, 0.38), parent=torso, bevel=0.02)
    part_sphere(c, "Knight_PauldL", 0.30, 12, m_obsidian, loc=(-0.56, 0, 0.56), parent=torso)
    part_sphere(c, "Knight_PauldR", 0.30, 12, m_obsidian, loc=( 0.56, 0, 0.56), parent=torso)
    part_cone(c, "Knight_Helm", 0.30, 0.26, 0.52, 12, m_obsidian, loc=(0, 0, 0.92), parent=torso)
    part_box(c, "Knight_Visor", (0.34, 0.08, 0.09), m_eye_fire, loc=(0, -0.26, 0.92), parent=torso, bevel=0.01)
    part_cone(c, "Knight_HornL", 0.10, 0.01, 0.56, 8, m_bone, loc=(-0.34, 0, 1.15), rot=(0, math.radians(-38), 0), parent=torso)
    part_cone(c, "Knight_HornR", 0.10, 0.01, 0.56, 8, m_bone, loc=( 0.34, 0, 1.15), rot=(0, math.radians( 38), 0), parent=torso)
    cape = make_empty(c, "Knight_CapeP", loc=(0, 0.28, 0.62), parent=torso)
    part_box(c, "Knight_Cape", (0.86, 0.08, 1.18), m_crimson_cloth, loc=(0, 0.12, -0.52), parent=cape, bevel=0.03)
    leg_l = make_empty(c, "Knight_LegL", loc=(-0.24, 0, 0.80), parent=root)
    part_box(c, "Knight_GreaveL", (0.28, 0.30, 0.80), m_obsidian, loc=(0, 0, -0.40), parent=leg_l, bevel=0.05)
    leg_r = make_empty(c, "Knight_LegR", loc=(0.24, 0, 0.80), parent=root)
    part_box(c, "Knight_GreaveR", (0.28, 0.30, 0.80), m_obsidian, loc=(0, 0, -0.40), parent=leg_r, bevel=0.05)
    # Left Arm: Gothic Tower Shield!
    arm_l = make_empty(c, "Knight_ArmL", loc=(-0.58, 0, 0.46), parent=torso)
    part_box(c, "Knight_Shield", (0.14, 0.72, 1.18), m_obsidian, loc=(-0.14, -0.26, -0.18), rot=(0, 0, math.radians(18)), parent=arm_l, bevel=0.04)
    part_box(c, "Knight_ShieldCross", (0.16, 0.14, 0.88), m_gold, loc=(-0.15, -0.27, -0.18), rot=(0, 0, math.radians(18)), parent=arm_l, bevel=0.01)
    # Right Arm: Colossal Runed Greatsword!
    arm_r = make_empty(c, "Knight_ArmR", loc=(0.58, 0, 0.46), parent=torso)
    part_cone(c, "Knight_GauntR", 0.15, 0.17, 0.62, 10, m_obsidian, loc=(0, -0.14, -0.26), rot=(math.radians(32), 0, 0), parent=arm_r)
    part_box(c, "Knight_Guard", (0.52, 0.14, 0.14), m_gold, loc=(0.04, -0.44, -0.10), parent=arm_r, bevel=0.02)
    part_cone(c, "Knight_Blade", 0.18, 0.02, 1.55, 4, m_silver, loc=(0.04, -0.82, 0.52), rot=(math.radians(32), 0, 0), parent=arm_r)
    part_cone(c, "Knight_RuneCore", 0.08, 0.01, 1.20, 4, m_eye_red, loc=(0.04, -0.78, 0.46), rot=(math.radians(32), 0, 0), parent=arm_r)
    animate_biped(root, torso, arm_l, arm_r, leg_l, leg_r, cape, base_yaw=48.0, stride_deg=26.0, bob=0.07)
    jobs.append((c, "sheet_knight.png", 120, 120, 3.6))

    # =========================================================================
    # 8. CROWNED VAMPIRE LORD END-BOSS (Demonic Wings + Floating Blood Crown + Greatsword!)
    # =========================================================================
    c = bpy.data.collections.new("Enemy_Boss")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Boss_Root")
    torso = make_empty(c, "Boss_Torso", loc=(0, 0, 1.15), parent=root)
    part_cone(c, "Boss_Armor", 0.44, 0.58, 1.05, 14, m_obsidian, loc=(0, 0, 0.28), parent=torso)
    part_cone(c, "Boss_Robe", 0.72, 0.42, 1.05, 16, m_crimson_cloth, loc=(0, 0.04, -0.35), parent=torso)
    # High Gothic Collar + Pale Vampire Head + Floating Golden Blood Crown!
    part_cone(c, "Boss_Collar", 0.32, 0.58, 0.48, 12, m_crimson_cloth, loc=(0, 0.12, 0.88), parent=torso)
    part_sphere(c, "Boss_Head", 0.28, 16, m_bone, loc=(0, -0.04, 0.98), parent=torso)
    part_sphere(c, "Boss_EyeL", 0.07, 8, m_eye_red, loc=(-0.11, -0.29, 1.00), parent=torso)
    part_sphere(c, "Boss_EyeR", 0.07, 8, m_eye_red, loc=(0.11, -0.29, 1.00), parent=torso)
    crown = make_empty(c, "Boss_CrownP", loc=(0, -0.02, 1.36), parent=torso)
    for ci in range(5):
        ca = (ci / 5.0) * math.tau
        part_cone(c, f"Boss_CrownSpike_{ci}", 0.06, 0.005, 0.28, 6, m_gold, loc=(math.cos(ca)*0.22, math.sin(ca)*0.22, 0.08), parent=crown)
    part_sphere(c, "Boss_CrownRuby", 0.11, 10, m_eye_red, loc=(0, 0, 0.12), parent=crown)
    # Massive Articulated Vampire Wings!
    bwing_l = part_wing(c, "Boss_WingL", -1, 1.75, 1.35, m_obsidian, m_crimson_cloth, torso)
    bwing_r = part_wing(c, "Boss_WingR",  1, 1.75, 1.35, m_obsidian, m_crimson_cloth, torso)
    bwing_l.location = (-0.25, 0.22, 0.58)
    bwing_r.location = ( 0.25, 0.22, 0.58)
    leg_l = make_empty(c, "Boss_LegL", loc=(-0.22, 0, 0.85), parent=root)
    part_cone(c, "Boss_BootL", 0.15, 0.18, 0.85, 10, m_obsidian, loc=(0, 0, -0.42), parent=leg_l)
    leg_r = make_empty(c, "Boss_LegR", loc=(0.22, 0, 0.85), parent=root)
    part_cone(c, "Boss_BootR", 0.15, 0.18, 0.85, 10, m_obsidian, loc=(0, 0, -0.42), parent=leg_r)
    arm_l = make_empty(c, "Boss_ArmL", loc=(-0.58, 0, 0.58), parent=torso)
    part_cone(c, "Boss_GauntL", 0.14, 0.16, 0.68, 10, m_obsidian, loc=(0, -0.16, -0.26), rot=(math.radians(38), 0, 0), parent=arm_l)
    boss_orb = part_sphere(c, "Boss_BloodSphere", 0.24, 14, m_eye_red, loc=(0, -0.52, -0.28), parent=arm_l)
    arm_r = make_empty(c, "Boss_ArmR", loc=(0.58, 0, 0.58), parent=torso)
    part_cone(c, "Boss_GauntR", 0.14, 0.16, 0.68, 10, m_obsidian, loc=(0, -0.16, -0.26), rot=(math.radians(38), 0, 0), parent=arm_r)
    part_box(c, "Boss_Guard", (0.64, 0.16, 0.16), m_gold, loc=(0.04, -0.48, -0.06), parent=arm_r, bevel=0.02)
    part_cone(c, "Boss_BloodSword", 0.22, 0.02, 1.85, 4, m_eye_red, loc=(0.04, -0.95, 0.68), rot=(math.radians(32), 0, 0), parent=arm_r)
    part_cone(c, "Boss_SteelCore", 0.25, 0.03, 1.72, 4, m_silver, loc=(0.04, -0.92, 0.64), rot=(math.radians(32), 0, 0), parent=arm_r)
    animate_biped(root, torso, arm_l, arm_r, leg_l, leg_r, None, base_yaw=46.0, stride_deg=22.0, bob=0.16)
    for f in range(1, 13):
        ph = ((f - 1) / 6.0) * math.tau
        wf = math.sin(ph) * 28.0 if f <= 6 else (-38.0 if f in (7,8) else (36.0 if f in (9,10) else 0.0))
        kf(bwing_l, f, rot_deg=(0, wf, -10))
        kf(bwing_r, f, rot_deg=(0, -wf, 10))
        kf(crown, f, loc=(0, -0.02, 1.36 + math.sin(ph)*0.06), rot_deg=(0, 0, f * 30.0))
        osc = 1.55 if f in (9, 10) else (0.85 + 0.15 * math.cos(ph))
        kf(boss_orb, f, scale=(osc, osc, osc))
    jobs.append((c, "sheet_boss.png", 160, 160, 4.7))

    # =========================================================================
    # RENDER ALL 8 SHEETS (6 cols x 2 rows = 12 frames each) & STITCH VIA NUMPY!
    # =========================================================================
    scene = bpy.context.scene
    tmp_dir = tempfile.mkdtemp(prefix="bv_sheets_")

    for col, out_name, fw, fh, ortho in jobs:
        for other in scene.collection.children:
            if other.name == "StudioRig":
                other.hide_render = False
            else:
                other.hide_render = (other != col)

        cam_d.ortho_scale = ortho
        scene.render.resolution_x = fw
        scene.render.resolution_y = fh

        # 2 rows x 6 cols RGBA float32 buffer (Blender images load bottom-to-top, so flipud!)
        sheet = np.zeros((fh * 2, fw * 6, 4), dtype=np.float32)

        for f in range(1, 13):
            scene.frame_set(f)
            fpath = os.path.join(tmp_dir, f"tmp_{f:02d}.png")
            scene.render.filepath = fpath
            bpy.ops.render.render(write_still=True)

            img = bpy.data.images.load(fpath)
            px = np.array(img.pixels[:], dtype=np.float32).reshape((fh, fw, 4))
            bpy.data.images.remove(img)
            px = np.flipud(px) # Top-to-bottom for PNG grid

            row = 0 if f <= 6 else 1
            col_i = (f - 1) % 6
            y0, y1 = row * fh, (row + 1) * fh
            x0, x1 = col_i * fw, (col_i + 1) * fw
            sheet[y0:y1, x0:x1, :] = px

        # Save stitched 6x2 SpriteSheet via Blender Image API!
        out_img = bpy.data.images.new("SheetOut", width=fw * 6, height=fh * 2, alpha=True)
        out_img.pixels[:] = np.flipud(sheet).ravel().tolist()
        out_img.filepath_raw = os.path.join(OUT_DIR, out_name)
        out_img.file_format = 'PNG'
        out_img.save()
        bpy.data.images.remove(out_img)
        print(f"SAVED_SHEET: {out_name} ({fw*6}x{fh*2}, 12 frames)")

    # Arrange all 8 animated 3D rigs in a clean gallery in the .blend file!
    for idx, (col, *_r) in enumerate(jobs):
        col.hide_render = False
        r_ob = [o for o in col.objects if o.parent is None]
        gx = (idx % 4) * 4.2 - 6.3
        gy = -(idx // 4) * 4.2 + 2.1
        for o in r_ob:
            for f in range(1, 13):
                scene.frame_set(f)
                o.location.x = gx
                o.location.y = gy
                o.keyframe_insert(data_path="location", frame=f)

    scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"SAVED_ANIM_BLEND: {BLEND_OUT}")
    print("ALL_ANIMATED_CHARACTERS_DONE")

if __name__ == "__main__":
    build_all_characters()
