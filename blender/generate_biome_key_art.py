"""Render handcrafted, atmospheric key art for the Bloodveil expeditions."""

import math
import os
import random
import sys

import bpy
from mathutils import Vector


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART_DIR = os.path.join(ROOT, "assets", "art", "biomes")
BLEND_DIR = os.path.join(ROOT, "blender", "biome_key_art")
os.makedirs(ART_DIR, exist_ok=True)
os.makedirs(BLEND_DIR, exist_ok=True)


def mat(name, color, roughness=0.72, metallic=0.0, emission=None, emission_strength=0.0, noise_scale=8.0, bump_strength=0.16):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 4.0
    noise.inputs["Roughness"].default_value = 0.75
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.035
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    if emission is not None:
        socket = shader.inputs.get("Emission Color") or shader.inputs.get("Emission")
        if socket:
            socket.default_value = (*emission, 1.0)
        shader.inputs["Emission Strength"].default_value = emission_strength
    return material


def set_mat(obj, material):
    obj.data.materials.append(material)
    return obj


def cube(name, location, size, material, bevel=0.06, rotation=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    if rotation is not None:
        obj.rotation_euler = rotation
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    set_mat(obj, material)
    if bevel:
        modifier = obj.modifiers.new("Softly broken edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 3
        obj.modifiers.new("Weighted stone normals", "WEIGHTED_NORMAL")
    return obj


def ico(name, location, scale, material, subdivisions=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    set_mat(obj, material)
    return obj


def smooth_sphere(name, location, scale, material, segments=32, rings=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    set_mat(obj, material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def scatter_canopy_leaves(center, radii, count, templates, rng):
    for i in range(count):
        while True:
            x, y, z = (rng.uniform(-1.0, 1.0) for _ in range(3))
            magnitude = math.sqrt(x * x + y * y + z * z)
            if 0.1 < magnitude <= 1.0:
                break
        shell = rng.uniform(0.88, 1.04) / magnitude
        x *= shell
        y *= shell
        z *= shell
        template = templates[rng.randrange(len(templates))]
        leaf = template.copy()
        leaf.data = template.data
        leaf.hide_render = False
        bpy.context.collection.objects.link(leaf)
        leaf.name = "Cedar leaf %04d" % i
        leaf.location = (center[0] + x * radii[0], center[1] + y * radii[1], center[2] + z * radii[2])
        length = rng.uniform(0.14, 0.24)
        leaf.scale = (length * rng.uniform(0.55, 0.9), length, length)
        leaf.rotation_euler = (rng.uniform(-1.25, 1.25), rng.uniform(-1.1, 1.1), rng.uniform(-math.pi, math.pi))


def make_leaf_template(material):
    mesh = bpy.data.meshes.new("Veined broadleaf mesh")
    vertices = [(0.0, -0.5, 0.0), (-0.38, 0.0, 0.035), (0.0, 0.5, 0.12), (0.38, 0.0, 0.035), (0.0, 0.0, 0.075)]
    faces = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new("Linked broadleaf template", mesh)
    bpy.context.collection.objects.link(obj)
    obj.hide_render = True
    return obj


def foliage_cloud(center, radii, templates, rng, name):
    for cluster_i in range(3):
        offset = tuple(rng.uniform(-0.28, 0.28) * radius for radius in radii)
        cluster_center = tuple(center[i] + offset[i] for i in range(3))
        factor = rng.uniform(0.55, 0.78)
        cluster_radii = tuple(radius * factor for radius in radii)
        smooth_sphere(name + " foliage cluster", cluster_center, cluster_radii, templates[cluster_i % len(templates)].data.materials[0], 24, 16)
        scatter_canopy_leaves(cluster_center, cluster_radii, 40, templates, rng)


def cylinder(name, location, radius, depth, material, vertices=24, rotation=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=location)
    obj = bpy.context.object
    obj.name = name
    if rotation is not None:
        obj.rotation_euler = rotation
    set_mat(obj, material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def beam(name, start, end, radius, material, vertices=12, tip=0.0):
    a = Vector(start)
    b = Vector(end)
    direction = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=tip, depth=direction.length, location=(a + b) * 0.5)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    set_mat(obj, material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def line(name, points, radius, material):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.resolution_u = 12
    data.bevel_depth = radius
    data.bevel_resolution = 4
    spline = data.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, coordinates in zip(spline.bezier_points, points):
        point.co = coordinates
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    set_mat(obj, material)
    return obj


def polygon(name, vertices, material):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], [tuple(range(len(vertices)))])
    mesh.materials.append(material)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def area_light(name, location, target, color, power, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = power
    data.color = color
    data.shape = "DISK"
    data.size = size
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    return obj


def point_light(name, location, color, power, radius):
    data = bpy.data.lights.new(name, "POINT")
    data.energy = power
    data.color = color
    data.shadow_soft_size = radius
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    return obj


def setup(scene_name, background_color, target, file_name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 72
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 12
    scene.render.film_transparent = False
    scene.render.filepath = os.path.join(ART_DIR, file_name)
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = -0.12
    world = bpy.data.worlds.new(scene_name + " · night air")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (*background_color, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.32
    scene.world = world

    # Blender 5.0 moved the compositor tree from Scene.node_tree to an
    # assigned node group. Keep compatibility with Blender 4.x as well.
    if hasattr(scene, "compositing_node_group"):
        compositor = bpy.data.node_groups.new(scene_name + " · compositor", "CompositorNodeTree")
        scene.compositing_node_group = compositor
        scene.render.use_compositing = True
    else:
        scene.use_nodes = True
        compositor = scene.node_tree
    nodes = compositor.nodes
    links = compositor.links
    nodes.clear()
    render_layers = nodes.new("CompositorNodeRLayers")
    glow = nodes.new("CompositorNodeGlare")
    if hasattr(glow, "glare_type"):
        glow.glare_type = "FOG_GLOW"
        glow.quality = "HIGH"
        glow.threshold = 1.15
        glow.size = 7
    else:
        glow.inputs["Type"].default_value = "Fog Glow"
        glow.inputs["Quality"].default_value = "High"
        glow.inputs["Threshold"].default_value = 1.15
        glow.inputs["Size"].default_value = 0.55
    if hasattr(scene, "compositing_node_group"):
        compositor.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        composite = nodes.new("NodeGroupOutput")
        composite.is_active_output = True
    else:
        composite = nodes.new("CompositorNodeComposite")
    links.new(render_layers.outputs["Image"], glow.inputs["Image"])
    links.new(glow.outputs["Image"], composite.inputs["Image"])

    camera_data = bpy.data.cameras.new(scene_name + " · camera")
    camera = bpy.data.objects.new(scene_name + " · camera", camera_data)
    bpy.context.collection.objects.link(camera)
    camera.location = (8.5, -14.5, 8.0)
    camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera_data.lens = 46
    scene.camera = camera
    area_light("Soft moon key", (2.5, -7.5, 10.0), target, (0.50, 0.61, 0.92), 1750, 7.0)
    area_light("Warm low bounce", (-5.0, -3.0, 3.2), target, (0.95, 0.22, 0.10), 560, 5.0)
    area_light("Cold rim", (6.0, 5.0, 7.5), target, (0.24, 0.42, 0.92), 1500, 5.0)
    return scene


def graveyard():
    scene = setup("Cursed Graveyard", (0.012, 0.018, 0.04), (0.0, 0.0, 1.25), "graveyard.png")
    ground = mat("Wet grave soil", (0.04, 0.045, 0.065), 0.48, 0.12, noise_scale=12, bump_strength=0.28)
    stone = mat("Rain-worn grave marble", (0.17, 0.19, 0.24), 0.84, 0.12, noise_scale=7, bump_strength=0.24)
    black = mat("Ancient iron", (0.025, 0.028, 0.043), 0.29, 0.7, noise_scale=4)
    moon = mat("Cold moon", (0.48, 0.57, 0.78), 0.25, 0.0, (0.2, 0.34, 0.75), 0.8)
    wisp = mat("Spirit fire", (0.09, 0.37, 0.9), 0.18, 0.0, (0.06, 0.38, 1.0), 2.1, bump_strength=0.05)
    cube("Uneven cemetery earth", (0, 0, -0.28), (24, 22, 0.6), ground, 0.1)
    ico("Full moon", (-3.5, 5.9, 6.4), (1.55, 0.12, 1.55), moon, 3)
    # Twisted ash tree with continuous tapering limbs.
    beam("Ash trunk", (-2.2, 1.4, 0.0), (-1.9, 1.55, 4.3), 0.48, stone, tip=0.12)
    for start, end, radius in [((-2.0, 1.5, 2.4), (-3.7, 1.3, 3.4), 0.23), ((-3.7, 1.3, 3.4), (-4.2, 1.2, 4.7), 0.13), ((-2.0, 1.5, 3.0), (-0.4, 1.6, 4.1), 0.2), ((-0.4, 1.6, 4.1), (0.0, 1.7, 5.2), 0.1), ((-2.1, 1.5, 3.5), (-2.8, 1.7, 4.9), 0.17), ((-2.8, 1.7, 4.9), (-3.0, 1.8, 5.4), 0.07)]:
        beam("Bare twisted limb", start, end, radius, stone, tip=0.025)
    # Three rows of worn markers build depth and perspective.
    for i, (x, y, h) in enumerate([(-5.3, -1.0, 1.1), (-3.8, -2.0, 1.45), (-1.4, -2.6, 1.2), (1.0, -1.8, 1.65), (3.3, -2.2, 1.0), (5.2, -0.4, 1.35), (-4.3, 2.4, 1.4), (2.0, 2.3, 1.0), (4.2, 3.4, 1.5)]):
        width = 0.6 if i % 2 else 0.74
        cube("Carved gravestone", (x, y, h * 0.5), (width, 0.3, h), stone, 0.08)
        cube("Grave crossbar", (x, y - 0.18, h * 0.68), (width + 0.32, 0.1, 0.15), stone, 0.05)
        if i % 3 == 0:
            ico("Grave votive", (x, y - 0.3, h + 0.12), (0.07, 0.06, 0.12), wisp, 2)
    # Broken iron fence.
    for x in (-5.2, -4.4, -3.6, 3.9, 4.7, 5.5):
        beam("Fence spear", (x, 0.2, 0.0), (x, 0.2, 1.25), 0.045, black, 8, tip=0.0)
    line("Fence rail", [(-5.4, 0.2, 0.65), (-4.5, 0.2, 0.75), (-3.5, 0.2, 0.62)], 0.07, black)
    line("Fence rail", [(3.7, 0.2, 0.62), (4.6, 0.2, 0.74), (5.7, 0.2, 0.64)], 0.07, black)
    for x, y, z in [(-4.4, -1.2, 0.3), (0.5, 0.5, 0.42), (3.1, 0.8, 0.24), (-0.1, -3.0, 0.2)]:
        ico("Cold grave wisp", (x, y, z), (0.08, 0.08, 0.17), wisp, 2)
    point_light("Moonlit grave", (-3.5, 4.5, 6.2), (0.34, 0.48, 1.0), 180, 2.2)
    return scene


def forest():
    scene = setup("Verdant Wilds", (0.008, 0.025, 0.022), (0.0, 0.0, 1.2), "forest.png")
    camera = scene.camera
    camera.location = (9.0, -22.0, 10.2)
    camera.rotation_euler = (Vector((0.0, 0.0, 2.2)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 36
    earth = mat("Mossy forest floor", (0.042, 0.12, 0.075), 0.9, 0.0, noise_scale=13, bump_strength=0.28)
    bark = mat("Old cedar bark", (0.12, 0.075, 0.044), 0.86, 0.0, noise_scale=5, bump_strength=0.38)
    leaf_a = mat("Canopy · deep emerald", (0.018, 0.095, 0.051), 0.9, 0.0, noise_scale=8.5, bump_strength=0.06)
    leaf_b = mat("Canopy · fern light", (0.042, 0.19, 0.087), 0.92, 0.0, noise_scale=9.0, bump_strength=0.05)
    leaf_c = mat("Canopy · moonlit tips", (0.11, 0.27, 0.12), 0.92, 0.0, noise_scale=10, bump_strength=0.04)
    stone = mat("Root-bound forest monolith", (0.18, 0.22, 0.18), 0.92, 0.04, noise_scale=7, bump_strength=0.25)
    glow = mat("Mushroom spores", (0.12, 0.52, 0.34), 0.16, 0.0, (0.055, 0.68, 0.31), 1.5, noise_scale=3, bump_strength=0.02)
    water = mat("Spring water", (0.015, 0.095, 0.12), 0.12, 0.58, (0.005, 0.08, 0.12), 0.35, noise_scale=12, bump_strength=0.05)
    cube("Forest clearing", (0, 0, -0.3), (90, 90, 0.6), earth, 0.15)
    earth_shader = earth.node_tree.nodes.get("Principled BSDF")
    earth_noise = earth.node_tree.nodes.new("ShaderNodeTexNoise")
    earth_noise.inputs["Scale"].default_value = 5.2
    earth_noise.inputs["Detail"].default_value = 7.0
    earth_noise.inputs["Roughness"].default_value = 0.82
    earth_ramp = earth.node_tree.nodes.new("ShaderNodeValToRGB")
    earth_ramp.color_ramp.elements[0].color = (0.009, 0.035, 0.018, 1.0)
    earth_ramp.color_ramp.elements[1].color = (0.075, 0.19, 0.072, 1.0)
    earth.node_tree.links.new(earth_noise.outputs["Fac"], earth_ramp.inputs["Fac"])
    earth.node_tree.links.new(earth_ramp.outputs["Color"], earth_shader.inputs["Base Color"])
    # Ancient cedar with buttress roots, bark plates and a crown of irregular foliage.
    beam("Elder cedar trunk", (-0.5, 2.3, 0.0), (-0.25, 2.4, 5.5), 0.68, bark, 16, tip=0.3)
    for start, end in [((-0.45, 2.3, 0.5), (-2.0, 1.6, 0.05)), ((-0.42, 2.3, 0.6), (0.65, 1.5, 0.05)), ((-0.3, 2.4, 0.8), (-0.9, 3.9, 0.05)), ((-0.25, 2.4, 3.0), (-2.4, 2.3, 4.5)), ((-2.4, 2.3, 4.5), (-3.5, 2.2, 5.7)), ((-0.2, 2.4, 3.5), (1.7, 2.6, 4.7)), ((1.7, 2.6, 4.7), (2.8, 2.6, 5.8)), ((-0.2, 2.4, 4.1), (0.2, 1.8, 6.0))]:
        beam("Cedar limb", start, end, 0.28 if start[2] > 1.0 else 0.42, bark, 12, tip=0.03)
    canopy_specs = [(-4.2, 2.5, 5.2, 1.55), (-2.7, 2.2, 5.9, 1.65), (-1.0, 2.5, 6.25, 1.55), (0.8, 2.5, 6.2, 1.7), (2.5, 2.6, 6.05, 1.6), (4.0, 2.7, 5.6, 1.4), (-2.4, 3.1, 4.9, 1.25), (1.8, 3.1, 5.2, 1.3)]
    leaf_templates = []
    for material in (leaf_a, leaf_b, leaf_c):
        leaf_templates.append(make_leaf_template(material))
    foliage_rng = random.Random(20261214)
    for i, (x, y, z, s) in enumerate(canopy_specs):
        radii = (s, s * 0.82, s * 0.68)
        foliage_cloud((x, y, z), radii, leaf_templates, foliage_rng, "Cedar %02d" % i)
    # Smaller trees form a soft, layered forest edge around the clearing.
    for i, (x, y, height, crown) in enumerate([(-7.2, 4.6, 5.2, 1.45), (6.6, 4.2, 5.7, 1.55), (-8.0, -0.2, 4.4, 1.35), (7.9, 0.9, 4.8, 1.4), (5.8, 6.8, 4.2, 1.25)]):
        lean = -0.28 if i % 2 else 0.24
        beam("Distant cedar trunk", (x, y, 0.0), (x + lean, y + 0.1, height), 0.42, bark, 12, tip=0.13)
        for side in (-1, 1):
            beam("Distant cedar bough", (x + lean * 0.65, y, height * 0.62), (x + side * crown * 0.78, y + 0.1, height * 0.84), 0.18, bark, 10, tip=0.04)
        for canopy_i, offset in enumerate((-0.72, 0.0, 0.72)):
            center = (x + lean + offset * crown, y + 0.16, height * 0.92)
            radii = (crown * 0.72, crown * 0.62, crown * 0.58)
            foliage_cloud(center, radii, leaf_templates, foliage_rng, "Forest edge %02d" % canopy_i)
    # Fern rosettes and moss leaves keep the forest floor from reading as an empty stage.
    fern_stem = mat("Fern stems", (0.025, 0.12, 0.05), 0.88, 0.0, noise_scale=6, bump_strength=0.04)
    fern_rng = random.Random(731)
    for plant_i in range(58):
        x = fern_rng.uniform(-7.3, 7.3)
        y = fern_rng.uniform(-4.4, 1.8)
        if abs(y + 3.0) < 0.55 or (abs(x - 1.2) < 1.0 and abs(y + 1.2) < 0.9):
            continue
        leaf_count = fern_rng.randint(6, 9)
        for leaf_i in range(leaf_count):
            angle = math.tau * leaf_i / leaf_count + fern_rng.uniform(-0.28, 0.28)
            length = fern_rng.uniform(0.36, 0.64)
            leaf_template = leaf_templates[fern_rng.randrange(len(leaf_templates))]
            frond = leaf_template.copy()
            frond.data = leaf_template.data
            frond.hide_render = False
            bpy.context.collection.objects.link(frond)
            frond.name = "Fern frond %03d-%02d" % (plant_i, leaf_i)
            frond.location = (x, y, 0.035)
            frond.scale = (length * 0.56, length, length * 0.72)
            frond.rotation_euler = (fern_rng.uniform(0.75, 1.2), fern_rng.uniform(-0.18, 0.18), angle)
            end = (x + math.cos(angle) * length * 0.56, y + math.sin(angle) * length * 0.56, 0.035 + length * 0.42)
            line("Fine fern stem", [(x, y, 0.035), end], 0.009, fern_stem)
    # Shallow water winds around a rune stone in the foreground.
    line("Silver forest stream", [(-5.4, -5.0, 0.015), (-3.4, -3.2, 0.02), (-1.7, -3.0, 0.02), (-0.3, -1.9, 0.02), (1.9, -1.7, 0.02), (4.8, 0.0, 0.02)], 0.33, water)
    cube("Root-bound waystone", (1.2, -1.25, 0.63), (0.82, 0.45, 1.3), stone, 0.1, (0.0, -0.06, 0.06))
    line("Waystone rune", [(1.2, -1.51, 0.35), (1.2, -1.51, 0.95), (1.42, -1.51, 0.68), (1.02, -1.51, 0.68)], 0.028, glow)
    for x, y, z in [(-4.7, -2.0, 0.26), (-3.9, -2.25, 0.18), (3.3, -2.3, 0.16), (4.1, -2.0, 0.22), (2.6, 0.5, 0.3), (-5.1, 0.0, 0.2), (5.1, 1.0, 0.23)]:
        beam("Moon mushroom stem", (x, y, 0.0), (x, y, z), 0.045, stone, 8, tip=0.035)
        ico("Moon mushroom cap", (x, y, z + 0.06), (0.14, 0.12, 0.07), glow, 2)
    for i, (x, y, s) in enumerate([(-6.0, 1.4, 1.3), (-4.2, 0.2, 0.95), (4.2, 1.4, 1.1), (5.8, 0.3, 1.5), (-5.4, -3.4, 0.8), (5.3, -3.1, 0.9)]):
        smooth_sphere("Moss-covered boulder", (x, y, s * 0.35), (s, s * 0.7, s * 0.68), stone, 24, 16)
    point_light("Green wisp among roots", (1.2, -2.0, 1.4), (0.14, 0.85, 0.47), 230, 1.5)
    area_light("Sun shaft through canopy", (-2.8, 0.0, 7.8), (-1.5, -1.0, 0.0), (0.55, 0.9, 0.42), 560, 3.2)
    area_light("Warm fern bounce", (4.2, -5.0, 3.2), (0.0, 0.0, 1.0), (0.7, 0.52, 0.23), 210, 4.2)
    sun_data = bpy.data.lights.new("Green-gold canopy beam", "SUN")
    sun_data.energy = 1.4
    sun_data.angle = math.radians(9.0)
    sun_data.color = (0.62, 0.84, 0.52)
    sun = bpy.data.objects.new("Green-gold canopy beam", sun_data)
    bpy.context.collection.objects.link(sun)
    sun.location = (-4.0, -3.0, 9.0)
    sun.rotation_euler = (Vector((0.4, -0.6, 0.0)) - sun.location).to_track_quat("-Z", "Y").to_euler()
    fog_material = bpy.data.materials.new("Forest aerial perspective")
    fog_material.use_nodes = True
    fog_nodes = fog_material.node_tree.nodes
    fog_nodes.clear()
    volume = fog_nodes.new("ShaderNodeVolumePrincipled")
    volume.inputs["Color"].default_value = (0.13, 0.24, 0.18, 1.0)
    volume.inputs["Density"].default_value = 0.008
    volume.inputs["Anisotropy"].default_value = 0.32
    output = fog_nodes.new("ShaderNodeOutputMaterial")
    fog_material.node_tree.links.new(volume.outputs["Volume"], output.inputs["Volume"])
    fog = cube("Forest morning mist volume", (0.0, 1.0, 11.0), (80.0, 80.0, 22.0), fog_material, bevel=0.0)
    fog.display_type = "WIRE"
    return scene


def cathedral():
    scene = setup("Blood Cathedral", (0.035, 0.008, 0.022), (0.0, 0.0, 1.6), "cathedral.png")
    stone = mat("Black cathedral basalt", (0.095, 0.08, 0.105), 0.62, 0.18, noise_scale=6, bump_strength=0.22)
    gilt = mat("Old altar gold", (0.48, 0.24, 0.075), 0.4, 0.72, noise_scale=9, bump_strength=0.1)
    red = mat("Bloodglass", (0.38, 0.012, 0.052), 0.24, 0.03, (0.86, 0.018, 0.09), 1.2)
    amber = mat("Saintglass amber", (0.35, 0.12, 0.025), 0.18, 0.02, (0.88, 0.22, 0.035), 1.0)
    floor = mat("Polished obsidian", (0.035, 0.025, 0.04), 0.22, 0.28, noise_scale=18, bump_strength=0.12)
    cube("Cathedral nave floor", (0, 0, -0.3), (22, 18, 0.55), floor, 0.1)
    # Deep ribbed arches and clustered stone columns.
    for x in (-5.0, -2.4, 2.4, 5.0):
        cylinder("Clustered nave pillar", (x, 1.8, 2.8), 0.35, 5.6, stone, 20)
        cylinder("Pillar base", (x, 1.8, 0.25), 0.57, 0.5, gilt, 20)
        cube("Pier capital", (x, 1.8, 5.45), (1.1, 0.9, 0.4), stone, 0.1)
    for x in (-3.7, 0.0, 3.7):
        line("Pointed nave arch", [(x - 1.45, 1.5, 5.35), (x - 1.25, 1.5, 6.1), (x - 0.7, 1.5, 6.8), (x, 1.5, 7.18), (x + 0.7, 1.5, 6.8), (x + 1.25, 1.5, 6.1), (x + 1.45, 1.5, 5.35)], 0.14, gilt)
        for pane_i, dx in enumerate((-0.65, 0.0, 0.65)):
            material = red if (pane_i + int(x)) % 2 else amber
            polygon("Lancet of sacred glass", [(x + dx - 0.32, 2.2, 2.2), (x + dx + 0.32, 2.2, 2.2), (x + dx + 0.25, 2.2, 4.85), (x + dx, 2.2, 5.35), (x + dx - 0.25, 2.2, 4.85)], material)
        line("Glass traceries", [(x - 0.95, 2.05, 2.3), (x, 2.05, 5.4), (x + 0.95, 2.05, 2.3)], 0.045, gilt)
    cube("Reliquary altar", (0.0, -2.6, 0.65), (3.2, 1.25, 1.3), stone, 0.14)
    cube("Altar gilt band", (0.0, -3.26, 0.82), (3.32, 0.06, 0.1), gilt, 0.02)
    ico("Living blood chalice", (0.0, -2.45, 1.65), (0.35, 0.28, 0.46), red, 3)
    # Thin blood pool catches the window light across the reflective stone floor.
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=1.0, depth=0.025, location=(0.0, -4.5, -0.005))
    pool = bpy.context.object
    pool.name = "Mirror of blood"
    pool.scale = (2.1, 0.72, 1.0)
    set_mat(pool, red)
    for x in (-4.5, 4.5):
        point_light("Bloodglass caustic", (x, 1.4, 3.4), (1.0, 0.06, 0.13), 250, 1.0)
    area_light("Ritual gold fill", (0.0, -5.0, 5.0), (0.0, 0.0, 2.0), (1.0, 0.32, 0.12), 820, 4.0)
    return scene


def crypt():
    scene = setup("Scorched Crypt", (0.025, 0.008, 0.004), (0.0, 0.0, 1.2), "crypt.png")
    basalt = mat("Black volcanic basalt", (0.035, 0.028, 0.03), 0.84, 0.12, noise_scale=10, bump_strength=0.3)
    lava = mat("Molten bloodstone", (0.4, 0.025, 0.006), 0.12, 0.0, (1.0, 0.07, 0.006), 1.6, bump_strength=0.03)
    copper = mat("Burnished copper", (0.35, 0.085, 0.025), 0.62, 0.26, noise_scale=9)
    smoke = mat("Ash cloud", (0.11, 0.09, 0.09), 0.0, 1.0, noise_scale=3, bump_strength=0.2)
    cube("Volcanic ledge", (0, 0, -0.4), (23, 18, 0.8), basalt, 0.18)
    # Broken cavern walls are built from irregular boulders and cut pillars.
    for i, x in enumerate((-6.3, -4.9, -3.6, 3.8, 5.1, 6.25)):
        height = (2.6, 3.8, 2.1, 3.4, 2.5, 4.0)[i]
        ico("Riven cavern column", (x, 2.6, height * 0.5), (0.75 + 0.12 * (i % 2), 0.74, height * 0.64), basalt, 2)
        beam("Jagged roof tooth", (x, 2.6, height), (x + 0.28, 2.65, height + 1.15), 0.55, basalt, 8, tip=0.04)
    # A bright fissure snakes across the forecourt, contained by fractured stone.
    line("Lava fissure", [(-5.4, -4.4, 0.03), (-2.7, -3.0, 0.04), (-0.8, -3.35, 0.05), (1.2, -1.8, 0.04), (3.6, -1.1, 0.05), (5.0, 0.8, 0.04)], 0.12, lava)
    line("Lava tributary", [(-0.9, -3.35, 0.035), (-1.7, -1.4, 0.04), (-3.0, 0.1, 0.035)], 0.075, lava)
    # Ember vent in the central ground.
    ico("Open vent core", (0.4, -0.45, 0.12), (0.68, 0.58, 0.28), lava, 3)
    for i, angle in enumerate((0.2, 1.25, 2.4, 3.4, 4.5, 5.45)):
        x = 0.4 + math.cos(angle) * 1.5
        y = -0.45 + math.sin(angle) * 1.2
        ico("Split basalt rim", (x, y, 0.35), (0.56, 0.44, 0.56 + 0.12 * (i % 3)), basalt, 2)
    # Scattered glowing embers add depth without turning the whole scene neon.
    for i in range(26):
        x = -4.6 + (i * 37 % 91) / 10.0
        y = -2.0 + (i * 23 % 51) / 12.0
        z = 0.22 + (i * 17 % 30) / 12.0
        ico("Suspended cinder", (x, y, z), (0.035, 0.035, 0.08), lava, 1)
    point_light("Lava bloom", (0.4, -0.4, 0.42), (1.0, 0.12, 0.015), 450, 2.6)
    area_light("Deep amber bounce", (0.0, -5.0, 3.0), (0.0, 0.0, 0.0), (1.0, 0.16, 0.025), 1080, 5.0)
    return scene


def battlements():
    scene = setup("Castle Battlements", (0.008, 0.022, 0.06), (0.0, 0.0, 1.3), "battlements.png")
    stone = mat("Storm-soaked blue granite", (0.07, 0.1, 0.16), 0.71, 0.2, noise_scale=9, bump_strength=0.24)
    iron = mat("Black weather iron", (0.018, 0.028, 0.055), 0.84, 0.18, noise_scale=5)
    storm = mat("Static blue arc", (0.18, 0.52, 1.0), 0.08, 0.0, (0.16, 0.47, 1.0), 2.0, bump_strength=0.02)
    wet = mat("Rain slick parapet", (0.035, 0.05, 0.085), 0.35, 0.16, noise_scale=16, bump_strength=0.12)
    cube("Wet rampart floor", (0, 0, -0.35), (24, 20, 0.7), wet, 0.12)
    # Parapet walls and crenellations frame the storm and create a clear platform silhouette.
    cube("West battlement", (-5.2, 1.8, 1.3), (2.2, 7.5, 2.9), stone, 0.12)
    cube("Eastern merlon wall", (5.35, 1.8, 1.55), (2.4, 7.5, 3.4), stone, 0.14)
    for x in (-6.05, -5.2, -4.35, 4.45, 5.35, 6.25):
        cube("Crenellation tooth", (x, 1.8, 3.08), (0.66, 0.88, 1.0), stone, 0.1)
    # Stair tower behind a lightning struck gargoyle.
    for z, size in [(1.0, 4.6), (2.1, 3.9), (3.1, 3.1), (4.0, 2.25)]:
        cube("Storm watchtower course", (0.1, 4.0, z), (size, 2.3, 0.65), stone, 0.12)
    cylinder("Gargoyle perch", (0.1, 0.2, 1.25), 0.86, 0.28, iron, 12)
    ico("Gargoyle chest", (0.1, -0.1, 2.0), (0.48, 0.37, 0.55), stone, 2)
    ico("Gargoyle head", (0.1, -0.26, 2.75), (0.32, 0.29, 0.3), stone, 2)
    for side in (-1, 1):
        beam("Gargoyle horn", (0.1 + side * 0.18, -0.22, 2.9), (0.1 + side * 0.3, -0.2, 3.45), 0.13, stone, 8, tip=0.01)
        ico("Blue storm eye", (0.1 + side * 0.12, -0.53, 2.77), (0.06, 0.035, 0.065), storm, 2)
        line("Folded stone wing", [(0.1 + side * 0.3, 0.0, 2.45), (0.1 + side * 1.0, 0.15, 3.2), (0.1 + side * 1.55, 0.2, 2.5), (0.1 + side * 1.2, 0.1, 1.85)], 0.12, stone)
    # A branching lightning bolt hits the tower cap; thin offshoots give it natural irregularity.
    line("Lightning strike", [(1.0, 4.2, 8.4), (0.55, 4.05, 7.2), (0.92, 3.9, 6.15), (0.25, 3.7, 5.2), (0.35, 3.5, 4.15)], 0.055, storm)
    line("Lightning fork", [(0.58, 4.0, 7.15), (-0.12, 3.95, 6.65), (-0.55, 3.8, 5.8)], 0.027, storm)
    line("Lightning fork", [(0.9, 3.92, 6.1), (1.55, 3.7, 5.65), (1.82, 3.6, 4.85)], 0.024, storm)
    point_light("Storm flash on stone", (0.45, 3.2, 4.9), (0.28, 0.57, 1.0), 650, 3.5)
    # Rain streaks are simple 3D slivers that catch the backlight.
    for i in range(72):
        x = -7.0 + (i * 29 % 137) / 10.0
        y = -4.0 + (i * 17 % 89) / 10.0
        z = 0.8 + (i * 43 % 75) / 10.0
        line("Rain streak", [(x, y, z), (x - 0.12, y + 0.03, z - 0.55)], 0.008, storm)
    area_light("Lightning rim", (0.0, 3.5, 7.0), (0.0, 0.0, 1.0), (0.16, 0.42, 1.0), 2300, 2.5)
    return scene


def render_world(name, builder, filename):
    scene = builder()
    blend_path = os.path.join(BLEND_DIR, name + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.render.render(write_still=True)
    print("BIOME_KEY_ART_RENDERED:", filename)
    print("BIOME_KEY_ART_BLEND_SAVED:", blend_path)


def main():
    worlds = [
        ("verdant_forest", forest, "forest.png"),
        ("cursed_graveyard", graveyard, "graveyard.png"),
        ("blood_cathedral", cathedral, "cathedral.png"),
        ("scorched_crypt", crypt, "crypt.png"),
        ("castle_battlements", battlements, "battlements.png"),
    ]
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    requested = args[0] if args else ""
    for world in worlds:
        if not requested or requested in (world[0], world[2]):
            render_world(*world)


if __name__ == "__main__":
    main()
