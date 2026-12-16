"""Render individual, editable Blender portraits for each playable Bloodveil class."""

import math
import os

import bpy
from mathutils import Vector


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "blender_renders")
BLEND_DIR = os.path.join(ROOT, "blender", "hero_portraits")
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(BLEND_DIR, exist_ok=True)


def mat(name, color, metallic=0.0, roughness=0.35, emission=None, strength=0.0):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if emission:
        shader.inputs["Emission Color"].default_value = (*emission, 1.0)
        shader.inputs["Emission Strength"].default_value = strength
    noise = material.node_tree.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 32.0
    noise.inputs["Detail"].default_value = 2.4
    bump = material.node_tree.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.1
    bump.inputs["Distance"].default_value = 0.018
    material.node_tree.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    material.node_tree.links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return material


def sphere(name, loc, scale, material, segments=32):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=max(16, segments // 2), radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def cone(name, loc, radius1, radius2, depth, material, vertices=32, rotation=None):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius1, radius2=radius2, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    if rotation is not None:
        obj.rotation_euler = rotation
    obj.data.materials.append(material)
    bevel = obj.modifiers.new("Forged edge", "BEVEL")
    bevel.width = 0.018
    bevel.segments = 3
    obj.modifiers.new("Weighted metal normals", "WEIGHTED_NORMAL")
    return obj


def cube(name, loc, scale, material, bevel=0.06):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    if bevel:
        edge = obj.modifiers.new("Rounded armor edge", "BEVEL")
        edge.width = bevel
        edge.segments = 4
        obj.modifiers.new("Weighted armor normals", "WEIGHTED_NORMAL")
    return obj


def panel(name, vertices, material, thickness=0.025):
    mesh = bpy.data.meshes.new(name + " mesh")
    mesh.from_pydata(vertices, [], [list(range(len(vertices)))])
    mesh.materials.append(material)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    solidify = obj.modifiers.new("Cloth thickness", "SOLIDIFY")
    solidify.thickness = thickness
    bevel = obj.modifiers.new("Soft stitched edge", "BEVEL")
    bevel.width = 0.025
    bevel.segments = 3
    obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return obj


def curve(name, points, radius, material):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.resolution_u = 16
    data.bevel_depth = radius
    data.bevel_resolution = 4
    spline = data.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, co in zip(spline.bezier_points, points):
        point.co = co
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def torus(name, loc, major, minor, material, rotation=(math.pi / 2.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=64, minor_segments=16, location=loc, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def weapon_staff(x, y, accent, metal, gem, style="staff"):
    cone("Weapon haft", (x, y, 1.18), 0.045, 0.035, 1.9, metal, 16)
    if style == "staff":
        sphere("Arcane focus", (x, y - 0.05, 2.12), (0.18, 0.13, 0.22), gem)
        torus("Focus setting", (x, y - 0.02, 2.12), 0.23, 0.028, accent)
    elif style == "spear":
        cone("Spear tip", (x, y, 2.22), 0.0, 0.14, 0.55, accent, 12)
        curve("Lightning inlay", [(x, y - 0.05, 1.9), (x + 0.08, y - 0.06, 1.76), (x - 0.07, y - 0.06, 1.63)], 0.018, gem)
    elif style == "bow":
        curve("Carved recurved bow", [(x - 0.32, y, 0.54), (x - 0.44, y, 1.1), (x - 0.1, y, 1.78), (x + 0.14, y, 1.95), (x + 0.28, y, 1.3), (x + 0.17, y, 0.62)], 0.065, accent)
        curve("Bowstring", [(x - 0.32, y - 0.01, 0.54), (x - 0.08, y - 0.02, 1.25), (x + 0.28, y - 0.01, 1.95)], 0.012, metal)
        cone("Arrowhead", (x - 0.08, y - 0.08, 1.35), 0.0, 0.065, 0.22, gem, 8, (math.pi / 2.0, 0, 0))


def build_body(spec):
    cloth = mat("Worn tailored cloth", spec["cloth"], roughness=0.74)
    armor = mat("Forged dark steel", spec["armor"], metallic=0.62, roughness=0.38)
    trim = mat("Brushed inlay", spec["trim"], metallic=0.78, roughness=0.32)
    accent = mat("Class enamel", spec["accent"], metallic=0.18, roughness=0.42, emission=spec["accent"], strength=0.16)
    glow = mat("Relic crystal", spec["glow"], metallic=0.05, roughness=0.28, emission=spec["glow"], strength=0.75)
    skin = mat("Leather and shadow", (0.105, 0.055, 0.047), roughness=0.68)
    face = mat("Face beneath helm", (0.19, 0.105, 0.085), roughness=0.62)
    dark = mat("Visor shadow", (0.018, 0.014, 0.025), metallic=0.12, roughness=0.58)

    # A recognizable upper-body silhouette with layered cloth, plate and fitted arms.
    cube("Gambeson", (0.0, 0.04, 1.08), (0.78, 0.43, 1.0), cloth, 0.17)
    panel("Back mantle left", [(-0.38, 0.29, 1.59), (-0.04, 0.31, 1.55), (-0.2, 0.34, 0.35), (-0.53, 0.3, 0.54)], cloth, 0.045)
    panel("Back mantle right", [(0.04, 0.31, 1.55), (0.38, 0.29, 1.59), (0.53, 0.3, 0.54), (0.2, 0.34, 0.35)], cloth, 0.045)
    cube("Breastplate", (0.0, -0.225, 1.22), (0.62, 0.11, 0.57), armor, 0.12)
    cube("Raised sternum ridge", (0.0, -0.302, 1.25), (0.12, 0.045, 0.48), trim, 0.025)
    for side in (-1, 1):
        arm = cube("Tailored sleeve", (side * 0.49, -0.015, 1.13), (0.23, 0.31, 0.72), cloth, 0.095)
        arm.rotation_euler.y = side * -0.12
        pauldron = cube("Segmented pauldron", (side * 0.45, -0.055, 1.55), (0.39, 0.35, 0.23), armor, 0.075)
        pauldron.rotation_euler.y = side * 0.12
        bracer = cube("Forearm vambrace", (side * 0.56, -0.12, 0.82), (0.23, 0.29, 0.28), trim, 0.055)
        bracer.rotation_euler.y = side * -0.1
        sphere("Gloved hand", (side * 0.56, -0.16, 0.62), (0.12, 0.12, 0.15), skin, 24)
        sphere("Pauldron rivet", (side * 0.45, -0.25, 1.57), (0.035, 0.018, 0.035), trim, 20)
    cube("Waist belt", (0.0, -0.24, 0.69), (0.74, 0.09, 0.12), skin, 0.035)
    cube("Belt clasp", (0.0, -0.297, 0.69), (0.14, 0.035, 0.14), trim, 0.025)
    curve("Cross-body harness", [(-0.24, -0.3, 1.59), (-0.06, -0.34, 1.26), (0.2, -0.3, 0.84)], 0.027, skin)
    curve("Harness buckle seam", [(-0.25, -0.34, 1.58), (-0.07, -0.38, 1.25), (0.19, -0.34, 0.85)], 0.009, trim)

    cone("Neck guard", (0.0, 0.0, 1.74), 0.18, 0.15, 0.3, trim, 24)
    sphere("Head", (0.0, -0.015, 2.02), (0.255, 0.22, 0.34), face, 40)
    sphere("Jaw guard", (0.0, -0.172, 1.89), (0.19, 0.1, 0.13), skin, 28)
    for side in (-1, 1):
        sphere("Ear", (side * 0.255, -0.005, 2.02), (0.045, 0.065, 0.09), skin, 20)
        sphere("Eye socket", (side * 0.093, -0.221, 2.055), (0.052, 0.023, 0.029), dark, 20)
        sphere("Eye glint", (side * 0.093, -0.243, 2.055), (0.018, 0.009, 0.012), glow, 16)
        curve("Brow", [(side * 0.15, -0.226, 2.105), (side * 0.09, -0.245, 2.12), (side * 0.04, -0.23, 2.105)], 0.018, skin)
    cone("Nose bridge", (0.0, -0.245, 1.99), 0.05, 0.018, 0.12, face, 16, (math.pi / 2.0, 0.0, 0.0))

    if spec["role"] == "hunter":
        sphere("Weathered hood", (0.0, 0.07, 2.09), (0.34, 0.28, 0.4), cloth, 32)
        cube("Hunter brow guard", (0.0, -0.242, 2.19), (0.48, 0.08, 0.12), accent, 0.04)
        curve("Hood seam", [(-0.27, -0.19, 2.24), (0.0, -0.26, 2.31), (0.27, -0.19, 2.24)], 0.018, trim)
        weapon_staff(0.73, 0.03, accent, trim, glow, "spear")
    elif spec["role"] == "mage":
        sphere("Mage hood", (0.0, 0.1, 2.1), (0.35, 0.28, 0.4), cloth, 32)
        panel("Blood mage collar", [(-0.42, -0.18, 1.57), (0.0, -0.28, 1.79), (0.42, -0.18, 1.57), (0.31, -0.27, 1.42), (-0.31, -0.27, 1.42)], accent, 0.035)
        sphere("Ritual seal", (0.0, -0.34, 1.22), (0.15, 0.045, 0.18), glow, 24)
        weapon_staff(0.73, 0.03, trim, armor, glow)
    elif spec["role"] == "warden":
        cube("Frost helm", (0.0, -0.01, 2.06), (0.54, 0.43, 0.52), armor, 0.13)
        cube("Closed frost visor", (0.0, -0.25, 2.02), (0.43, 0.08, 0.11), dark, 0.025)
        curve("Helm ridge", [(0.0, -0.255, 2.31), (0.0, -0.28, 2.12), (0.0, -0.28, 1.99)], 0.032, trim)
        sphere("Ice crest", (0.0, -0.2, 2.36), (0.075, 0.045, 0.12), glow, 20)
        for side in (-1, 1):
            cone("Ice pauldron shard", (side * 0.61, -0.08, 1.63), 0.13, 0.0, 0.34, accent, 6, (0.0, side * 0.32, 0.0))
        weapon_staff(0.73, 0.03, accent, trim, glow, "spear")
    elif spec["role"] == "archer":
        sphere("Ranger hood", (0.0, 0.13, 2.12), (0.31, 0.24, 0.35), cloth, 32)
        cube("Ranger brow", (0.0, -0.22, 2.14), (0.48, 0.08, 0.1), accent, 0.04)
        panel("Leaf mantle", [(-0.34, -0.27, 1.62), (0.0, -0.31, 1.74), (0.34, -0.27, 1.62), (0.25, -0.3, 1.42), (-0.25, -0.3, 1.42)], accent, 0.03)
        sphere("Back quiver", (-0.5, 0.24, 1.52), (0.12, 0.15, 0.39), skin, 24)
        for i in range(3):
            cone("Arrow shaft", (-0.57 + i * 0.07, 0.17, 1.77), 0.014, 0.014, 0.54, trim, 8)
        weapon_staff(-0.77, -0.03, accent, trim, glow, "bow")
    elif spec["role"] == "necromancer":
        sphere("Grave hood", (0.0, 0.12, 2.1), (0.35, 0.29, 0.41), cloth, 32)
        sphere("Ivory skull mask", (0.0, -0.258, 2.01), (0.22, 0.075, 0.2), trim, 28)
        for side in (-1, 1):
            sphere("Skull eye hollow", (side * 0.078, -0.323, 2.04), (0.052, 0.024, 0.059), dark, 16)
        curve("Skull jaw", [(-0.13, -0.32, 1.91), (0.0, -0.34, 1.88), (0.13, -0.32, 1.91)], 0.018, armor)
        weapon_staff(0.73, 0.03, accent, armor, glow)
    elif spec["role"] == "knight":
        cube("Blood knight helm", (0.0, -0.015, 2.08), (0.54, 0.45, 0.55), armor, 0.1)
        cube("Knight visor", (0.0, -0.262, 2.04), (0.44, 0.06, 0.09), dark, 0.02)
        cube("Visor crest", (0.0, -0.3, 1.91), (0.25, 0.045, 0.06), accent, 0.02)
        for side in (-1, 1):
            cone("Helm horn", (side * 0.28, 0.03, 2.35), 0.09, 0.0, 0.32, trim, 10, (0.0, side * 0.38, -side * 0.12))
        cube("Tower shield", (-0.83, -0.1, 1.08), (0.2, 0.22, 0.82), armor, 0.06)
        curve("Shield crest", [(-0.83, -0.22, 1.42), (-0.83, -0.23, 1.07), (-0.83, -0.22, 0.74)], 0.028, glow)
    elif spec["role"] == "doctor":
        cube("Doctor cap", (0.0, 0.03, 2.27), (0.54, 0.42, 0.16), cloth, 0.07)
        sphere("Leather respirator", (0.0, -0.25, 1.99), (0.28, 0.17, 0.2), armor, 28)
        cone("Beaked respirator", (0.0, -0.39, 1.95), 0.13, 0.055, 0.36, skin, 20, (math.pi / 2.0, 0.0, 0.0))
        for side in (-1, 1):
            torus("Brass mask lens", (side * 0.12, -0.4, 2.055), 0.055, 0.015, trim)
        sphere("Toxic vial", (0.53, -0.28, 1.1), (0.075, 0.08, 0.16), glow, 20)
    elif spec["role"] == "assassin":
        sphere("Assassin cowl", (0.0, 0.12, 2.1), (0.34, 0.28, 0.41), cloth, 32)
        panel("Half mask", [(-0.2, -0.254, 2.08), (0.2, -0.254, 2.08), (0.15, -0.26, 1.92), (0.0, -0.28, 1.88), (-0.15, -0.26, 1.92)], armor, 0.035)
        for side in (-1, 1):
            cone("Twin dagger", (side * 0.76, -0.12, 1.3), 0.07, 0.0, 0.52, trim, 4, (0.0, side * 0.13, side * 0.38))
            curve("Dagger fuller", [(side * 0.76, -0.22, 1.1), (side * 0.76, -0.23, 1.5)], 0.01, glow)
    elif spec["role"] == "inquisitor":
        cube("Inquisitor helm", (0.0, -0.015, 2.09), (0.53, 0.43, 0.52), armor, 0.1)
        cube("Inquisitor faceguard", (0.0, -0.255, 2.02), (0.42, 0.07, 0.12), trim, 0.025)
        cone("Inquisitor crest", (0.0, 0.0, 2.42), 0.16, 0.0, 0.36, trim, 4)
        sphere("Storm sigil", (0.0, -0.31, 1.22), (0.13, 0.035, 0.16), glow, 20)
        weapon_staff(0.73, 0.03, trim, armor, glow, "spear")
    elif spec["role"] == "cleric":
        sphere("Sanctuary veil", (0.0, 0.1, 2.1), (0.34, 0.28, 0.4), accent, 32)
        cube("Cleric brow plate", (0.0, -0.24, 2.19), (0.44, 0.07, 0.11), trim, 0.035)
        torus("Cleric circlet", (0.0, 0.1, 2.06), 0.31, 0.018, trim)
        cube("Healer cross", (0.0, -0.31, 1.24), (0.1, 0.04, 0.32), trim, 0.02)
        cube("Healer crossbar", (0.0, -0.33, 1.26), (0.24, 0.04, 0.065), trim, 0.02)
        weapon_staff(0.73, 0.03, accent, trim, glow)

    # Etched fittings catch the light without turning the whole silhouette into chrome.
    for z in (0.94, 1.08, 1.4):
        sphere("Chest rivet", (0.0, -0.294, z), (0.018, 0.012, 0.018), trim, 16)


def setup_scene():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 96
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("Portrait studio | transparent")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.0
    scene.world = world

    camera_data = bpy.data.cameras.new("Portrait camera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 3.15
    camera = bpy.data.objects.new("Portrait camera", camera_data)
    scene.collection.objects.link(camera)
    camera.location = (0.0, -6.6, 2.18)
    camera.rotation_euler = (Vector((0.0, 0.0, 1.38)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera

    for name, loc, color, energy, size in [
        ("Warm key", (-3.4, -4.4, 4.5), (1.0, 0.68, 0.42), 480, 3.4),
        ("Moon rim", (3.4, 1.1, 3.8), (0.28, 0.52, 1.0), 720, 2.6),
        ("Blood fill", (2.1, -3.0, 0.5), (0.9, 0.07, 0.16), 190, 2.4),
    ]:
        data = bpy.data.lights.new(name, "AREA")
        data.energy = energy
        data.color = color
        data.shape = "DISK"
        data.size = size
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (Vector((0.0, 0.0, 1.2)) - obj.location).to_track_quat("-Z", "Y").to_euler()


HEROES = [
    {"id": "vampire_hunter", "role": "hunter", "cloth": (0.045, 0.024, 0.038), "armor": (0.09, 0.095, 0.13), "trim": (0.58, 0.56, 0.64), "accent": (0.46, 0.018, 0.045), "glow": (1.0, 0.04, 0.09)},
    {"id": "blood_mage", "role": "mage", "cloth": (0.04, 0.018, 0.065), "armor": (0.16, 0.035, 0.07), "trim": (0.65, 0.36, 0.18), "accent": (0.52, 0.025, 0.075), "glow": (1.0, 0.08, 0.025)},
    {"id": "frost_warden", "role": "warden", "cloth": (0.025, 0.045, 0.09), "armor": (0.22, 0.34, 0.48), "trim": (0.68, 0.82, 0.92), "accent": (0.08, 0.4, 0.72), "glow": (0.22, 0.86, 1.0)},
    {"id": "woodland_archer", "role": "archer", "cloth": (0.025, 0.075, 0.035), "armor": (0.09, 0.22, 0.1), "trim": (0.6, 0.42, 0.16), "accent": (0.18, 0.42, 0.11), "glow": (0.55, 0.96, 0.24)},
    {"id": "necromancer", "role": "necromancer", "cloth": (0.045, 0.025, 0.075), "armor": (0.13, 0.09, 0.18), "trim": (0.76, 0.73, 0.66), "accent": (0.25, 0.055, 0.42), "glow": (0.72, 0.16, 1.0)},
    {"id": "blood_knight", "role": "knight", "cloth": (0.08, 0.018, 0.038), "armor": (0.13, 0.045, 0.06), "trim": (0.65, 0.48, 0.2), "accent": (0.42, 0.018, 0.04), "glow": (1.0, 0.035, 0.07)},
    {"id": "plague_doctor", "role": "doctor", "cloth": (0.025, 0.045, 0.035), "armor": (0.16, 0.19, 0.16), "trim": (0.66, 0.59, 0.38), "accent": (0.12, 0.28, 0.16), "glow": (0.22, 1.0, 0.19)},
    {"id": "shadow_assassin", "role": "assassin", "cloth": (0.018, 0.019, 0.035), "armor": (0.06, 0.055, 0.09), "trim": (0.52, 0.45, 0.67), "accent": (0.22, 0.035, 0.28), "glow": (1.0, 0.12, 0.52)},
    {"id": "storm_inquisitor", "role": "inquisitor", "cloth": (0.03, 0.05, 0.09), "armor": (0.21, 0.23, 0.31), "trim": (0.82, 0.67, 0.25), "accent": (0.31, 0.36, 0.55), "glow": (0.4, 0.7, 1.0)},
    {"id": "crimson_cleric", "role": "cleric", "cloth": (0.13, 0.045, 0.08), "armor": (0.52, 0.48, 0.49), "trim": (0.85, 0.7, 0.3), "accent": (0.46, 0.08, 0.16), "glow": (1.0, 0.52, 0.72)},
]


def main():
    for hero in HEROES:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        setup_scene()
        build_body(hero)
        image_path = os.path.join(OUT_DIR, "portrait_%s.png" % hero["id"])
        blend_path = os.path.join(BLEND_DIR, "%s.blend" % hero["id"])
        bpy.context.scene.render.filepath = image_path
        bpy.ops.render.render(write_still=True)
        bpy.ops.wm.save_as_mainfile(filepath=blend_path)
        print("HERO_PORTRAIT_RENDERED:", hero["id"], image_path)
        print("HERO_PORTRAIT_BLEND_SAVED:", blend_path)


if __name__ == "__main__":
    main()
