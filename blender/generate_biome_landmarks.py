"""Build distinct Blender-rendered landmarks for Bloodveil's arenas."""

import math
import os

import bpy
from mathutils import Vector


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "blender_renders")
BLEND_PATH = os.path.join(ROOT, "blender", "bloodveil_biome_landmarks.blend")
os.makedirs(OUT_DIR, exist_ok=True)


def collection(name):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link(obj, col):
    for existing in list(obj.users_collection):
        existing.objects.unlink(obj)
    col.objects.link(obj)
    return obj


def material(name, color, metallic=0.0, roughness=0.65, emission=None, strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        else:
            bsdf.inputs["Emission"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def add_surface_noise(mat, low_color, high_color, bump_strength=0.18, bump_distance=0.06):
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 5.5
    noise.inputs["Detail"].default_value = 4.0
    noise.inputs["Roughness"].default_value = 0.78
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.18
    ramp.color_ramp.elements[0].color = (*low_color, 1.0)
    ramp.color_ramp.elements[1].position = 0.84
    ramp.color_ramp.elements[1].color = (*high_color, 1.0)
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = bump_distance
    tex_coord = nodes.new("ShaderNodeTexCoord")
    links.new(tex_coord.outputs["Generated"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])


def cube(name, col, loc, size, mat, bevel=0.04, rotation=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if bevel > 0.0:
        mod = obj.modifiers.new("Chipped edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        obj.modifiers.new("Weighted stone normals", "WEIGHTED_NORMAL")
    return link(obj, col)


def ico(name, col, loc, scale, mat, subdivisions=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    return link(obj, col)


def beam(name, col, start, end, radius_start, radius_end, mat, vertices=9):
    start_v = Vector(start)
    end_v = Vector(end)
    direction = end_v - start_v
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices,
        radius1=radius_start,
        radius2=radius_end,
        depth=direction.length,
        location=(start_v + end_v) * 0.5,
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return link(obj, col)


def curve(name, col, points, radius, mat):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.resolution_u = 2
    data.bevel_depth = radius
    data.bevel_resolution = 2
    spline = data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for p, xyz in zip(spline.points, points):
        p.co = (*xyz, 1.0)
    obj = bpy.data.objects.new(name, data)
    col.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def tapered_curve(name, col, points, radii, radius, mat):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.resolution_u = 12
    data.bevel_depth = radius
    data.bevel_resolution = 4
    spline = data.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, coordinates, taper in zip(spline.bezier_points, points, radii):
        point.co = coordinates
        point.radius = taper
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, data)
    col.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def mesh_triangles(name, col, vertices, faces, mat):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.materials.append(mat)
    data.update()
    obj = bpy.data.objects.new(name, data)
    col.objects.link(obj)
    return obj


def add_area(col, name, location, target, color, power, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = power
    data.color = color
    data.shape = "DISK"
    data.size = size
    obj = bpy.data.objects.new(name, data)
    col.objects.link(obj)
    obj.location = location
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    return obj


def build_dead_tree(col, mats):
    bark, root_glow = mats
    roots = [((-0.15, 0.02, 0.1), (-0.9, -0.02, 0.04)), ((0.0, 0.02, 0.09), (0.65, -0.05, 0.05)), ((0.1, 0.03, 0.1), (0.05, 0.72, 0.04))]
    for i, (start, end) in enumerate(roots):
        beam(f"Exposed root {i + 1}", col, start, end, 0.17, 0.05, bark)
    trunk = [(0.0, 0.02, 0.12), (-0.12, 0.0, 0.85), (0.08, 0.05, 1.55), (-0.02, 0.08, 2.12)]
    tapered_curve("Twisted ash trunk", col, trunk, [1.0, 0.88, 0.66, 0.36], 0.205, bark)
    branches = [
        [(-0.02, 0.08, 1.32), (-0.62, 0.05, 1.72), (-1.12, 0.08, 1.68), (-1.48, 0.02, 2.02)],
        [(-0.62, 0.05, 1.72), (-0.78, 0.06, 2.2), (-1.08, 0.1, 2.54)],
        [(0.02, 0.06, 1.56), (0.63, 0.03, 1.86), (1.14, 0.07, 1.82), (1.47, 0.0, 2.28)],
        [(0.63, 0.03, 1.86), (0.72, 0.05, 2.3), (0.54, 0.0, 2.62)],
        [(-0.02, 0.08, 2.05), (-0.38, 0.1, 2.45), (-0.34, 0.03, 2.78)],
        [(-0.02, 0.08, 2.05), (0.28, 0.12, 2.39), (0.22, 0.08, 2.77)],
    ]
    for branch_i, points in enumerate(branches):
        tapered_curve(
            f"Tapered ash branch {branch_i + 1}", col, points,
            [1.0, 0.76, 0.48, 0.18][:len(points)],
            max(0.064, 0.105 - branch_i * 0.006), bark,
        )
    for loc, size in [((-0.76, -0.02, 0.28), 0.12), ((0.55, 0.03, 0.22), 0.1), ((-1.0, 0.05, 0.12), 0.08)]:
        ico("Cold grave wisp", col, loc, (size, size * 0.72, size), root_glow, 2)


def build_sacred_tree(col, mats):
    """Create the Smaragdwald landmark with roots, layered foliage, and spores."""
    bark, leaves_dark, leaves_light, leaf_glow, stone = mats
    for i, (start, end) in enumerate([
        ((-0.15, 0.06, 0.12), (-0.92, -0.02, 0.04)),
        ((0.08, 0.02, 0.12), (0.82, -0.06, 0.04)),
        ((0.0, 0.1, 0.18), (0.02, 0.76, 0.05)),
    ]):
        beam(f"Elder root {i + 1}", col, start, end, 0.22, 0.055, bark, 12)
    trunk = [(-0.02, 0.08, 0.08), (-0.1, 0.02, 0.78), (0.05, 0.05, 1.48), (-0.06, 0.1, 2.18), (0.02, 0.14, 2.72)]
    tapered_curve("Elder cedar trunk", col, trunk, [1.0, 0.9, 0.72, 0.52, 0.25], 0.3, bark)
    branches = [
        [(-0.03, 0.04, 1.25), (-0.58, 0.02, 1.7), (-1.02, 0.08, 1.92), (-1.38, 0.12, 2.28)],
        [(0.0, 0.04, 1.5), (0.5, 0.0, 1.85), (0.92, 0.04, 2.2), (1.3, 0.09, 2.5)],
        [(-0.04, 0.1, 2.0), (-0.5, 0.18, 2.38), (-0.74, 0.2, 2.78)],
        [(0.02, 0.1, 2.18), (0.45, 0.2, 2.55), (0.67, 0.21, 2.92)],
    ]
    for i, points in enumerate(branches):
        tapered_curve(f"Cedar bough {i + 1}", col, points, [1.0, 0.72, 0.4, 0.14][:len(points)], 0.13, bark)
    clusters = [
        ((-1.15, 0.06, 2.38), (0.68, 0.46, 0.62)), ((-0.7, 0.18, 2.9), (0.76, 0.52, 0.68)),
        ((-0.03, 0.2, 3.08), (0.82, 0.58, 0.72)), ((0.72, 0.16, 2.86), (0.75, 0.51, 0.65)),
        ((1.14, 0.08, 2.55), (0.62, 0.44, 0.56)), ((0.05, 0.38, 2.62), (0.64, 0.48, 0.58)),
        ((-0.62, -0.04, 2.3), (0.5, 0.36, 0.44)), ((0.63, -0.03, 2.32), (0.52, 0.38, 0.46)),
    ]
    for i, (loc, scale) in enumerate(clusters):
        foliage = ico(f"Emerald canopy cluster {i + 1}", col, loc, scale, leaves_dark if i % 3 else leaves_light, 2)
        foliage.rotation_euler.y = (i % 3 - 1) * 0.11
    for i, (x, y, z) in enumerate([(-0.85, -0.29, 2.48), (-0.16, -0.31, 2.92), (0.63, -0.24, 2.7), (0.08, -0.12, 3.4)]):
        ico(f"Moonlit leaf cluster {i + 1}", col, (x, y, z), (0.16, 0.1, 0.24), leaf_glow, 2)
    # A small carved marker ties the prop to the glowing spring in the full key art.
    cube("Mossed waystone", col, (1.15, -0.23, 0.42), (0.6, 0.3, 0.84), stone, 0.07, (0.0, -0.08, 0.04))
    curve("Waystone rune", col, [(1.15, -0.405, 0.18), (1.15, -0.405, 0.63), (1.31, -0.405, 0.42), (0.99, -0.405, 0.42)], 0.025, leaf_glow)
    for loc in [(-0.98, -0.35, 0.48), (-0.73, -0.42, 0.66), (0.92, -0.25, 0.58)]:
        ico("Floating forest spore", col, loc, (0.035, 0.035, 0.07), leaf_glow, 2)


def build_reliquary_window(col, mats):
    stone, gold, red_glass, blue_glass, violet_glass = mats
    cube("Reliquary plinth", col, (0.0, 0.08, 0.16), (2.05, 0.82, 0.3), stone, 0.07)
    cube("Window backing", col, (0.0, 0.17, 1.12), (1.62, 0.22, 1.82), stone, 0.035)
    colors = [red_glass, blue_glass, violet_glass, red_glass]
    for row in range(3):
        for col_i in range(2):
            x = -0.39 + col_i * 0.78
            z = 0.53 + row * 0.5
            h = 0.43 if row < 2 else 0.36
            pane = cube(f"Stained glass {row}-{col_i}", col, (x, 0.025, z), (0.67, 0.085, h), colors[(row + col_i) % len(colors)], 0.015)
            pane.rotation_euler.y = -0.08 if col_i == 0 else 0.08
    cube("Window mullion", col, (0.0, -0.015, 1.14), (0.075, 0.13, 1.75), gold, 0.015)
    for x in (-0.81, 0.81):
        cube("Carved upright", col, (x, 0.0, 1.1), (0.18, 0.34, 1.95), stone, 0.035)
        for z in (0.45, 1.35):
            cube("Gold reliquary band", col, (x, -0.185, z), (0.21, 0.045, 0.045), gold, 0.012)
    for side in (-1, 1):
        curve("Pointed gothic arch", col, [(side * 0.84, -0.12, 1.56), (side * 0.72, -0.12, 1.94), (side * 0.42, -0.12, 2.27), (0.0, -0.12, 2.43)], 0.07, stone)
    curve("Gilded arch inlay", col, [(-0.72, -0.2, 1.88), (-0.42, -0.2, 2.21), (0.0, -0.2, 2.37), (0.42, -0.2, 2.21), (0.72, -0.2, 1.88)], 0.022, gold)
    ico("Reliquary ruby", col, (0.0, -0.23, 0.32), (0.17, 0.08, 0.17), red_glass, 2)


def build_ember_vent(col, mats):
    basalt, lava, ember = mats
    cube("Cinder plinth", col, (0.0, 0.12, 0.08), (2.05, 1.65, 0.18), basalt, 0.13, (0.0, 0.0, 0.08))
    rocks = [(-0.68, 0.25, 0.34, 0.54), (0.62, 0.26, 0.38, 0.58), (-0.48, 0.82, 0.28, 0.42), (0.53, 0.83, 0.32, 0.44), (-0.88, -0.28, 0.24, 0.33), (0.82, -0.25, 0.28, 0.38)]
    for i, (x, y, sx, sz) in enumerate(rocks):
        ico(f"Broken basalt {i + 1}", col, (x, y, sz * 0.5 + 0.08), (sx, 0.32, sz), basalt, 1)
    fissures = [
        [(-0.68, -0.56, 0.13), (-0.34, -0.3, 0.16), (-0.08, -0.05, 0.2), (-0.18, 0.36, 0.14), (-0.5, 0.74, 0.12)],
        [(0.06, -0.72, 0.13), (0.22, -0.42, 0.18), (-0.02, -0.08, 0.2), (0.18, 0.27, 0.16), (0.54, 0.62, 0.13)],
        [(0.1, -0.02, 0.2), (0.49, -0.16, 0.16), (0.77, -0.45, 0.12)],
    ]
    for i, points in enumerate(fissures):
        curve(f"Molten fissure {i + 1}", col, points, 0.045 if i else 0.06, lava)
    ico("Vent heart", col, (0.0, 0.02, 0.27), (0.32, 0.28, 0.37), lava, 2)
    ico("Rising cinder", col, (0.15, 0.1, 0.72), (0.12, 0.09, 0.24), ember, 2)
    for loc in [(-0.18, 0.0, 0.87), (0.34, 0.15, 0.61), (-0.36, 0.2, 0.55)]:
        ico("Suspended ember", col, loc, (0.045, 0.045, 0.09), ember, 1)


def build_rampart_gargoyle(col, mats):
    stone, wing, eye = mats
    cube("Rain-cut wall", col, (0.0, 0.2, 0.27), (2.3, 0.82, 0.55), stone, 0.07)
    cube("Crenellation left", col, (-0.78, 0.15, 0.77), (0.42, 0.68, 0.5), stone, 0.05, (0.0, 0.0, 0.08))
    cube("Crenellation right", col, (0.78, 0.15, 0.82), (0.42, 0.68, 0.6), stone, 0.05, (0.0, 0.0, -0.06))
    cube("Gargoyle perch", col, (0.0, -0.08, 0.68), (0.7, 0.48, 0.2), stone, 0.04)
    ico("Gargoyle chest", col, (0.0, -0.34, 1.06), (0.38, 0.34, 0.42), stone, 2)
    ico("Gargoyle head", col, (0.0, -0.52, 1.43), (0.28, 0.3, 0.26), stone, 2)
    for side in (-1, 1):
        ico("Gargoyle horn", col, (side * 0.19, -0.48, 1.67), (0.09, 0.12, 0.27), stone, 1).rotation_euler.y = side * -0.3
        ico("Storm-lit eye", col, (side * 0.12, -0.795, 1.45), (0.055, 0.035, 0.06), eye, 2)
        ico("Clawed foot", col, (side * 0.24, -0.49, 0.78), (0.16, 0.24, 0.1), stone, 1)
    mesh_triangles("Left folded wing", col, [(-0.2, -0.2, 1.18), (-0.58, -0.08, 1.5), (-0.97, -0.04, 1.08), (-0.59, -0.12, 0.93), (-0.35, -0.22, 0.9)], [(0, 1, 2), (0, 2, 3), (0, 3, 4)], wing)
    mesh_triangles("Right folded wing", col, [(0.2, -0.2, 1.18), (0.58, -0.08, 1.5), (0.97, -0.04, 1.08), (0.59, -0.12, 0.93), (0.35, -0.22, 0.9)], [(0, 2, 1), (0, 3, 2), (0, 4, 3)], wing)
    curve("Rain channel", col, [(-0.9, -0.31, 0.49), (-0.5, -0.34, 0.45), (0.0, -0.35, 0.47), (0.55, -0.3, 0.42), (1.0, -0.2, 0.4)], 0.018, eye)


def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.compression = 12
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 64
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("Bloodveil transparent studio")
    world.use_nodes = True
    world.node_tree.nodes.get("Background").inputs[0].default_value = (0.055, 0.04, 0.08, 1.0)
    world.node_tree.nodes.get("Background").inputs[1].default_value = 0.5
    scene.world = world

    studio = collection("Studio lights and camera")
    target = (0.0, 0.0, 1.2)
    add_area(studio, "Warm key", (4.0, -5.0, 7.0), target, (1.0, 0.76, 0.58), 540.0, 4.0)
    add_area(studio, "Moon rim", (-4.0, 3.0, 5.5), target, (0.38, 0.57, 1.0), 720.0, 3.5)
    add_area(studio, "Soft fill", (0.0, -4.0, 3.0), target, (0.75, 0.42, 0.34), 190.0, 5.0)
    camera_data = bpy.data.cameras.new("Biome landmark orthographic camera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 4.35
    camera = bpy.data.objects.new("Biome landmark orthographic camera", camera_data)
    studio.objects.link(camera)
    camera.location = (4.3, -6.5, 6.2)
    camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera
    scene.render.filepath = os.path.join(OUT_DIR, "prop_biome_unused.png")
    return scene, studio


def render_landmark(scene, studio, col, filename):
    for child in scene.collection.children:
        child.hide_render = child != studio and child != col
    scene.render.filepath = os.path.join(OUT_DIR, filename)
    bpy.ops.render.render(write_still=True)
    print(f"RENDERED_BIOME_LANDMARK: {filename}")


def main():
    scene, studio = setup_scene()
    wood = material("Living cedar heartwood", (0.16, 0.085, 0.043), metallic=0.0, roughness=0.91)
    fern = material("Deep emerald leaves", (0.025, 0.19, 0.1), metallic=0.0, roughness=0.78)
    fern_light = material("Fern tips", (0.11, 0.36, 0.19), metallic=0.0, roughness=0.76)
    spore = material("Luminous spores", (0.06, 0.45, 0.24), metallic=0.0, roughness=0.2, emission=(0.06, 0.9, 0.38), strength=1.4)
    moss_stone = material("Mossed rune stone", (0.13, 0.2, 0.15), metallic=0.0, roughness=0.88)
    add_surface_noise(wood, (0.08, 0.04, 0.02), (0.23, 0.13, 0.065), 0.2, 0.06)
    forest = collection("Smaragdwald — elder tree and waystone")
    build_sacred_tree(forest, (wood, fern, fern_light, spore, moss_stone))
    
    bark = material("Dead ash bark", (0.075, 0.052, 0.06), metallic=0.05, roughness=0.9)
    cold_wisp = material("Burial blue wisp", (0.18, 0.42, 0.8), metallic=0.1, roughness=0.2, emission=(0.15, 0.36, 1.0), strength=0.9)
    cemetery = collection("Cursed Graveyard — split ash tree")
    build_dead_tree(cemetery, (bark, cold_wisp))

    stone = material("Cathedral aged limestone", (0.23, 0.2, 0.24), metallic=0.12, roughness=0.78)
    add_surface_noise(stone, (0.12, 0.105, 0.135), (0.3, 0.255, 0.29), 0.24, 0.075)
    gold = material("Cathedral tarnished gilt", (0.56, 0.33, 0.12), metallic=0.72, roughness=0.36)
    ruby = material("Sanguine glass", (0.34, 0.012, 0.048), metallic=0.12, roughness=0.18, emission=(0.85, 0.012, 0.07), strength=0.6)
    blue_glass = material("Blue saint glass", (0.035, 0.15, 0.38), metallic=0.1, roughness=0.2, emission=(0.035, 0.28, 0.9), strength=0.45)
    violet_glass = material("Violet saint glass", (0.2, 0.035, 0.3), metallic=0.15, roughness=0.2, emission=(0.4, 0.05, 0.8), strength=0.4)
    cathedral = collection("Blood Cathedral — stained reliquary")
    build_reliquary_window(cathedral, (stone, gold, ruby, blue_glass, violet_glass))

    basalt = material("Scorched basalt", (0.035, 0.028, 0.035), metallic=0.13, roughness=0.87)
    add_surface_noise(basalt, (0.018, 0.014, 0.02), (0.075, 0.055, 0.06), 0.3, 0.09)
    lava = material("Molten bloodstone", (0.38, 0.045, 0.006), metallic=0.08, roughness=0.22, emission=(1.0, 0.095, 0.008), strength=1.4)
    ember = material("Floating cinders", (1.0, 0.22, 0.012), metallic=0.0, roughness=0.12, emission=(1.0, 0.12, 0.005), strength=1.9)
    crypt = collection("Scorched Crypt — living ember vent")
    build_ember_vent(crypt, (basalt, lava, ember))

    castle_stone = material("Rain-worn rampart", (0.12, 0.16, 0.22), metallic=0.16, roughness=0.78)
    add_surface_noise(castle_stone, (0.065, 0.09, 0.135), (0.18, 0.22, 0.29), 0.23, 0.08)
    castle_wing = material("Gargoyle slate", (0.07, 0.09, 0.13), metallic=0.25, roughness=0.65)
    add_surface_noise(castle_wing, (0.03, 0.045, 0.075), (0.105, 0.13, 0.18), 0.2, 0.06)
    storm_eye = material("Storm glass eyes", (0.18, 0.52, 0.92), metallic=0.18, roughness=0.16, emission=(0.22, 0.6, 1.0), strength=1.0)
    castle = collection("Castle Battlements — storm gargoyle")
    build_rampart_gargoyle(castle, (castle_stone, castle_wing, storm_eye))

    render_landmark(scene, studio, cemetery, "prop_biome_dead_tree.png")
    render_landmark(scene, studio, forest, "prop_biome_sacred_tree.png")
    render_landmark(scene, studio, cathedral, "prop_biome_reliquary.png")
    render_landmark(scene, studio, crypt, "prop_biome_ember_vent.png")
    render_landmark(scene, studio, castle, "prop_biome_gargoyle.png")
    for child in scene.collection.children:
        child.hide_render = False
    scene.render.filepath = os.path.join(OUT_DIR, "prop_biome_preview.png")
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"SAVED_BIOME_LANDMARKS_BLEND: {BLEND_PATH}")


if __name__ == "__main__":
    main()
