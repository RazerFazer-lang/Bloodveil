"""Render Bloodveil's hand-built 3D title artwork in Blender."""

import math
import os

import bpy
from mathutils import Vector


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART_DIR = os.path.join(ROOT, "assets", "art")
os.makedirs(ART_DIR, exist_ok=True)
BLEND_PATH = os.path.join(ROOT, "blender", "bloodveil_title_cinematic.blend")
IMAGE_PATH = os.path.join(ART_DIR, "menu_cinematic.png")


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.materials, bpy.data.curves, bpy.data.meshes, bpy.data.cameras, bpy.data.lights):
        for datablock in list(datablocks):
            if datablock.users == 0:
                datablocks.remove(datablock)


def material(name, color, metallic=0.0, roughness=0.55, emission=None, strength=0.0):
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
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def use_mat(obj, mat):
    obj.data.materials.append(mat)
    return obj


def cube(name, loc, size, mat, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    use_mat(obj, mat)
    if bevel > 0.0:
        mod = obj.modifiers.new("Worn stone edges", "BEVEL")
        mod.width = bevel
        mod.segments = 6
        obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    return obj


def cylinder(name, loc, radius, depth, mat, vertices=48, rotation=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    if rotation is not None:
        obj.rotation_euler = rotation
    use_mat(obj, mat)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def ico(name, loc, scale, mat, subdivisions=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    use_mat(obj, mat)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def curve(name, points, radius, mat):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.resolution_u = 2
    data.bevel_depth = radius
    data.bevel_resolution = 3
    spline = data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, co in zip(spline.points, points):
        point.co = (*co, 1.0)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    use_mat(obj, mat)
    return obj


def pointed_arch(name, center_x, y, base_z, shoulder_z, apex_z, half_width, mat, radius):
    left = [(center_x - half_width, y, base_z), (center_x - half_width, y, shoulder_z)]
    right = [(center_x + half_width, y, shoulder_z), (center_x + half_width, y, base_z)]
    for i in range(1, 21):
        t = i / 20.0
        left.append((center_x - half_width + half_width * t, y, shoulder_z + (apex_z - shoulder_z) * (1.0 - (1.0 - t) ** 2)))
        right.insert(1, (center_x + half_width - half_width * t, y, shoulder_z + (apex_z - shoulder_z) * (1.0 - (1.0 - t) ** 2)))
    curve(name + " left rib", left, radius, mat)
    curve(name + " right rib", right, radius, mat)


def polygon_mesh(name, vertices, faces, mat):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def add_area(name, loc, target, color, power, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = power
    data.color = color
    data.shape = "DISK"
    data.size = size
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    return obj


def add_material_noise(mat, scale, detail, roughness, bump_strength, distance):
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    tex = nodes.new("ShaderNodeTexNoise")
    tex.inputs["Scale"].default_value = scale
    tex.inputs["Detail"].default_value = detail
    tex.inputs["Roughness"].default_value = roughness
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.18
    ramp.color_ramp.elements[0].color = (0.012, 0.015, 0.025, 1.0)
    ramp.color_ramp.elements[1].position = 0.82
    ramp.color_ramp.elements[1].color = (0.17, 0.155, 0.17, 1.0)
    links.new(tex.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = distance
    links.new(tex.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], nodes.get("Principled BSDF").inputs["Normal"])


def build_scene():
    clear_scene()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 144
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.film_transparent = False
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 64
    scene.render.image_settings.color_depth = "8"
    scene.render.filepath = IMAGE_PATH
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = -0.15
    scene.view_settings.gamma = 1.0
    scene.render.film_transparent = False
    scene.world.color = (0.008, 0.006, 0.014)
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.008, 0.009, 0.021, 1.0)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.24
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = IMAGE_PATH

    # A thin volumetric layer catches the moonbeams and softens distant stone.
    haze_mat = bpy.data.materials.new("Nave haze | moonlit particulate")
    haze_mat.use_nodes = True
    haze_mat.node_tree.nodes.clear()
    haze_out = haze_mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    haze_volume = haze_mat.node_tree.nodes.new("ShaderNodeVolumePrincipled")
    haze_volume.inputs["Color"].default_value = (0.25, 0.28, 0.4, 1.0)
    haze_volume.inputs["Density"].default_value = 0.006
    haze_volume.inputs["Anisotropy"].default_value = 0.25
    haze_mat.node_tree.links.new(haze_volume.outputs["Volume"], haze_out.inputs["Volume"])
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(5.0, -0.8, 3.2))
    haze = bpy.context.object
    haze.name = "Thin moonlit nave haze"
    haze.dimensions = (20.0, 20.0, 7.0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    haze.data.materials.append(haze_mat)

    stone = material("Basalt | rain worn", (0.055, 0.06, 0.085), 0.18, 0.82)
    stone_dark = material("Basalt | deep shadow", (0.018, 0.021, 0.036), 0.08, 0.93)
    stone_edge = material("Basalt | cut edges", (0.12, 0.105, 0.13), 0.32, 0.44)
    iron = material("Black iron", (0.025, 0.021, 0.03), 0.84, 0.24)
    glass_red = material("Lancet glass | blood", (0.32, 0.012, 0.035), 0.02, 0.32, (0.92, 0.022, 0.06), 3.2)
    glass_amber = material("Lancet glass | amber", (0.34, 0.12, 0.018), 0.02, 0.34, (0.96, 0.28, 0.035), 2.0)
    moon_mat = material("Blood moon | mineral glow", (0.24, 0.012, 0.028), 0.0, 0.9, (0.9, 0.035, 0.07), 3.0)
    moon_dark = material("Moon craters", (0.06, 0.008, 0.023), 0.0, 0.95)
    ember_mat = material("Embers", (0.72, 0.08, 0.025), 0.0, 0.4, (1.0, 0.095, 0.02), 3.0)
    cloth = material("Hunter | soot dyed wool", (0.018, 0.015, 0.022), 0.0, 0.92)
    leather = material("Hunter | oxblood leather", (0.12, 0.018, 0.029), 0.08, 0.52)
    pale = material("Hunter | moonlit steel", (0.18, 0.17, 0.19), 0.83, 0.23)
    skin = material("Hunter | shadowed face", (0.026, 0.017, 0.021), 0.0, 0.88)
    ground_mat = material("Wet flagstones", (0.034, 0.037, 0.052), 0.22, 0.32)
    add_material_noise(stone, 5.0, 4.0, 0.72, 0.18, 0.065)
    add_material_noise(ground_mat, 13.0, 2.5, 0.68, 0.15, 0.025)
    add_material_noise(leather, 28.0, 3.0, 0.74, 0.18, 0.028)
    add_material_noise(cloth, 38.0, 3.0, 0.8, 0.22, 0.02)
    add_material_noise(iron, 42.0, 2.0, 0.72, 0.12, 0.012)

    # A long, quiet left side gives the game title and menu room to breathe.
    cube("Cathedral floor", (1.0, 0.0, -0.42), (28.0, 38.0, 0.75), ground_mat, 0.08)
    for wall_x, wall_width in ((0.15, 2.0), (4.2, 0.42), (7.0, 0.42), (10.45, 2.7)):
        cube("Rear nave wall | masonry bay", (wall_x, 6.5, 3.5), (wall_width, 1.1, 7.5), stone_dark, 0.12)
    cube("Rear nave upper course", (5.6, 6.5, 7.3), (10.5, 1.1, 1.1), stone, 0.12)
    cube("North buttress", (0.2, 4.7, 3.8), (1.0, 3.0, 8.4), stone, 0.12)
    cube("South buttress", (11.0, 4.7, 3.8), (1.0, 3.0, 8.4), stone, 0.12)

    # Triple lancet window, with a bright central opening framing the moon.
    for x in (2.8, 5.6, 8.4):
        pointed_arch("Carved lancet", x, 5.85, 0.05, 4.45, 6.25, 1.22, stone_edge, 0.18)
        pointed_arch("Iron tracery", x, 5.55, 0.12, 4.12, 5.82, 0.88, iron, 0.055)
        if x == 5.6:
            center_x = 5.6
            colors = (glass_red, glass_amber, glass_red)
        else:
            center_x = x
            colors = (glass_red, glass_red, glass_amber)
        if x != 5.6:
            for pane_i, dx in enumerate((-0.52, 0.0, 0.52)):
                w = 0.31
                left = center_x + dx - w
                right = center_x + dx + w
                apex = 5.54 if abs(dx) < 0.01 else 4.76
                verts = [(left, 6.0, 0.45), (right, 6.0, 0.45), (right, 6.0, apex - 0.5), (center_x + dx, 6.0, apex), (left, 6.0, apex - 0.5)]
                polygon_mesh("Stained glass", verts, [(0, 1, 2, 3, 4)], colors[pane_i])
        curve("Window mullion", [(x, 5.5, 0.5), (x, 5.5, 5.6)], 0.07, iron)
        curve("Window crossbar", [(x - 0.72, 5.48, 2.45), (x + 0.72, 5.48, 2.45)], 0.055, iron)

    # Ribbed vaults and worn support piers make the room feel architectural, not like a flat backdrop.
    for x in (0.9, 3.6, 6.4, 9.2, 11.6):
        cylinder("Clustered pier", (x, 3.5, 3.25), 0.32, 6.3, stone_edge, 16)
        cube("Pier capital", (x, 3.5, 6.28), (0.95, 0.92, 0.36), stone_edge, 0.1)
    for x in (2.7, 5.6, 8.5):
        curve("Vault rib", [(x - 2.0, 2.4, 6.3), (x - 1.0, 2.4, 7.3), (x, 2.4, 7.75), (x + 1.0, 2.4, 7.3), (x + 2.0, 2.4, 6.3)], 0.16, stone_edge)

    # Blood moon sits behind the centre window; small dimples break the perfect sphere.
    ico("Blood moon", (5.6, 9.2, 5.7), (1.72, 0.34, 1.72), moon_mat, 4)
    for i, (dx, dz, radius) in enumerate(((-0.56, 0.42, 0.17), (0.34, 0.71, 0.11), (0.72, 0.04, 0.21), (-0.18, -0.54, 0.12), (-0.89, -0.36, 0.09), (0.26, -0.28, 0.08))):
        ico("Moon scar %02d" % i, (5.6 + dx, 8.83, 5.7 + dz), (radius, 0.035, radius * 0.72), moon_dark, 2)

    # Broken pews and grave markers in the lower right; keep the left foreground nearly black.
    for i, x in enumerate((1.7, 2.8, 8.9, 10.1, 11.4)):
        y = -1.5 + (i % 2) * 0.9
        height = 0.75 + (i % 3) * 0.22
        cube("Fallen pew", (x, y, 0.16), (1.7, 0.22, 0.22), stone_edge, 0.06).rotation_euler[1] = -0.05 + 0.08 * (i % 2)
        cube("Grave marker", (x + 0.35, y + 1.7, height * 0.5), (0.58, 0.3, height), stone, 0.09)
        cube("Grave crossbar", (x + 0.35, y + 1.52, height * 0.66), (0.84, 0.32, 0.14), stone_edge, 0.04)

    # Hunter silhouette in the right third, rim-lit by the stained glass.
    hx, hy = 6.9, -3.2
    cylinder("Hunter boots", (hx - 0.17, hy, 0.22), 0.13, 0.43, leather, 12, (0.05, 0.0, -0.08))
    cylinder("Hunter boots", (hx + 0.16, hy, 0.22), 0.13, 0.43, leather, 12, (-0.05, 0.0, 0.08))
    cylinder("Hunter greaves", (hx - 0.17, hy, 0.7), 0.12, 0.58, pale, 12)
    cylinder("Hunter greaves", (hx + 0.16, hy, 0.7), 0.12, 0.58, pale, 12)
    ico("Hunter torso", (hx, hy, 1.48), (0.38, 0.27, 0.65), cloth, 5)
    ico("Hunter breastplate", (hx, hy - 0.19, 1.57), (0.31, 0.12, 0.38), iron, 4)
    ico("Hunter shoulder plate", (hx - 0.3, hy - 0.03, 1.77), (0.27, 0.31, 0.22), pale, 4)
    ico("Hunter shoulder plate", (hx + 0.3, hy - 0.03, 1.77), (0.27, 0.31, 0.22), pale, 4)
    ico("Hunter head", (hx, hy - 0.02, 2.24), (0.235, 0.23, 0.29), skin, 5)
    ico("Hunter collar", (hx, hy - 0.02, 2.02), (0.34, 0.27, 0.16), leather, 4)
    # Tailored cowl and layered armor catch thin red and blue edge light.
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=0.31, radius2=0.1, depth=0.53, location=(hx, hy + 0.05, 2.46))
    hood = bpy.context.object
    hood.name = "Tailored hunter hood"
    hood_bevel = hood.modifiers.new("Soft cloth edge", "BEVEL")
    hood_bevel.width = 0.055
    hood_bevel.segments = 4
    hood.modifiers.new("Weighted hood normals", "WEIGHTED_NORMAL")
    use_mat(hood, cloth)
    cylinder("Hunter upper arm | left", (hx - 0.46, hy, 1.48), 0.12, 0.54, cloth, 32, (0.0, 0.12, -0.38))
    cylinder("Hunter upper arm | right", (hx + 0.46, hy, 1.46), 0.12, 0.52, leather, 32, (0.0, -0.1, 0.36))
    cylinder("Hunter bracer | left", (hx - 0.56, hy - 0.01, 1.18), 0.13, 0.25, pale, 32, (0.0, 0.12, -0.38))
    cylinder("Hunter bracer | right", (hx + 0.56, hy - 0.03, 1.18), 0.13, 0.25, iron, 32, (0.0, -0.1, 0.36))
    curve("Crossed harness", [(hx - 0.22, hy - 0.31, 1.84), (hx - 0.08, hy - 0.33, 1.55), (hx + 0.12, hy - 0.31, 1.31)], 0.037, leather)
    curve("Harness buckle", [(hx - 0.04, hy - 0.35, 1.56), (hx + 0.08, hy - 0.35, 1.56)], 0.018, pale)
    for z in (0.49, 0.74, 1.0):
        cylinder("Greave fastening", (hx + 0.16, hy - 0.02, z), 0.133, 0.045, leather, 32)
    # Torn cloak, assembled as a physical mesh rather than a painted cutout.
    cape_vertices = [(hx - 0.22, hy + 0.15, 1.92), (hx + 0.22, hy + 0.15, 1.92), (hx + 0.58, hy + 0.48, 0.18), (hx + 0.1, hy + 0.49, 0.42), (hx - 0.46, hy + 0.48, 0.12)]
    polygon_mesh("Hunter torn cloak", cape_vertices, [(0, 1, 2, 3, 4)], cloth)
    # Scythe with a forged crescent blade, metal spine, and a narrow blood edge.
    cylinder("Scythe haft", (hx + 0.67, hy - 0.04, 1.68), 0.047, 2.65, iron, 12, (0.0, -0.16, 0.03))
    blade_y = hy - 0.08
    polygon_mesh("Forged scythe crescent", [
        (hx + 0.68, blade_y, 2.83), (hx + 0.32, blade_y, 3.12), (hx - 0.08, blade_y, 3.26),
        (hx - 0.45, blade_y, 3.21), (hx - 0.77, blade_y, 3.02), (hx - 0.58, blade_y - 0.015, 3.13),
        (hx - 0.32, blade_y - 0.015, 3.2), (hx + 0.02, blade_y - 0.015, 3.14), (hx + 0.38, blade_y - 0.015, 2.94),
    ], [(0, 1, 2, 3, 4, 5, 6, 7, 8)], pale)
    curve("Scythe blood edge", [(hx - 0.77, blade_y - 0.025, 3.02), (hx - 0.48, blade_y - 0.025, 3.13), (hx - 0.12, blade_y - 0.025, 3.19), (hx + 0.18, blade_y - 0.025, 3.11)], 0.013, glass_red)

    # Sparse sparks catch the light; a soft floor haze avoids the sterile studio look.
    for i in range(54):
        x = 1.0 + ((i * 37) % 103) / 10.0
        y = -1.0 + ((i * 19) % 73) / 12.0
        z = 0.14 + ((i * 29) % 53) / 10.0
        size = 0.018 + (i % 4) * 0.009
        ico("Suspended ember", (x, y, z), (size, size, size * 1.8), ember_mat, 1)

    # Torch fixtures on the stone piers.
    for x in (2.5, 8.7):
        cylinder("Wall sconce", (x, 5.15, 3.0), 0.15, 0.42, iron, 12)
        flame = ico("Sconce flame", (x, 5.0, 3.34), (0.11, 0.12, 0.27), ember_mat, 2)
        light_data = bpy.data.lights.new("Warm candle", "POINT")
        light_data.energy = 48
        light_data.color = (1.0, 0.21, 0.06)
        light_data.shadow_soft_size = 0.42
        light_obj = bpy.data.objects.new("Warm candle", light_data)
        bpy.context.collection.objects.link(light_obj)
        light_obj.location = flame.location

    add_area("Moonlight through glass", (5.5, 5.0, 6.2), (6.2, -2.0, 1.4), (0.35, 0.38, 0.76), 1050, 5.5)
    add_area("Blood rim", (9.5, 4.8, 4.8), (7.4, -2.7, 1.5), (0.82, 0.045, 0.12), 850, 3.5)
    add_area("Hunter front edge", (5.3, -6.0, 3.6), (6.8, -3.2, 1.4), (0.62, 0.18, 0.21), 160, 2.4)
    add_area("Low candle bounce", (3.4, 0.0, 1.2), (4.5, 1.0, 0.0), (0.82, 0.12, 0.055), 240, 2.0)

    # Wide cinematic view with the architecture weighted to the right.
    camera_data = bpy.data.cameras.new("Title camera")
    camera = bpy.data.objects.new("Title camera", camera_data)
    bpy.context.collection.objects.link(camera)
    camera.location = (0.0, -19.5, 5.1)
    target = Vector((4.1, 2.6, 3.2))
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera_data.lens = 45
    scene.camera = camera

    # Give the saved project a useful camera view on open.
    bpy.context.view_layer.objects.active = camera
    camera.select_set(True)
    for obj in bpy.context.selected_objects:
        if obj != camera:
            obj.select_set(False)


if __name__ == "__main__":
    build_scene()
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    bpy.ops.render.render(write_still=True)
    print("MENU_RENDER_SAVED:", IMAGE_PATH)
