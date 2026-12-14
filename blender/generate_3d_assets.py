"""
Bloodveil 3D Blender 5.2 PBR Asset Pipeline
Models, shades, lights, and renders 16 true 3D Dark Fantasy weapons, pickups & props
into transparent RGBA PNGs for Godot 4.8, AND saves an organized editable .blend file!
"""
import os
import math
import bpy
import bmesh
from mathutils import Vector, Euler

OUT_DIR = r"C:\Users\nicoh\.gemini\antigravity\scratch\bloodveil\assets\blender_renders"
BLEND_OUT = r"C:\Users\nicoh\.gemini\antigravity\scratch\bloodveil\blender\bloodveil_weapons_and_props.blend"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def setup_render_and_studio():
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 16
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.exposure = 0.15

    # World dark violet-crimson subtle ambient
    world = bpy.data.worlds.new("GothicStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.08, 0.04, 0.12, 1.0)
        bg.inputs[1].default_value = 0.45

    # Studio Lights Collection (always visible during renders)
    studio_col = bpy.data.collections.new("StudioRig")
    scene.collection.children.link(studio_col)

    def add_light(name, ltype, loc, rot_deg, color, energy, size=3.0):
        ld = bpy.data.lights.new(name, type=ltype)
        ld.color = color
        ld.energy = energy
        if ltype == 'AREA':
            ld.size = size
        ob = bpy.data.objects.new(name, ld)
        ob.location = loc
        ob.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        studio_col.objects.link(ob)
        return ob

    # Warm gothic key light + cool moonlight rim + crimson under-fill!
    add_light("KeyLight", 'AREA', (4.0, -4.0, 5.5), (42, 0, 45), (1.0, 0.88, 0.78), 320.0, 4.0)
    add_light("MoonRim", 'AREA', (-4.5, 4.0, 4.5), (50, 0, -135), (0.45, 0.68, 1.0), 260.0, 3.5)
    add_light("BloodFill", 'AREA', (0.0, -5.0, -1.5), (105, 0, 0), (1.0, 0.14, 0.25), 110.0, 5.0)

    # Orthographic Camera
    cam_d = bpy.data.cameras.new("RenderCam")
    cam_d.type = 'ORTHO'
    cam_d.ortho_scale = 3.2
    cam_o = bpy.data.objects.new("RenderCam", cam_d)
    studio_col.objects.link(cam_o)
    scene.camera = cam_o
    return cam_o, cam_d

def make_mat(name, base_color, metallic=0.0, roughness=0.4, emission_color=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission_color and emission_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = (*emission_color, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat

def new_col(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c

def add_mesh_obj(col, name, mesh, mat, loc=(0,0,0), rot=(0,0,0), scale=(1,1,1)):
    ob = bpy.data.objects.new(name, mesh)
    ob.location = loc
    ob.rotation_euler = rot
    ob.scale = scale
    if mat:
        ob.data.materials.append(mat)
    col.objects.link(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob

def make_box(col, name, size, mat, loc=(0,0,0), rot=(0,0,0), bevel=0.03):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    return add_mesh_obj(col, name, m, mat, loc, rot)

def make_cyl(col, name, r1, r2, depth, segs, mat, loc=(0,0,0), rot=(0,0,0)):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    return add_mesh_obj(col, name, m, mat, loc, rot)

def make_sphere(col, name, rad, segs, mat, loc=(0,0,0), scale=(1,1,1)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=segs//2, radius=rad)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    return add_mesh_obj(col, name, m, mat, loc, (0,0,0), scale)

def make_torus_arc(col, name, major_r, minor_r, arc_deg, segs, mat, loc=(0,0,0), rot=(0,0,0), taper=True):
    bm = bmesh.new()
    rings = []
    half_arc = math.radians(arc_deg) * 0.5
    ring_segs = 10
    for i in range(segs + 1):
        t = i / float(segs)
        ang = -half_arc + t * (2.0 * half_arc)
        # Taper ends to razor-sharp tips!
        rad_scale = math.sin(t * math.pi) if taper else 1.0
        mr = max(0.008, minor_r * rad_scale)
        center = Vector((math.cos(ang) * major_r, math.sin(ang) * major_r, 0.0))
        radial = Vector((math.cos(ang), math.sin(ang), 0.0))
        up = Vector((0.0, 0.0, 1.0))
        ring = []
        for j in range(ring_segs):
            a2 = (j / float(ring_segs)) * math.tau
            # Flatten blade profile slightly
            p = center + radial * (math.cos(a2) * mr * 1.45) + up * (math.sin(a2) * mr * 0.45)
            ring.append(bm.verts.new(p))
        rings.append(ring)
    for i in range(segs):
        for j in range(ring_segs):
            j2 = (j + 1) % ring_segs
            bm.faces.new((rings[i][j], rings[i+1][j], rings[i+1][j2], rings[i][j2]))
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    return add_mesh_obj(col, name, m, mat, loc, rot)

def render_collection(col, cam_o, cam_d, filename, res_x, res_y, ortho_scale=3.0, cam_mode="top_34"):
    # Hide all non-studio collections except col
    for c in bpy.context.scene.collection.children:
        if c.name == "StudioRig":
            c.hide_render = False
        else:
            c.hide_render = (c != col)

    if cam_mode == "top_flat":
        cam_o.location = (0.0, 0.0, 8.0)
        cam_o.rotation_euler = (0.0, 0.0, 0.0)
    elif cam_mode == "front_34":
        cam_o.location = (0.0, -7.2, 4.2)
        cam_o.rotation_euler = (math.radians(60), 0.0, 0.0)
    else: # top_34
        cam_o.location = (0.0, -5.5, 6.2)
        cam_o.rotation_euler = (math.radians(42), 0.0, 0.0)

    cam_d.ortho_scale = ortho_scale
    scene = bpy.context.scene
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.filepath = os.path.join(OUT_DIR, filename)
    bpy.ops.render.render(write_still=True)
    print(f"RENDERED_3D: {filename} ({res_x}x{res_y})")

def build_all_assets():
    clear_scene()
    cam_o, cam_d = setup_render_and_studio()

    # Shared PBR Materials
    m_obsidian = make_mat("ObsidianSteel", (0.09, 0.08, 0.13), metallic=0.92, roughness=0.26)
    m_silver = make_mat("GothicSilver", (0.76, 0.79, 0.88), metallic=0.96, roughness=0.18)
    m_gold = make_mat("AgedGold", (0.88, 0.65, 0.20), metallic=0.95, roughness=0.24)
    m_wood = make_mat("DarkOak", (0.14, 0.07, 0.05), metallic=0.0, roughness=0.72)
    m_stone = make_mat("GothicStone", (0.24, 0.22, 0.28), metallic=0.05, roughness=0.82)
    m_bone = make_mat("CursedBone", (0.82, 0.78, 0.68), metallic=0.05, roughness=0.45)
    m_blood_glow = make_mat("BloodGlow", (0.72, 0.01, 0.04), metallic=0.25, roughness=0.14, emission_color=(0.95, 0.02, 0.05), emission_strength=2.2)
    m_soul_glow = make_mat("SoulViolet", (0.55, 0.05, 0.92), metallic=0.3, roughness=0.12, emission_color=(0.68, 0.08, 1.0), emission_strength=2.1)
    m_frost_glow = make_mat("FrostCrystal", (0.12, 0.72, 0.98), metallic=0.15, roughness=0.08, emission_color=(0.18, 0.82, 1.0), emission_strength=2.0)
    m_plague_glow = make_mat("PlagueAcid", (0.12, 0.85, 0.18), metallic=0.05, roughness=0.12, emission_color=(0.18, 0.95, 0.22), emission_strength=2.0)
    m_fire_glow = make_mat("BrazierFire", (0.98, 0.32, 0.02), metallic=0.0, roughness=0.2, emission_color=(1.0, 0.35, 0.04), emission_strength=2.5)
    m_heal_glow = make_mat("HealEmerald", (0.08, 0.85, 0.42), metallic=0.1, roughness=0.1, emission_color=(0.12, 0.92, 0.48), emission_strength=2.0)
    m_glass = make_mat("FlaskGlass", (0.65, 0.85, 0.90), metallic=0.2, roughness=0.06)

    assets_to_render = []

    # 1. BLOOD DAGGER (pointing +X for Projectile rotation!)
    c = new_col("Weapon_BloodDagger")
    make_cyl(c, "Blade", 0.24, 0.01, 1.55, 4, m_silver, loc=(0.55, 0, 0), rot=(0, math.radians(90), 0))
    make_cyl(c, "BloodCore", 0.12, 0.01, 1.25, 4, m_blood_glow, loc=(0.48, 0, 0.04), rot=(0, math.radians(90), 0))
    make_box(c, "Crossguard", (0.16, 0.72, 0.14), m_gold, loc=(-0.22, 0, 0), bevel=0.02)
    make_cyl(c, "Grip", 0.09, 0.08, 0.65, 10, m_obsidian, loc=(-0.60, 0, 0), rot=(0, math.radians(90), 0))
    make_sphere(c, "RubyPommel", 0.17, 12, m_blood_glow, loc=(-0.98, 0, 0))
    assets_to_render.append((c, "weapon_blood_dagger.png", 96, 96, 2.7, "top_flat"))

    # 2. SOUL ORBITAL RUNEBLADE (vertical floating spectral greatsword)
    c = new_col("Weapon_SoulBlade")
    make_cyl(c, "SoulBlade", 0.26, 0.01, 1.75, 4, m_soul_glow, loc=(0, 0.45, 0), rot=(math.radians(-90), 0, 0))
    make_cyl(c, "SteelEdge", 0.30, 0.02, 1.65, 4, m_silver, loc=(0, 0.42, -0.04), rot=(math.radians(-90), 0, 0))
    make_box(c, "Guard", (0.88, 0.18, 0.16), m_obsidian, loc=(0, -0.45, 0), bevel=0.03)
    make_cyl(c, "Hilt", 0.09, 0.09, 0.52, 10, m_gold, loc=(0, -0.78, 0), rot=(math.radians(90), 0, 0))
    make_sphere(c, "Orb", 0.18, 12, m_soul_glow, loc=(0, -1.08, 0))
    assets_to_render.append((c, "weapon_soul_blade.png", 96, 96, 2.9, "top_flat"))

    # 3. FROST CROSSBOW BOLT (pointing +X)
    c = new_col("Weapon_FrostBolt")
    make_cyl(c, "IceTip", 0.28, 0.01, 1.4, 6, m_frost_glow, loc=(0.60, 0, 0), rot=(0, math.radians(90), 0))
    make_cyl(c, "Shaft", 0.08, 0.07, 1.3, 8, m_silver, loc=(-0.30, 0, 0), rot=(0, math.radians(90), 0))
    make_box(c, "Fletch1", (0.45, 0.55, 0.04), m_frost_glow, loc=(-0.75, 0, 0), rot=(0, 0, math.radians(15)), bevel=0.01)
    assets_to_render.append((c, "weapon_frost_bolt.png", 96, 96, 2.8, "top_flat"))

    # 4. PLAGUE ALCHEMIST FLASK
    c = new_col("Weapon_PlagueFlask")
    make_sphere(c, "GlassBody", 0.68, 18, m_glass, loc=(0, -0.15, 0))
    make_sphere(c, "AcidCore", 0.56, 16, m_plague_glow, loc=(0, -0.22, 0))
    make_cyl(c, "Neck", 0.22, 0.26, 0.45, 14, m_obsidian, loc=(0, 0.55, 0), rot=(math.radians(90), 0, 0))
    make_cyl(c, "Cork", 0.18, 0.22, 0.26, 12, m_wood, loc=(0, 0.85, 0), rot=(math.radians(90), 0, 0))
    make_sphere(c, "Bubble", 0.15, 10, m_plague_glow, loc=(0.25, 0.25, 0.35))
    assets_to_render.append((c, "weapon_plague_flask.png", 96, 96, 2.4, "front_34"))

    # 5. CURSED BONE SKULL (Bone Summon Homing Projectile)
    c = new_col("Weapon_BoneSkull")
    make_sphere(c, "Cranium", 0.68, 18, m_bone, loc=(0, 0, 0.18), scale=(0.95, 1.05, 1.0))
    make_box(c, "Jaw", (0.68, 0.55, 0.42), m_bone, loc=(0, -0.25, -0.35), bevel=0.08)
    make_sphere(c, "EyeL", 0.18, 12, m_soul_glow, loc=(-0.26, -0.58, 0.14))
    make_sphere(c, "EyeR", 0.18, 12, m_soul_glow, loc=(0.26, -0.58, 0.14))
    make_cyl(c, "HornL", 0.14, 0.02, 0.72, 10, m_obsidian, loc=(-0.56, -0.05, 0.68), rot=(0, math.radians(-35), 0))
    make_cyl(c, "HornR", 0.14, 0.02, 0.72, 10, m_obsidian, loc=(0.56, -0.05, 0.68), rot=(0, math.radians(35), 0))
    assets_to_render.append((c, "weapon_bone_skull.png", 96, 96, 2.5, "front_34"))

    # 6. CRIMSON SLASH ARC (3D Beveled Energy Crescent facing +X!)
    c = new_col("Weapon_SlashArc")
    make_torus_arc(c, "CrimsonArc", 1.12, 0.26, 145.0, 24, m_blood_glow, loc=(-0.25, 0, 0), taper=True)
    make_torus_arc(c, "SilverEdge", 1.24, 0.12, 138.0, 24, m_silver, loc=(-0.25, 0, 0.06), taper=True)
    assets_to_render.append((c, "weapon_slash_arc.png", 160, 160, 3.1, "top_flat"))

    # 7. CRIMSON BLOOD SCYTHE (Icon / Hero Weapon showcase - blade mounted cleanly into ruby collar!)
    c = new_col("Weapon_CrimsonScythe")
    make_cyl(c, "Pole", 0.07, 0.09, 2.55, 12, m_obsidian, loc=(-0.22, -0.15, 0), rot=(math.radians(90), 0, math.radians(-16)))
    make_box(c, "GoldCollar", (0.32, 0.24, 0.24), m_gold, loc=(0.12, 1.02, 0), rot=(0, 0, math.radians(-16)), bevel=0.03)
    make_sphere(c, "RubyMount", 0.18, 12, m_blood_glow, loc=(0.14, 1.06, 0.08))
    make_torus_arc(c, "ScytheBlade", 0.98, 0.20, 118.0, 22, m_silver, loc=(0.16, 0.12, 0), rot=(0, 0, math.radians(38)), taper=True)
    make_torus_arc(c, "ScytheBloodEdge", 1.05, 0.11, 112.0, 22, m_blood_glow, loc=(0.19, 0.14, 0.05), rot=(0, 0, math.radians(38)), taper=True)
    assets_to_render.append((c, "weapon_scythe_icon.png", 128, 128, 3.6, "top_flat"))

    # 8. GOTHIC BOSS TREASURE CHEST
    c = new_col("Prop_BossChest")
    make_box(c, "ChestBase", (1.65, 1.05, 0.78), m_wood, loc=(0, 0, 0), bevel=0.05)
    make_cyl(c, "ChestLid", 0.54, 0.54, 1.68, 16, m_obsidian, loc=(0, 0, 0.45), rot=(0, math.radians(90), 0))
    for bx in [-0.72, 0.0, 0.72]:
        make_box(c, f"GoldBand_{bx}", (0.14, 1.14, 1.02), m_gold, loc=(bx, 0, 0.22), bevel=0.02)
    make_box(c, "GlowSeam", (1.56, 1.12, 0.12), m_blood_glow, loc=(0, 0, 0.42), bevel=0.01)
    make_sphere(c, "LockGem", 0.18, 12, m_blood_glow, loc=(0, -0.58, 0.36))
    assets_to_render.append((c, "prop_boss_chest.png", 128, 128, 2.7, "front_34"))

    # 9. BLOOD SHRINE ALTAR (with floating glowing chalice!)
    c = new_col("Prop_BloodShrine")
    make_box(c, "Step1", (1.7, 1.4, 0.25), m_stone, loc=(0, 0, -0.75), bevel=0.04)
    make_box(c, "Pedestal", (1.05, 0.9, 1.05), m_stone, loc=(0, 0, -0.10), bevel=0.05)
    make_box(c, "RuneBand", (1.10, 0.95, 0.12), m_blood_glow, loc=(0, 0, 0.28), bevel=0.02)
    make_cyl(c, "ChaliceStem", 0.16, 0.08, 0.45, 12, m_gold, loc=(0, 0, 0.68))
    make_cyl(c, "ChaliceCup", 0.12, 0.38, 0.42, 16, m_gold, loc=(0, 0, 1.02))
    make_sphere(c, "BloodOrb", 0.30, 16, m_blood_glow, loc=(0, 0, 1.32))
    assets_to_render.append((c, "prop_blood_shrine.png", 128, 128, 3.1, "front_34"))

    # 10. HEALING FOUNTAIN BASIN
    c = new_col("Prop_HealingFountain")
    make_cyl(c, "Base", 0.95, 0.72, 0.42, 16, m_stone, loc=(0, 0, -0.58))
    make_cyl(c, "Column", 0.42, 0.48, 0.65, 12, m_stone, loc=(0, 0, -0.08))
    make_cyl(c, "Bowl", 0.65, 1.12, 0.48, 18, m_stone, loc=(0, 0, 0.42))
    make_cyl(c, "Pool", 0.92, 0.92, 0.12, 18, m_heal_glow, loc=(0, 0, 0.64))
    make_sphere(c, "HealDrop", 0.22, 14, m_heal_glow, loc=(0, 0, 1.05))
    assets_to_render.append((c, "prop_healing_fountain.png", 128, 128, 3.0, "front_34"))

    # 11. GOTHIC FLUTED CATHEDRAL PILLAR
    c = new_col("Prop_GothicPillar")
    make_box(c, "Plinth", (1.35, 1.35, 0.45), m_stone, loc=(0, 0, -1.25), bevel=0.06)
    make_cyl(c, "Shaft", 0.48, 0.44, 2.15, 12, m_stone, loc=(0, 0, 0.0))
    make_cyl(c, "CrimsonRing", 0.52, 0.52, 0.14, 16, m_blood_glow, loc=(0, 0, 0.85))
    make_box(c, "Capital", (1.42, 1.42, 0.42), m_stone, loc=(0, 0, 1.22), bevel=0.06)
    make_box(c, "GoldTrim", (1.46, 1.46, 0.08), m_gold, loc=(0, 0, 1.02), bevel=0.02)
    assets_to_render.append((c, "prop_pillar.png", 128, 192, 3.5, "front_34"))

    # 12. GOTHIC GRAVESTONE
    c = new_col("Prop_Gravestone")
    make_box(c, "Base", (1.45, 0.78, 0.34), m_stone, loc=(0, 0, -0.82), bevel=0.05)
    make_box(c, "Slab", (1.05, 0.38, 1.42), m_stone, loc=(0, 0, 0.0), bevel=0.08)
    make_cyl(c, "TopArch", 0.52, 0.52, 0.38, 16, m_stone, loc=(0, 0, 0.68), rot=(math.radians(90), 0, 0))
    make_box(c, "CrossV", (0.14, 0.44, 0.82), m_obsidian, loc=(0, -0.04, 0.15), bevel=0.02)
    make_box(c, "CrossH", (0.52, 0.44, 0.14), m_obsidian, loc=(0, -0.04, 0.32), bevel=0.02)
    assets_to_render.append((c, "prop_gravestone.png", 128, 148, 2.8, "front_34"))

    # 13. WROUGHT-IRON TORCH BRAZIER
    c = new_col("Prop_TorchBrazier")
    make_cyl(c, "Foot", 0.58, 0.16, 0.35, 8, m_obsidian, loc=(0, 0, -0.85))
    make_cyl(c, "Stand", 0.14, 0.12, 1.15, 10, m_obsidian, loc=(0, 0, -0.15))
    make_cyl(c, "Bowl", 0.28, 0.68, 0.48, 12, m_obsidian, loc=(0, 0, 0.55))
    make_cyl(c, "BowlGold", 0.70, 0.70, 0.08, 12, m_gold, loc=(0, 0, 0.78))
    make_cyl(c, "FlameCore", 0.44, 0.02, 0.85, 10, m_fire_glow, loc=(0, 0, 1.15))
    assets_to_render.append((c, "prop_torch_brazier.png", 128, 148, 3.1, "front_34"))

    # 14. FACETED 3D XP GEM
    c = new_col("Pickup_XPGem")
    make_cyl(c, "Top", 0.62, 0.01, 0.85, 6, m_frost_glow, loc=(0, 0, 0.42))
    make_cyl(c, "Bot", 0.01, 0.62, 0.85, 6, m_frost_glow, loc=(0, 0, -0.42))
    assets_to_render.append((c, "pickup_xp_gem.png", 64, 64, 2.2, "front_34"))

    # 15. FACETED 3D BLOOD CRYSTAL
    c = new_col("Pickup_BloodCrystal")
    make_cyl(c, "Top", 0.65, 0.01, 0.92, 6, m_blood_glow, loc=(0, 0, 0.46))
    make_cyl(c, "Bot", 0.01, 0.65, 0.92, 6, m_blood_glow, loc=(0, 0, -0.46))
    assets_to_render.append((c, "pickup_blood_crystal.png", 64, 64, 2.3, "front_34"))

    # 16. 3D HEALTH BLOOD POTION
    c = new_col("Pickup_HealthPotion")
    make_sphere(c, "Glass", 0.65, 16, m_glass, loc=(0, 0, -0.15))
    make_sphere(c, "Blood", 0.54, 14, m_blood_glow, loc=(0, 0, -0.22))
    make_cyl(c, "Cap", 0.24, 0.28, 0.38, 12, m_gold, loc=(0, 0, 0.55))
    assets_to_render.append((c, "pickup_health_potion.png", 64, 64, 2.2, "front_34"))

    # Render all 16 3D assets!
    for col, fname, rx, ry, osc, cmode in assets_to_render:
        render_collection(col, cam_o, cam_d, fname, rx, ry, osc, cmode)

    # Unhide all collections nicely spaced in a gallery row for the editable .blend file!
    for idx, (col, *_rest) in enumerate(assets_to_render):
        col.hide_render = False
        offset_x = (idx % 4) * 3.5 - 5.25
        offset_y = -(idx // 4) * 3.5 + 5.25
        for ob in col.objects:
            ob.location.x += offset_x
            ob.location.y += offset_y

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"SAVED_BLEND: {BLEND_OUT}")
    print("ALL_3D_ASSETS_DONE")

if __name__ == "__main__":
    build_all_assets()
