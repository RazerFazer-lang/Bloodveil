"""
Bloodveil 3D Animated Weapons & Elemental/Blood VFX Pipeline (Blender 5.2)
- Models & animates 13 multi-frame 3D weapons, projectiles & explosive spell VFX:
  1. vfx_scythe_slash_sheet.png    (6 frames, 160x160)
  2. vfx_blood_dagger_sheet.png    (6 frames, 96x96)
  3. vfx_soul_blade_sheet.png      (6 frames, 96x96)
  4. vfx_frost_bolt_sheet.png      (6 frames, 96x96)
  5. vfx_plague_flask_sheet.png    (6 frames, 96x96)
  6. vfx_bone_skull_sheet.png      (6 frames, 96x96)
  7. vfx_enemy_bolt_sheet.png      (6 frames, 80x80)
  8. vfx_hellfire_nova_sheet.png   (8 frames, 192x192)
  9. vfx_lightning_strike_sheet.png(6 frames, 192x192)
 10. vfx_blood_explosion_sheet.png (8 frames, 192x192)
 11. vfx_frost_shatter_sheet.png   (8 frames, 192x192)
 12. vfx_plague_burst_sheet.png    (8 frames, 192x192)
 13. vfx_boss_aoe_rune_sheet.png   (6 frames, 192x192)
- Stitches horizontal 1-row RGBA SpriteSheets via NumPy + saves 'bloodveil_weapons_and_vfx.blend'!
"""
import os
import math
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector

OUT_DIR = r"C:\Users\nicoh\.gemini\antigravity\scratch\bloodveil\assets\blender_renders"
BLEND_OUT = r"C:\Users\nicoh\.gemini\antigravity\scratch\bloodveil\blender\bloodveil_weapons_and_vfx.blend"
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
    scene.view_settings.exposure = 0.20
    scene.frame_start = 1
    scene.frame_end = 8

    world = bpy.data.worlds.new("VFXWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.08, 0.04, 0.12, 1.0)
        bg.inputs[1].default_value = 0.45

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

    add_light("Key", (3.5, -4.0, 5.5), (40, 0, 42), (1.0, 0.92, 0.85), 340.0, 4.5)
    add_light("Rim", (-4.0, 3.8, 5.0), (46, 0, -135), (0.50, 0.75, 1.0), 280.0, 4.0)

    cam_d = bpy.data.cameras.new("VFXCam")
    cam_d.type = 'ORTHO'
    cam_d.ortho_scale = 3.2
    cam_o = bpy.data.objects.new("VFXCam", cam_d)
    studio.objects.link(cam_o)
    scene.camera = cam_o
    return cam_o, cam_d

def make_mat(name, col, metallic=0.0, rough=0.35, emit_col=None, emit_str=0.0):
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

def part_box(col, name, size, mat, loc=(0,0,0), rot=(0,0,0), parent=None, bevel=0.03):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    return link_mesh(col, name, bm, mat, loc, rot, (1,1,1), parent)

def part_cone(col, name, r1, r2, depth, segs, mat, loc=(0,0,0), rot=(0,0,0), parent=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    return link_mesh(col, name, bm, mat, loc, rot, (1,1,1), parent)

def part_sphere(col, name, rad, segs, mat, loc=(0,0,0), scale=(1,1,1), parent=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(6, segs//2), radius=rad)
    return link_mesh(col, name, bm, mat, loc, (0,0,0), scale, parent)

def part_torus(col, name, major_r, minor_r, arc_deg, mat, loc=(0,0,0), rot=(0,0,0), taper=True, parent=None):
    bm = bmesh.new()
    segs = 24
    rsegs = 10
    half = math.radians(arc_deg) * 0.5
    rings = []
    for i in range(segs + 1):
        t = i / float(segs)
        ang = -half + t * 2.0 * half
        mr = max(0.008, minor_r * (math.sin(t * math.pi) if taper else 1.0))
        c = Vector((math.cos(ang)*major_r, math.sin(ang)*major_r, 0))
        rad_v = Vector((math.cos(ang), math.sin(ang), 0))
        up_v = Vector((0, 0, 1))
        ring = [bm.verts.new(c + rad_v*(math.cos(j/rsegs*math.tau)*mr*1.4) + up_v*(math.sin(j/rsegs*math.tau)*mr*0.5)) for j in range(rsegs)]
        rings.append(ring)
    for i in range(segs):
        for j in range(rsegs):
            j2 = (j + 1) % rsegs
            bm.faces.new((rings[i][j], rings[i+1][j], rings[i+1][j2], rings[i][j2]))
    return link_mesh(col, name, bm, mat, loc, rot, (1,1,1), parent)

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

def build_all_vfx():
    clear_scene()
    cam_o, cam_d = setup_studio()

    m_obsidian = make_mat("VFX_Obsidian", (0.09, 0.08, 0.13), metallic=0.92, rough=0.24)
    m_silver = make_mat("VFX_Silver", (0.80, 0.84, 0.92), metallic=0.96, rough=0.16)
    m_gold = make_mat("VFX_Gold", (0.92, 0.68, 0.18), metallic=0.95, rough=0.22)
    m_bone = make_mat("VFX_Bone", (0.82, 0.78, 0.68), metallic=0.05, rough=0.45)
    m_glass = make_mat("VFX_Glass", (0.65, 0.88, 0.92), metallic=0.25, rough=0.08)

    m_blood = make_mat("VFX_Blood", (0.78, 0.01, 0.04), metallic=0.2, rough=0.14, emit_col=(0.98, 0.02, 0.06), emit_str=2.3)
    m_hot_core = make_mat("VFX_WhiteHot", (0.98, 0.48, 0.05), metallic=0.2, rough=0.2, emit_col=(1.0, 0.52, 0.06), emit_str=1.7)
    m_fire = make_mat("VFX_Fire", (0.85, 0.10, 0.01), metallic=0.15, rough=0.2, emit_col=(0.98, 0.14, 0.02), emit_str=1.6)
    m_lightning = make_mat("VFX_Bolt", (0.95, 0.65, 0.06), metallic=0.3, rough=0.15, emit_col=(1.0, 0.72, 0.08), emit_str=1.5)
    m_frost = make_mat("VFX_Frost", (0.14, 0.76, 1.0), metallic=0.2, rough=0.08, emit_col=(0.20, 0.85, 1.0), emit_str=2.2)
    m_plague = make_mat("VFX_Plague", (0.15, 0.92, 0.20), emit_col=(0.20, 0.98, 0.25), emit_str=2.2)
    m_soul = make_mat("VFX_Soul", (0.62, 0.08, 1.0), emit_col=(0.72, 0.14, 1.0), emit_str=2.3)
    m_void = make_mat("VFX_Void", (0.82, 0.06, 0.65), emit_col=(0.95, 0.10, 0.75), emit_str=2.4)

    jobs = [] # (col, filename, num_frames, fw, fh, ortho, cam_mode)

    # 1. SCYTHE SLASH SWEEP (6 frames: 3D Blood Scythe sweeping + growing crimson crescent + blood drops!)
    c = bpy.data.collections.new("VFX_ScytheSlash")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Slash_Root")
    scythe_piv = make_empty(c, "Slash_ScythePiv", loc=(-0.35, 0, 0), parent=root)
    part_cone(c, "Slash_Pole", 0.05, 0.06, 1.45, 10, m_obsidian, loc=(0.65, 0, 0.05), rot=(0, math.radians(90), 0), parent=scythe_piv)
    part_torus(c, "Slash_Blade", 0.55, 0.12, 110.0, m_silver, loc=(1.10, -0.22, 0.06), rot=(0, 0, math.radians(-35)), parent=scythe_piv)
    cres = part_torus(c, "Slash_Crescent", 1.15, 0.26, 148.0, m_blood, loc=(-0.28, 0, 0), parent=root)
    edge = part_torus(c, "Slash_Edge", 1.26, 0.11, 140.0, m_silver, loc=(-0.28, 0, 0.05), parent=root)
    drops = [part_sphere(c, f"Slash_Drop_{i}", 0.10, 8, m_blood, parent=root) for i in range(5)]
    for f in range(1, 7):
        t = (f - 1) / 5.0
        ang = -72.0 + t * 144.0
        kf(scythe_piv, f, rot_deg=(0, 0, ang))
        sc = 0.55 + math.sin(t * math.pi) * 0.60 if f < 6 else 0.75
        kf(cres, f, rot_deg=(0, 0, -25.0 + t * 50.0), scale=(sc, sc, sc))
        kf(edge, f, rot_deg=(0, 0, -20.0 + t * 40.0), scale=(sc, sc, sc))
        for di, d in enumerate(drops):
            da = math.radians(-50 + di * 25 + t * 30)
            dr = 0.85 + t * (0.55 + di * 0.1)
            ds = max(0.05, math.sin(t * math.pi) * 1.2)
            kf(d, f, loc=(-0.25 + math.cos(da)*dr, math.sin(da)*dr, 0.08), scale=(ds, ds, ds))
    jobs.append((c, "vfx_scythe_slash_sheet.png", 6, 160, 160, 3.2, "top_flat"))

    # 2. BLOOD DAGGER SPIN/PULSE (6 frames, pointing +X with spinning blood aura rings!)
    c = bpy.data.collections.new("VFX_BloodDagger")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Dag_Root")
    dag = make_empty(c, "Dag_Body", parent=root)
    part_cone(c, "Dag_Blade", 0.24, 0.01, 1.55, 4, m_silver, loc=(0.50, 0, 0), rot=(0, math.radians(90), 0), parent=dag)
    part_cone(c, "Dag_BloodCore", 0.13, 0.01, 1.25, 4, m_blood, loc=(0.42, 0, 0.04), rot=(0, math.radians(90), 0), parent=dag)
    part_box(c, "Dag_Guard", (0.16, 0.72, 0.14), m_gold, loc=(-0.26, 0, 0), parent=dag)
    part_cone(c, "Dag_Grip", 0.09, 0.08, 0.58, 10, m_obsidian, loc=(-0.60, 0, 0), rot=(0, math.radians(90), 0), parent=dag)
    part_sphere(c, "Dag_Pommel", 0.17, 10, m_blood, loc=(-0.95, 0, 0), parent=dag)
    ring1 = part_torus(c, "Dag_Wake1", 0.34, 0.055, 290.0, m_blood, rot=(0, math.radians(90), 0), parent=root)
    ring2 = part_torus(c, "Dag_Wake2", 0.24, 0.045, 260.0, m_blood, rot=(0, math.radians(90), 0), parent=root)
    for f in range(1, 7):
        ph = ((f - 1) / 6.0) * 360.0
        kf(dag, f, rot_deg=(ph, 0, 0))
        kf(ring1, f, loc=(-0.15 - ((f-1)%3)*0.22, 0, 0), rot_deg=(ph * 1.5, 90, 0))
        kf(ring2, f, loc=(-0.55 - ((f)%3)*0.22, 0, 0), rot_deg=(-ph * 1.5, 90, 0))
    jobs.append((c, "vfx_blood_dagger_sheet.png", 6, 96, 96, 2.8, "top_flat"))

    # 3. SOUL ORBITAL RUNEBLADE (6 frames: orbiting violet soul wisps!)
    c = bpy.data.collections.new("VFX_SoulBlade")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Soul_Root")
    part_cone(c, "Soul_Blade", 0.28, 0.01, 1.72, 4, m_soul, loc=(0, 0.44, 0), rot=(math.radians(-90), 0, 0), parent=root)
    part_cone(c, "Soul_Steel", 0.31, 0.02, 1.62, 4, m_silver, loc=(0, 0.40, -0.04), rot=(math.radians(-90), 0, 0), parent=root)
    part_box(c, "Soul_Guard", (0.86, 0.18, 0.16), m_obsidian, loc=(0, -0.44, 0), parent=root)
    part_sphere(c, "Soul_Pommel", 0.19, 10, m_soul, loc=(0, -0.96, 0), parent=root)
    wisps = [part_sphere(c, f"Soul_Wisp_{i}", 0.13, 10, m_soul, parent=root) for i in range(3)]
    for f in range(1, 7):
        ph = ((f - 1) / 6.0) * math.tau
        sc = 1.0 + 0.08 * math.sin(ph)
        kf(root, f, scale=(sc, sc, sc))
        for wi, w in enumerate(wisps):
            a = ph + (math.tau / 3.0) * wi
            kf(w, f, loc=(math.cos(a)*0.68, math.sin(a)*0.85, math.sin(a*2)*0.15))
    jobs.append((c, "vfx_soul_blade_sheet.png", 6, 96, 96, 2.9, "top_flat"))

    # 4. FROST CROSSBOW SPEAR (6 frames: spinning ice spear + frost crystal wake!)
    c = bpy.data.collections.new("VFX_FrostBolt")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Frost_Root")
    bolt = make_empty(c, "Frost_Spear", parent=root)
    part_cone(c, "Frost_Tip", 0.30, 0.01, 1.45, 6, m_frost, loc=(0.55, 0, 0), rot=(0, math.radians(90), 0), parent=bolt)
    part_cone(c, "Frost_Shaft", 0.09, 0.08, 1.25, 8, m_silver, loc=(-0.35, 0, 0), rot=(0, math.radians(90), 0), parent=bolt)
    shards = [part_cone(c, f"Frost_Shard_{i}", 0.11, 0.01, 0.32, 5, m_frost, parent=root) for i in range(4)]
    for f in range(1, 7):
        ph = ((f - 1) / 6.0) * math.tau
        kf(bolt, f, rot_deg=(math.degrees(ph), 0, 0))
        for si, sh in enumerate(shards):
            a = ph + (math.tau / 4.0) * si
            kf(sh, f, loc=(-0.25 - si*0.18, math.cos(a)*0.38, math.sin(a)*0.38), rot_deg=(si*45 + f*30, 60, 0))
    jobs.append((c, "vfx_frost_bolt_sheet.png", 6, 96, 96, 2.8, "top_flat"))

    # 5. PLAGUE FLASK TUMBLE (6 frames: end-over-end 360° throw + escaping acid bubbles!)
    c = bpy.data.collections.new("VFX_PlagueFlask")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Plague_Root")
    flask = make_empty(c, "Plague_Bottle", parent=root)
    part_sphere(c, "Plague_Glass", 0.62, 16, m_glass, loc=(0, 0, -0.12), parent=flask)
    part_sphere(c, "Plague_Acid", 0.52, 14, m_plague, loc=(0, 0, -0.18), parent=flask)
    part_cone(c, "Plague_Neck", 0.22, 0.25, 0.42, 12, m_obsidian, loc=(0, 0, 0.52), parent=flask)
    bubs = [part_sphere(c, f"Plague_Bub_{i}", 0.14, 10, m_plague, parent=root) for i in range(4)]
    for f in range(1, 7):
        ph = ((f - 1) / 6.0) * math.tau
        kf(flask, f, rot_deg=(0, math.degrees(ph), 20))
        for bi, b in enumerate(bubs):
            a = ph + bi * 1.57
            kf(b, f, loc=(math.cos(a)*0.78, math.sin(a)*0.78, 0.2))
    jobs.append((c, "vfx_plague_flask_sheet.png", 6, 96, 96, 2.6, "front_34"))

    # 6. CURSED BONE SKULL CHATTER (6 frames: snapping jaw bite + blazing eye flames!)
    c = bpy.data.collections.new("VFX_BoneSkull")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Skull_Root")
    part_sphere(c, "Skull_Head", 0.64, 16, m_bone, loc=(0, 0, 0.22), scale=(0.95, 1.05, 1.0), parent=root)
    jaw = make_empty(c, "Skull_JawP", loc=(0, -0.10, -0.15), parent=root)
    part_box(c, "Skull_Jaw", (0.64, 0.52, 0.36), m_bone, loc=(0, -0.18, -0.18), parent=jaw, bevel=0.07)
    el = part_sphere(c, "Skull_EyeL", 0.19, 10, m_soul, loc=(-0.25, -0.56, 0.18), parent=root)
    er = part_sphere(c, "Skull_EyeR", 0.19, 10, m_soul, loc=( 0.25, -0.56, 0.18), parent=root)
    part_cone(c, "Skull_HornL", 0.13, 0.02, 0.68, 8, m_obsidian, loc=(-0.54, 0, 0.68), rot=(0, math.radians(-36), 0), parent=root)
    part_cone(c, "Skull_HornR", 0.13, 0.02, 0.68, 8, m_obsidian, loc=( 0.54, 0, 0.68), rot=(0, math.radians( 36), 0), parent=root)
    for f in range(1, 7):
        ph = ((f - 1) / 6.0) * math.tau
        bite = abs(math.sin(ph)) * 32.0
        kf(jaw, f, rot_deg=(bite, 0, 0))
        kf(root, f, loc=(0, 0, math.sin(ph)*0.10), rot_deg=(0, 0, math.sin(ph)*10.0))
        es = 1.0 + 0.35 * abs(math.sin(ph))
        kf(el, f, scale=(es, es, es)); kf(er, f, scale=(es, es, es))
    jobs.append((c, "vfx_bone_skull_sheet.png", 6, 96, 96, 2.6, "front_34"))

    # 7. ENEMY OCCULT VOID BOLT (6 frames: dark orb + 2 counter-rotating runic rings!)
    c = bpy.data.collections.new("VFX_EnemyBolt")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Void_Root")
    core = part_sphere(c, "Void_Core", 0.48, 14, m_obsidian, parent=root)
    aura = part_sphere(c, "Void_Aura", 0.38, 12, m_void, loc=(0, -0.14, 0), parent=root)
    vr1 = part_torus(c, "Void_Ring1", 0.72, 0.07, 360.0, m_void, taper=False, parent=root)
    vr2 = part_torus(c, "Void_Ring2", 0.72, 0.07, 360.0, m_soul, taper=False, parent=root)
    for f in range(1, 7):
        a = ((f - 1) / 6.0) * 360.0
        kf(vr1, f, rot_deg=(45, a, a * 0.5))
        kf(vr2, f, rot_deg=(-45, -a, a))
        sc = 0.92 + 0.16 * math.sin(math.radians(a))
        kf(core, f, scale=(sc, sc, sc)); kf(aura, f, scale=(sc*1.1, sc*1.1, sc*1.1))
    jobs.append((c, "vfx_enemy_bolt_sheet.png", 6, 80, 80, 2.3, "front_34"))

    # =========================================================================
    # Helper for Radial 3D Burst Explosions (8 frames, 192x192, 3/4 top-down!)
    # =========================================================================
    def build_radial_explosion(col_name, out_name, mat_main, mat_accent, num_spikes=12, spike_h=1.35):
        c_ex = bpy.data.collections.new(col_name)
        bpy.context.scene.collection.children.link(c_ex)
        rt = make_empty(c_ex, f"{col_name}_Root")
        flash = part_sphere(c_ex, f"{col_name}_Core", 0.65, 16, mat_accent, parent=rt)
        ring = part_torus(c_ex, f"{col_name}_Wave", 1.0, 0.14, 360.0, mat_main, taper=False, parent=rt)
        spikes = []
        globules = []
        for i in range(num_spikes):
            ang = (i / float(num_spikes)) * math.tau
            sp = part_cone(c_ex, f"{col_name}_Spike_{i}", 0.22, 0.01, spike_h, 6, mat_main if i%2==0 else mat_accent, parent=rt)
            spikes.append((sp, ang))
            gl = part_sphere(c_ex, f"{col_name}_Glob_{i}", 0.16, 10, mat_main, parent=rt)
            globules.append((gl, ang + 0.25))

        for f in range(1, 9):
            t = (f - 1) / 7.0 # 0.0 -> 1.0
            # Core flash peaks at frame 2 then collapses
            cs = max(0.01, (1.35 if f <= 2 else (1.0 - t) * 1.1))
            kf(flash, f, scale=(cs, cs, cs))
            # Shockwave ring expands smoothly & thins out
            rs = 0.25 + t * 1.55
            rz = max(0.02, (1.0 - t * 0.88))
            kf(ring, f, scale=(rs, rs, rz))
            # 3D Spikes erupt outward and decay
            for sp, ang in spikes:
                dist = 0.20 + pow(t, 0.65) * 1.25
                ss = max(0.02, math.sin(min(1.0, t * 1.15) * math.pi) * 1.15)
                kf(sp, f, loc=(math.cos(ang)*dist, math.sin(ang)*dist, ss * 0.25),
                   rot_deg=(math.degrees(math.sin(ang))*0.6, -math.degrees(math.cos(ang))*0.6, math.degrees(ang)),
                   scale=(ss, ss, ss))
            for gl, ang in globules:
                dist = 0.35 + t * 1.55
                gz = math.sin(t * math.pi) * 0.85
                gs = max(0.02, (1.0 - t * 0.85))
                kf(gl, f, loc=(math.cos(ang)*dist, math.sin(ang)*dist, gz), scale=(gs, gs, gs))
        jobs.append((c_ex, out_name, 8, 192, 192, 3.8, "top_34"))

    # 8. HELLFIRE NOVA (8 frames - fiery crimson-orange + dark magma spikes!)
    build_radial_explosion("VFX_HellfireNova", "vfx_hellfire_nova_sheet.png", m_fire, m_obsidian, 12, 1.45)
    # 10. BLOOD EXPLOSION (8 frames)
    build_radial_explosion("VFX_BloodExplosion", "vfx_blood_explosion_sheet.png", m_blood, m_obsidian, 14, 1.35)
    # 11. FROST SHATTER COMBO (8 frames)
    build_radial_explosion("VFX_FrostShatter", "vfx_frost_shatter_sheet.png", m_frost, m_silver, 12, 1.55)
    # 12. PLAGUE BURST (8 frames)
    build_radial_explosion("VFX_PlagueBurst", "vfx_plague_burst_sheet.png", m_plague, m_soul, 10, 1.15)

    # 9. LIGHTNING STRIKE (6 frames: Jagged 3D Branched Sky-Bolt + Ground Shockwave!)
    c = bpy.data.collections.new("VFX_Lightning")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Bolt_Root")
    segs = []
    zz_pts = [(0.15, 2.4), (-0.22, 1.7), (0.24, 1.0), (-0.16, 0.4), (0.0, -0.2)]
    for i in range(len(zz_pts) - 1):
        x0, z0 = zz_pts[i]
        x1, z1 = zz_pts[i+1]
        dx, dz = x1 - x0, z1 - z0
        ln = math.hypot(dx, dz)
        ang = math.atan2(dx, -dz)
        s_ob = part_cone(c, f"Bolt_Seg_{i}", 0.14, 0.10, ln + 0.1, 6, m_lightning,
                         loc=((x0+x1)*0.5, 0, (z0+z1)*0.5), rot=(0, ang, 0), parent=root)
        segs.append(s_ob)
    b_ring = part_torus(c, "Bolt_GroundWave", 0.95, 0.12, 360.0, m_lightning, loc=(0, 0, -0.2), taper=False, parent=root)
    b_core = part_sphere(c, "Bolt_Impact", 0.55, 14, m_hot_core, loc=(0, 0, -0.15), parent=root)
    for f in range(1, 7):
        t = (f - 1) / 5.0
        thick = 1.35 if f in (2, 3) else max(0.05, 1.0 - t)
        for si, s_ob in enumerate(segs):
            jit = 0.08 * math.sin(f * 3.1 + si * 2.0)
            kf(s_ob, f, scale=(thick, thick, 1.0))
        rs = 0.25 + t * 1.45
        kf(b_ring, f, scale=(rs, rs, max(0.05, 1.0 - t)))
        cs = 1.25 if f == 2 else max(0.02, 1.0 - t)
        kf(b_core, f, scale=(cs, cs, cs))
    jobs.append((c, "vfx_lightning_strike_sheet.png", 6, 192, 192, 4.2, "front_34"))

    # 13. BOSS AOE RUNE WARNING CIRCLE (6 frames: Rotating 3D Blood-Hexagram on Ground!)
    c = bpy.data.collections.new("VFX_BossRune")
    bpy.context.scene.collection.children.link(c)
    root = make_empty(c, "Rune_Root")
    outer_r = part_torus(c, "Rune_Outer", 1.35, 0.08, 360.0, m_blood, taper=False, parent=root)
    inner_r = part_torus(c, "Rune_Inner", 0.95, 0.06, 360.0, m_gold, taper=False, parent=root)
    for i in range(6):
        a1 = (i / 6.0) * math.tau
        a2 = ((i + 2) % 6 / 6.0) * math.tau
        p1 = Vector((math.cos(a1)*1.28, math.sin(a1)*1.28, 0))
        p2 = Vector((math.cos(a2)*1.28, math.sin(a2)*1.28, 0))
        mid = (p1 + p2) * 0.5
        diff = p2 - p1
        part_box(c, f"Rune_Line_{i}", (diff.length, 0.07, 0.05), m_blood,
                 loc=(mid.x, mid.y, 0.02), rot=(0, 0, math.atan2(diff.y, diff.x)), parent=root, bevel=0.01)
    for f in range(1, 7):
        ang = ((f - 1) / 6.0) * 60.0
        pulse = 1.0 + 0.07 * math.sin(((f - 1) / 6.0) * math.tau)
        kf(root, f, rot_deg=(0, 0, ang), scale=(pulse, pulse, 1.0))
        kf(inner_r, f, rot_deg=(0, 0, -ang * 2.0))
    jobs.append((c, "vfx_boss_aoe_rune_sheet.png", 6, 192, 192, 3.3, "top_34"))

    # =========================================================================
    # RENDER ALL 13 HORIZONTAL SPRITE SHEETS & STITCH VIA NUMPY!
    # =========================================================================
    scene = bpy.context.scene
    tmp_dir = tempfile.mkdtemp(prefix="bv_vfx_")

    for col, out_name, nframes, fw, fh, ortho, cmode in jobs:
        for other in scene.collection.children:
            if other.name == "StudioRig":
                other.hide_render = False
            else:
                other.hide_render = (other != col)

        if cmode == "top_flat":
            cam_o.location = (0.0, 0.0, 8.0)
            cam_o.rotation_euler = (0.0, 0.0, 0.0)
        elif cmode == "front_34":
            cam_o.location = (0.0, -7.2, 3.8)
            cam_o.rotation_euler = (math.radians(62), 0.0, 0.0)
        else:
            cam_o.location = (0.0, -5.8, 5.8)
            cam_o.rotation_euler = (math.radians(45), 0.0, 0.0)

        cam_d.ortho_scale = ortho
        scene.render.resolution_x = fw
        scene.render.resolution_y = fh

        sheet = np.zeros((fh, fw * nframes, 4), dtype=np.float32)
        for f in range(1, nframes + 1):
            scene.frame_set(f)
            fpath = os.path.join(tmp_dir, f"vfx_{f:02d}.png")
            scene.render.filepath = fpath
            bpy.ops.render.render(write_still=True)

            img = bpy.data.images.load(fpath)
            px = np.array(img.pixels[:], dtype=np.float32).reshape((fh, fw, 4))
            bpy.data.images.remove(img)
            px = np.flipud(px)
            sheet[0:fh, (f - 1) * fw : f * fw, :] = px

        out_img = bpy.data.images.new("VFXOut", width=fw * nframes, height=fh, alpha=True)
        out_img.pixels[:] = np.flipud(sheet).ravel().tolist()
        out_img.filepath_raw = os.path.join(OUT_DIR, out_name)
        out_img.file_format = 'PNG'
        out_img.save()
        bpy.data.images.remove(out_img)
        print(f"SAVED_VFX_SHEET: {out_name} ({fw*nframes}x{fh}, {nframes} frames)")

    # Unhide all 13 animated VFX in a gallery grid for the editable .blend file!
    for idx, (col, *_r) in enumerate(jobs):
        col.hide_render = False
        r_ob = [o for o in col.objects if o.parent is None]
        gx = (idx % 4) * 4.5 - 6.75
        gy = -(idx // 4) * 4.5 + 4.5
        for o in r_ob:
            for f in range(1, 9):
                scene.frame_set(f)
                o.location.x += gx if f == 1 else 0.0
                o.location.y += gy if f == 1 else 0.0
                if o.animation_data and o.animation_data.action:
                    o.location = (gx, gy, o.location.z)
                    o.keyframe_insert(data_path="location", frame=f)
                elif f == 1:
                    o.location = (gx, gy, o.location.z)

    scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"SAVED_VFX_BLEND: {BLEND_OUT}")
    print("ALL_ANIMATED_VFX_DONE")

if __name__ == "__main__":
    build_all_vfx()
