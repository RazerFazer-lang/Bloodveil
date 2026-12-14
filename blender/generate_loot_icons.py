"""High-detail Blender studio renders for Bloodveil equipment drops."""

import math
import os

import bpy
import bmesh
from mathutils import Vector


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "blender_renders")
BLEND_OUT = os.path.join(ROOT, "blender", "bloodveil_loot_relics.blend")
os.makedirs(OUT_DIR, exist_ok=True)


def move_to_collection(obj, collection):
    for existing in list(obj.users_collection):
        existing.objects.unlink(obj)
    collection.objects.link(obj)
    return obj


def new_collection(name):
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    return collection


def material(name, color, metallic=0.0, roughness=0.42, emission=None, emission_strength=0.0):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    noise = result.node_tree.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 22.0
    noise.inputs["Detail"].default_value = 3.0
    bump = result.node_tree.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.11
    bump.inputs["Distance"].default_value = 0.018
    result.node_tree.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    result.node_tree.links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    if emission is not None:
        socket = shader.inputs.get("Emission Color") or shader.inputs.get("Emission")
        socket.default_value = (*emission, 1.0)
        shader.inputs["Emission Strength"].default_value = emission_strength
    return result


def mesh_object(name, vertices, faces, mat, collection, smooth=False):
    mesh = bpy.data.meshes.new(name + " mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if smooth:
        for face in mesh.polygons:
            face.use_smooth = True
    return obj


def box(name, dimensions, location, mat, collection, bevel=0.07, rotation=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=dimensions, verts=bm.verts)
    mesh = bpy.data.meshes.new(name + " mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = rotation
    if bevel > 0:
        modifier = obj.modifiers.new("Hand-finished bevels", "BEVEL")
        modifier.width = bevel
        modifier.segments = 4
        obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    return obj


def sphere(name, location, scale, mat, collection, subdivisions=3):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=1.0)
    mesh = bpy.data.meshes.new(name + " mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = location
    obj.scale = scale
    for face in mesh.polygons:
        face.use_smooth = True
    bevel = obj.modifiers.new("Micro bevel", "BEVEL")
    bevel.width = 0.012
    bevel.segments = subdivisions
    return obj


def cylinder(name, radius, depth, location, mat, collection, vertices=48, radius_top=None, rotation=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=vertices,
                          radius1=radius, radius2=radius if radius_top is None else radius_top, depth=depth)
    mesh = bpy.data.meshes.new(name + " mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = rotation
    bevel = obj.modifiers.new("Turned edges", "BEVEL")
    bevel.width = 0.018
    bevel.segments = 3
    obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return obj


def ico(name, location, scale, mat, collection, subdivisions=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1.0, location=location)
    obj = move_to_collection(bpy.context.object, collection)
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    bevel = obj.modifiers.new("Cut crystal edges", "BEVEL")
    bevel.width = 0.012
    bevel.segments = 2
    return obj


def torus(name, location, major, minor, mat, collection, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=64, minor_segments=12,
                                    location=location, rotation=rotation)
    obj = move_to_collection(bpy.context.object, collection)
    obj.name = name
    obj.data.materials.append(mat)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def rod(name, start, end, radius, mat, collection, vertices=14, radius_tip=None):
    a, b = Vector(start), Vector(end)
    direction = b - a
    return cylinder(name, radius, direction.length, (a + b) * 0.5, mat, collection, vertices,
                    radius_tip if radius_tip is not None else radius,
                    direction.to_track_quat("Z", "Y").to_euler())


def curve(name, points, radius, mat, collection):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.resolution_u = 16
    data.bevel_depth = radius
    data.bevel_resolution = 4
    spline = data.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, position in zip(spline.bezier_points, points):
        point.co = position
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, data)
    collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def setup_studio():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.resolution_x = 256
    scene.render.resolution_y = 256
    scene.render.resolution_percentage = 100
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 64
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"

    studio = bpy.data.collections.new("Studio · warm key and moon rim")
    scene.collection.children.link(studio)
    world = bpy.data.worlds.new("Relic studio")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.028, 0.022, 0.05, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.18
    scene.world = world

    def area(name, location, target, color, power, size):
        light = bpy.data.lights.new(name, "AREA")
        light.energy = power
        light.color = color
        light.shape = "DISK"
        light.size = size
        obj = bpy.data.objects.new(name, light)
        studio.objects.link(obj)
        obj.location = location
        obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()

    area("Warm relic key", (3.4, -4.5, 5.8), (0, 0, 0.8), (1.0, 0.78, 0.52), 700, 4.0)
    area("Cold silver rim", (-4.2, 2.8, 4.4), (0, 0, 0.9), (0.28, 0.58, 1.0), 850, 3.2)
    area("Front softbox", (0.0, -5.0, 2.4), (0, 0, 0.8), (0.9, 0.93, 1.0), 420, 4.5)
    camera_data = bpy.data.cameras.new("Relic portrait camera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 2.4
    camera = bpy.data.objects.new("Relic portrait camera", camera_data)
    studio.objects.link(camera)
    camera.location = (3.7, -7.5, 4.25)
    camera.rotation_euler = (Vector((0, 0, 0.92)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera
    return scene, camera


def build_mantle(collection, mats):
    steel, dark, gold, ruby, _green, _blue, _purple = mats
    box("Layered gorget", (0.8, 0.28, 0.32), (0, 0, 1.46), steel, collection, 0.13)
    box("Leather cuirass", (1.55, 0.42, 1.12), (0, 0.06, 0.82), dark, collection, 0.24)
    box("Left pauldron", (0.58, 0.48, 0.44), (-0.94, 0.0, 1.25), steel, collection, 0.18, (0.0, -0.15, -0.14))
    box("Right pauldron", (0.58, 0.48, 0.44), (0.94, 0.0, 1.25), steel, collection, 0.18, (0.0, 0.15, 0.14))
    box("Waist plate", (1.2, 0.48, 0.25), (0, -0.02, 0.19), steel, collection, 0.07)
    box("Gold center filigree", (0.11, 0.06, 0.82), (0, -0.255, 0.8), gold, collection, 0.045)
    ico("Gorget ruby", (0, -0.31, 1.46), (0.16, 0.1, 0.19), ruby, collection, 3)
    for side in (-1, 1):
        for z in (0.5, 0.72, 0.94, 1.16):
            box("Stamped armor rivet", (0.075, 0.05, 0.075), (side * (0.47 if z < 1.0 else 0.58), -0.205, z), gold, collection, 0.025)
        rod("Pauldron engraved seam", (side * 0.68, -0.255, 1.35), (side * 1.12, -0.22, 1.15), 0.018, gold, collection, 8)


def build_boots(collection, mats):
    _steel, dark, gold, _ruby, _green, _blue, _purple = mats
    for side in (-1, 1):
        x = side * 0.48
        box("Boot sole", (0.72, 1.0, 0.16), (x, -0.02, 0.12), dark, collection, 0.07)
        box("Armored boot toe", (0.68, 0.72, 0.42), (x, -0.14, 0.34), dark, collection, 0.18)
        box("High leather cuff", (0.54, 0.46, 0.82), (x, 0.18, 0.82), dark, collection, 0.13, (0.11 * side, 0, 0))
        box("Bronze ankle guard", (0.59, 0.08, 0.38), (x, -0.07, 0.89), gold, collection, 0.055)
        for z in (0.62, 0.82, 1.02, 1.22):
            rod("Boot lace", (x - 0.14, -0.19, z), (x + 0.14, -0.19, z + 0.07), 0.026, gold, collection, 8)
        box("Boot shin ridge", (0.12, 0.1, 0.55), (x, -0.23, 0.73), gold, collection, 0.04)


def build_charm(collection, mats):
    _steel, dark, gold, _ruby, _green, _blue, _purple = mats
    bone = bpy.data.materials.get("Ivory bone")
    torus("Braided charm cord", (0, 0.08, 1.16), 0.68, 0.035, dark, collection, (math.radians(90), 0, 0))
    for side in (-1, 1):
        ico("Cord clasp", (side * 0.48, -0.02, 1.49), (0.09, 0.08, 0.1), gold, collection, 2)
    box("Bone rune plate", (0.58, 0.18, 0.72), (0, -0.02, 0.67), bone, collection, 0.17, (0, 0, math.radians(8)))
    for z in (0.42, 0.65, 0.89):
        rod("Carved charm rune", (-0.18, -0.132, z), (0.18, -0.132, z + 0.08), 0.025, gold, collection, 8)
    ico("Charm bloodstone", (0, -0.19, 0.67), (0.105, 0.06, 0.13), gold, collection, 3)


def build_heart(collection, mats):
    _steel, dark, gold, ruby, green, _blue, _purple = mats
    outline = [
        (0.0, 1.58), (0.2, 1.82), (0.48, 1.94), (0.72, 1.88), (0.88, 1.65),
        (0.84, 1.39), (0.63, 1.09), (0.35, 0.78), (0.0, 0.45),
        (-0.35, 0.78), (-0.63, 1.09), (-0.84, 1.39), (-0.88, 1.65),
        (-0.72, 1.88), (-0.48, 1.94), (-0.2, 1.82),
    ]
    front = [(x, -0.22, z) for x, z in outline]
    back = [(x, 0.22, z) for x, z in outline]
    count = len(outline)
    faces = [tuple(range(count)), tuple(range(count, count * 2))[::-1]]
    for i in range(count):
        j = (i + 1) % count
        faces.append((i, j, count + j, count + i))
    heart = mesh_object("Faceted elder-heart silhouette", front + back, faces, green, collection)
    bevel = heart.modifiers.new("Cut heart edges", "BEVEL")
    bevel.width = 0.04
    bevel.segments = 3
    heart.modifiers.new("Weighted heart normals", "WEIGHTED_NORMAL")
    torus("Heart gold setting", (0, -0.28, 1.18), 0.78, 0.045, gold, collection, (math.radians(90), 0, 0))
    for side in (-1, 1):
        rod("Root tendril", (side * 0.2, 0.0, 0.58), (side * 0.82, 0.02, 0.1), 0.04, dark, collection, 9, 0.008)
    ico("Heart seed", (0, -0.33, 1.22), (0.13, 0.08, 0.2), ruby, collection, 2)


def build_ring(collection, mats):
    _steel, _dark, gold, _ruby, green, _blue, _purple = mats
    torus("Forged silver ring", (0, 0, 0.68), 0.58, 0.105, gold, collection, (math.radians(72), 0, 0))
    box("Ring shoulder", (0.58, 0.25, 0.16), (0, -0.33, 1.08), gold, collection, 0.06)
    ico("Mossglass cabochon", (0, -0.46, 1.25), (0.24, 0.16, 0.31), green, collection, 3)
    for side in (-1, 1):
        ico("Shoulder granulation", (side * 0.42, -0.34, 1.05), (0.1, 0.08, 0.1), gold, collection, 2)


def build_pendant(collection, mats):
    _steel, dark, gold, _ruby, _green, blue, _purple = mats
    torus("Lightning pendant chain", (0, 0.04, 1.2), 0.7, 0.035, gold, collection, (math.radians(90), 0, 0))
    torus("Pendant bail", (0, -0.03, 0.75), 0.16, 0.035, gold, collection, (math.radians(90), 0, 0))
    ico("Stormglass core", (0, -0.08, 0.54), (0.42, 0.24, 0.58), blue, collection, 3)
    for side in (-1, 1):
        rod("Silver pendant prong", (side * 0.39, -0.25, 0.8), (side * 0.2, -0.28, 0.28), 0.05, gold, collection, 10, 0.02)
    curve("Contained lightning arc", [(-0.15, -0.31, 0.79), (0.12, -0.34, 0.64), (-0.1, -0.32, 0.47), (0.14, -0.29, 0.3)], 0.025, dark, collection)


def build_lantern(collection, mats):
    steel, dark, gold, _ruby, green, _blue, _purple = mats
    torus("Lantern hanging ring", (0, 0, 1.65), 0.25, 0.045, gold, collection, (math.radians(90), 0, 0))
    rod("Lantern loop stem", (0, 0, 1.4), (0, 0, 1.52), 0.045, gold, collection)
    box("Lantern crown", (0.9, 0.52, 0.18), (0, 0, 1.34), gold, collection, 0.07)
    box("Lantern foot", (0.9, 0.52, 0.17), (0, 0, 0.28), gold, collection, 0.07)
    for x in (-0.36, 0.36):
        for y in (-0.18, 0.18):
            rod("Forged lantern upright", (x, y, 0.34), (x * 0.82, y * 0.82, 1.3), 0.055, steel, collection, 10, 0.035)
    ico("Spirit flame", (0, -0.02, 0.82), (0.28, 0.2, 0.4), green, collection, 3)
    box("Lantern rune plate", (0.6, 0.08, 0.4), (0, -0.285, 0.79), dark, collection, 0.04)
    curve("Lantern rune", [(0, -0.34, 0.55), (-0.16, -0.34, 0.8), (0, -0.34, 1.02), (0.16, -0.34, 0.8), (0, -0.34, 0.55)], 0.027, green, collection)


def build_chalice(collection, mats):
    _steel, dark, gold, ruby, _green, _blue, purple = mats
    cylinder("Chalice foot", 0.56, 0.13, (0, 0, 0.16), gold, collection)
    cylinder("Chalice stem", 0.12, 0.58, (0, 0, 0.51), gold, collection, 32, 0.2)
    cylinder("Blood chalice bowl", 0.24, 0.68, (0, 0, 1.05), gold, collection, 48, 0.55)
    torus("Chalice rim", (0, 0, 1.39), 0.54, 0.055, gold, collection)
    cylinder("Living blood", 0.45, 0.025, (0, 0, 1.38), ruby, collection, 48)
    for side in (-1, 1):
        curve("Chalice swept handle", [(side * 0.42, 0, 1.28), (side * 0.78, 0, 1.15), (side * 0.82, 0, 0.83), (side * 0.4, 0, 0.74)], 0.07, dark, collection)
        ico("Chalice handle seal", (side * 0.55, -0.02, 0.84), (0.09, 0.08, 0.11), purple, collection, 2)


def build_crown(collection, mats):
    steel, dark, gold, _ruby, _green, blue, _purple = mats
    torus("Crown lower band", (0, 0, 0.74), 0.62, 0.11, gold, collection)
    torus("Crown silver inlay", (0, 0, 0.88), 0.64, 0.035, steel, collection)
    torus("Crown storm halo", (0, 0.05, 1.15), 0.58, 0.028, blue, collection, (math.radians(90), 0, 0))
    for i in range(9):
        angle = math.tau * i / 9
        start = (math.cos(angle) * 0.58, math.sin(angle) * 0.58, 0.82)
        peak = (math.cos(angle) * 0.76, math.sin(angle) * 0.76, 1.2 + (0.28 if i % 2 == 0 else 0.0))
        rod("Crown thorn", start, peak, 0.075, gold, collection, 12, 0.008)
        if i % 2 == 0:
            ico("Crown moonstone", peak, (0.09, 0.09, 0.12), blue, collection, 2)
    ico("Crown heart jewel", (0, -0.52, 0.84), (0.16, 0.09, 0.2), dark, collection, 3)


def build_worldroot(collection, mats):
    steel, dark, gold, _ruby, green, _blue, purple = mats
    ico("Worldroot seed core", (0, 0, 0.94), (0.48, 0.35, 0.62), green, collection, 4)
    for i in range(11):
        angle = math.tau * i / 11
        x, y = math.cos(angle), math.sin(angle)
        curve("Living root tendril", [(x * 0.28, y * 0.22, 0.6), (x * 0.62, y * 0.36, 0.44), (x * 0.8, y * 0.52, 0.16), (x * (0.93 + 0.1 * (i % 3)), y * 0.62, 0.05)],
              0.044 if i % 2 else 0.058, dark if i % 3 else gold, collection)
    for side in (-1, 1):
        ico("Seed eye", (side * 0.15, -0.34, 1.02), (0.065, 0.035, 0.075), purple, collection, 2)
    torus("Worldroot rune seal", (0, 0, 0.12), 0.46, 0.025, gold, collection)


def build_moonbow(collection, mats):
    steel, dark, gold, _ruby, green, blue, _purple = mats
    # Laminated yew limbs are capped with moon-silver and joined by a taut string.
    curve("Carved yew longbow", [(0.04, 0.02, 0.08), (0.53, 0.02, 0.3),
                                  (0.76, 0.02, 0.73), (0.68, 0.02, 1.18),
                                  (0.28, 0.02, 1.77)], 0.075, dark, collection)
    curve("Moon-silver bow inlay", [(0.09, -0.07, 0.16), (0.53, -0.07, 0.4),
                                    (0.67, -0.07, 0.78), (0.58, -0.07, 1.16),
                                    (0.26, -0.07, 1.69)], 0.024, steel, collection)
    curve("Taut silver bowstring", [(0.28, -0.03, 1.77), (-0.12, -0.03, 0.92),
                                    (0.04, -0.03, 0.08)], 0.018, blue, collection)
    box("Wrapped bow grip", (0.22, 0.18, 0.44), (0.2, -0.015, 0.94), gold, collection, 0.07, (0, 0, math.radians(-18)))
    for z in (0.75, 0.84, 0.94, 1.04, 1.13):
        rod("Grip leather wrap", (0.1, -0.12, z), (0.29, -0.12, z + 0.035), 0.018, dark, collection, 8)
    ico("Moonstone bow nock", (0.29, -0.04, 1.77), (0.09, 0.07, 0.1), blue, collection, 2)
    ico("Yew root pommel", (0.04, -0.04, 0.08), (0.09, 0.07, 0.1), green, collection, 2)


def build_moon_arrow(collection, mats):
    steel, dark, gold, _ruby, green, blue, _purple = mats
    rod("Polished ash arrow shaft", (-0.88, 0, 0.92), (0.72, 0, 0.92), 0.038, gold, collection, 12)
    rod("Moon-silver arrowhead", (0.68, 0, 0.92), (1.0, 0, 0.92), 0.145, steel, collection, 12, 0.0)
    rod("Arrowhead central ridge", (0.72, -0.03, 0.92), (0.97, -0.03, 0.92), 0.025, blue, collection, 8, 0.0)
    for side in (-1, 1):
        curve("Green fletching", [(-0.82, 0, 0.92), (-0.66, 0, 0.84 + side * 0.12),
                                   (-0.42, 0, 0.92)], 0.045, green, collection)
        rod("Silver fletching rib", (-0.8, -0.025, 0.92), (-0.48, -0.025, 0.92 + side * 0.075),
            0.012, steel, collection, 8, 0.006)


def build_aura_storm(collection, mats):
    steel, dark, gold, _ruby, _green, blue, _purple = mats
    torus("Storm boundary", (0, 0, 0.08), 0.92, 0.045, blue, collection)
    torus("Storm inner circuit", (0, 0, 0.1), 0.68, 0.025, steel, collection)
    for i in range(12):
        angle = math.tau * i / 12
        x, y = math.cos(angle), math.sin(angle)
        rod("Storm rune spoke", (x * 0.66, y * 0.66, 0.14), (x * 0.88, y * 0.88, 0.14), 0.035, gold, collection, 8, 0.012)
        ico("Storm rune node", (x * 0.92, y * 0.92, 0.12), (0.09, 0.09, 0.06), blue, collection, 2)
    for i in range(6):
        angle = math.tau * i / 6
        x, y = math.cos(angle), math.sin(angle)
        curve("Branching lightning rune", [(x * 0.4, y * 0.4, 0.15), (x * 0.52, y * 0.34, 0.15), (x * 0.59, y * 0.5, 0.15), (x * 0.72, y * 0.43, 0.15)], 0.025, blue, collection)


def build_aura_phoenix(collection, mats):
    _steel, dark, gold, ruby, _green, _blue, _purple = mats
    torus("Phoenix ash circle", (0, 0, 0.08), 0.88, 0.05, gold, collection)
    torus("Phoenix inner ember ring", (0, 0, 0.11), 0.63, 0.026, ruby, collection)
    for i in range(14):
        angle = math.tau * i / 14
        x, y = math.cos(angle), math.sin(angle)
        base = (x * 0.68, y * 0.68, 0.14)
        tip = (x * (0.86 + 0.14 * (i % 3)), y * (0.86 + 0.14 * (i % 3)), 0.38 + 0.11 * (i % 2))
        rod("Phoenix flame petal", base, tip, 0.095, ruby if i % 2 else gold, collection, 10, 0.006)
        ico("Glowing ember", (x * 0.9, y * 0.9, 0.19), (0.055, 0.055, 0.05), ruby, collection, 2)
    for i in range(4):
        angle = math.tau * i / 4 + 0.2
        curve("Phoenix feather sigil", [(math.cos(angle) * 0.22, math.sin(angle) * 0.22, 0.16),
                                         (math.cos(angle + 0.18) * 0.42, math.sin(angle + 0.18) * 0.42, 0.16),
                                         (math.cos(angle - 0.1) * 0.58, math.sin(angle - 0.1) * 0.58, 0.16)],
              0.025, gold, collection)


def build_aura_worldroot(collection, mats):
    _steel, dark, gold, _ruby, green, _blue, purple = mats
    torus("Worldroot outer growth ring", (0, 0, 0.05), 0.9, 0.04, dark, collection)
    torus("Worldroot living filament", (0, 0, 0.09), 0.68, 0.024, green, collection)
    for i in range(16):
        angle = math.tau * i / 16
        x, y = math.cos(angle), math.sin(angle)
        sweep = 0.18 if i % 2 else -0.15
        curve("Worldroot tendril", [(x * 0.48, y * 0.48, 0.12),
                                    (math.cos(angle + sweep) * 0.65, math.sin(angle + sweep) * 0.65, 0.19),
                                    (x * 0.82, y * 0.82, 0.3),
                                    (math.cos(angle - sweep) * 0.98, math.sin(angle - sweep) * 0.98, 0.12)],
              0.034 if i % 3 else 0.05, dark if i % 3 else gold, collection)
        if i % 2 == 0:
            ico("Root leaf glint", (x * 0.72, y * 0.72, 0.23), (0.12, 0.07, 0.035), green, collection, 2)
    for i in range(8):
        angle = math.tau * i / 8
        x, y = math.cos(angle), math.sin(angle)
        rod("Root rune", (x * 0.35, y * 0.35, 0.14), (x * 0.51, y * 0.51, 0.14), 0.025, purple, collection, 8, 0.01)


def build_assets():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene, camera = setup_studio()
    steel = material("Moon-silver steel", (0.48, 0.56, 0.68), 0.94, 0.22)
    dark = material("Night-forged iron", (0.035, 0.046, 0.075), 0.86, 0.3)
    gold = material("Old reliquary gold", (0.7, 0.39, 0.09), 0.88, 0.24)
    ruby = material("Heartblood enamel", (0.34, 0.012, 0.04), 0.22, 0.17, (0.8, 0.02, 0.06), 1.3)
    green = material("Elder moss crystal", (0.035, 0.42, 0.18), 0.38, 0.16, (0.08, 0.72, 0.28), 1.25)
    blue = material("Stormglass", (0.035, 0.24, 0.64), 0.45, 0.12, (0.07, 0.42, 1.0), 1.55)
    purple = material("Soul amethyst", (0.28, 0.055, 0.55), 0.5, 0.16, (0.5, 0.08, 0.92), 1.2)
    material("Ivory bone", (0.72, 0.65, 0.48), 0.08, 0.36)
    mats = (steel, dark, gold, ruby, green, blue, purple)

    assets = [
        ("loot_mantle", "loot_mantle.png", build_mantle),
        ("loot_boots", "loot_boots.png", build_boots),
        ("loot_charm", "loot_charm.png", build_charm),
        ("loot_moss_heart", "loot_moss_heart.png", build_heart),
        ("loot_ring", "loot_ring.png", build_ring),
        ("loot_pendant", "loot_pendant.png", build_pendant),
        ("loot_lantern", "loot_lantern.png", build_lantern),
        ("loot_chalice", "loot_chalice.png", build_chalice),
        ("loot_crown", "loot_crown.png", build_crown),
        ("loot_worldroot", "loot_worldroot.png", build_worldroot),
        ("weapon_moon_bow", "weapon_moon_bow.png", build_moonbow),
        ("weapon_moon_arrow", "weapon_moon_arrow.png", build_moon_arrow),
        ("aura_storm", "aura_storm.png", build_aura_storm),
        ("aura_phoenix", "aura_phoenix.png", build_aura_phoenix),
        ("aura_worldroot", "aura_worldroot.png", build_aura_worldroot),
    ]
    collections = []
    for name, filename, builder in assets:
        collection = new_collection(name)
        builder(collection, mats)
        collections.append(collection)
        for other in collections:
            other.hide_render = other != collection
        for rig in scene.collection.children:
            if rig.name.startswith("Studio"):
                rig.hide_render = False
        if name.startswith("aura_"):
            camera.location = (0, 0, 8)
            camera.rotation_euler = (0, 0, 0)
            camera.data.ortho_scale = 2.4
        elif name.startswith("weapon_"):
            camera.location = (0, -8, 2.5)
            camera.rotation_euler = (Vector((0, 0, 0.92)) - camera.location).to_track_quat("-Z", "Y").to_euler()
            camera.data.ortho_scale = 2.4
        else:
            camera.location = (3.7, -7.5, 4.25)
            camera.rotation_euler = (Vector((0, 0, 0.92)) - camera.location).to_track_quat("-Z", "Y").to_euler()
            camera.data.ortho_scale = 2.4
        scene.render.filepath = os.path.join(OUT_DIR, filename)
        bpy.ops.render.render(write_still=True)
        print("LOOT_ICON_RENDERED:", filename)
    for collection in collections:
        collection.hide_render = False
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("LOOT_BLEND_SAVED:", BLEND_OUT)


if __name__ == "__main__":
    build_assets()
