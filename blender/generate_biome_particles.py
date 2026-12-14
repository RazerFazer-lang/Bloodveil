"""Render custom Blender particles used by Bloodveil's in-run biome weather."""

import math
import os

import bpy
from mathutils import Vector


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "blender_renders")
BLEND_DIR = os.path.join(ROOT, "blender", "biome_particles")
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(BLEND_DIR, exist_ok=True)


def material(name, color, emission, strength, metallic=0.0, roughness=0.35):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    noise = mat.node_tree.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 18.0
    noise.inputs["Detail"].default_value = 3.2
    noise.inputs["Roughness"].default_value = 0.72
    bump = mat.node_tree.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.16
    bump.inputs["Distance"].default_value = 0.028
    mat.node_tree.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    mat.node_tree.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def sphere(name, loc, scale, mat, subdivisions=3):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    bevel = obj.modifiers.new("Soft highlights", "BEVEL")
    bevel.width = 0.01
    bevel.segments = subdivisions
    return obj


def curve(name, points, radius, mat):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.resolution_u = 12
    data.bevel_depth = radius
    data.bevel_resolution = 4
    spline = data.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, xyz in zip(spline.bezier_points, points):
        point.co = xyz
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def torus(name, major, minor, z, mat):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=48, minor_segments=10, location=(0, 0, z))
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def rod(name, start, end, radius, mat, radius_tip=None):
    a, b = Vector(start), Vector(end)
    direction = b - a
    bpy.ops.mesh.primitive_cone_add(
        vertices=16,
        radius1=radius,
        radius2=radius if radius_tip is None else radius_tip,
        depth=direction.length,
        location=(a + b) * 0.5,
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)
    bevel = obj.modifiers.new("Crisp particle edges", "BEVEL")
    bevel.width = 0.012
    bevel.segments = 2
    return obj


def build_forest():
    core = material("Forest spore inner light", (0.55, 1.0, 0.48), (0.28, 1.0, 0.22), 3.2)
    shell = material("Forest spore membrane", (0.14, 0.37, 0.13), (0.08, 0.35, 0.035), 0.35, 0.08, 0.52)
    vein = material("Forest spore veins", (0.64, 0.78, 0.26), (0.22, 0.42, 0.04), 0.55, 0.18, 0.42)
    gold = material("Forest pollen motes", (0.84, 0.94, 0.44), (0.56, 0.9, 0.18), 1.0)
    sphere("Luminous pollen seed", (0, 0, 0.88), (0.22, 0.19, 0.38), core, 4)
    sphere("Veined outer membrane", (0, 0.015, 0.95), (0.32, 0.22, 0.44), shell, 4)
    for angle in (-0.75, -0.28, 0.28, 0.75):
        x = math.sin(angle) * 0.3
        curve("Raised membrane rib", [(x * 0.25, -0.15, 0.55), (x * 0.8, -0.18, 0.9), (x, -0.08, 1.26)], 0.009, vein)
    curve("Natural spore filament", [(0.01, 0, 1.34), (0.06, 0, 1.53), (-0.02, 0, 1.68)], 0.012, vein)
    for i in range(5):
        angle = math.tau * i / 5
        x, y = math.cos(angle), math.sin(angle)
        sphere("Loose pollen mote", (x * 0.48, y * 0.26, 0.82 + 0.14 * (i % 3)), (0.022, 0.022, 0.03), gold, 2)


def build_graveyard():
    veil = material("Graveyard spectral vapor", (0.12, 0.32, 0.56), (0.06, 0.28, 0.72), 0.7, 0.04, 0.62)
    inner = material("Graveyard cold haze", (0.42, 0.72, 0.92), (0.2, 0.62, 1.0), 1.8)
    violet = material("Graveyard dusk edge", (0.12, 0.1, 0.3), (0.1, 0.07, 0.35), 0.35)
    for name, loc, scale in [
        ("Low drifting vapor", (-0.02, 0.02, 0.56), (0.4, 0.2, 0.2)),
        ("Left vapor bank", (-0.31, 0.01, 0.63), (0.23, 0.15, 0.2)),
        ("Right vapor bank", (0.3, 0.015, 0.59), (0.25, 0.16, 0.18)),
        ("Thin rising vapor", (0.03, 0.01, 0.79), (0.16, 0.12, 0.28)),
    ]:
        sphere(name, loc, scale, veil, 4)
    sphere("Cold light inside the mist", (-0.02, -0.12, 0.66), (0.1, 0.045, 0.1), inner, 4)
    curve("Long spectral filament", [(0.31, 0.03, 0.67), (0.52, 0.03, 0.88), (0.28, 0.03, 1.04), (0.41, 0.03, 1.28)], 0.026, violet)
    curve("Fine spectral thread", [(-0.23, -0.16, 0.7), (-0.42, -0.14, 0.9), (-0.31, -0.1, 1.14)], 0.009, inner)
    for i in range(7):
        angle = math.tau * i / 7
        x, y = math.cos(angle), math.sin(angle)
        sphere("Distant cold mote", (x * 0.46, y * 0.12, 0.65 + 0.18 * (i % 3)), (0.018, 0.018, 0.024), inner, 2)


def build_cathedral():
    ruby = material("Sanguine ember enamel", (0.52, 0.012, 0.055), (1.0, 0.015, 0.07), 3.2, 0.3, 0.18)
    hot = material("Ember white heart", (1.0, 0.22, 0.12), (1.0, 0.1, 0.03), 7.0)
    gold = material("Ritual gold ash", (0.85, 0.27, 0.09), (0.8, 0.12, 0.025), 2.0, 0.55)
    sphere("Blood droplet", (0, 0.0, 0.75), (0.23, 0.19, 0.34), ruby, 3)
    rod("Droplet taper", (0, 0.0, 0.94), (0.04, 0.0, 1.43), 0.19, ruby, 0.006)
    sphere("Molten inner core", (-0.05, -0.17, 0.76), (0.09, 0.045, 0.15), hot, 3)
    curve("Blood ember wake", [(0.03, 0.04, 0.48), (-0.16, 0.05, 0.29), (-0.33, 0.05, 0.22)], 0.026, gold)
    for i in range(4):
        angle = math.tau * i / 4
        x, z = math.cos(angle), 0.78 + math.sin(angle) * 0.56
        sphere("Floating red ash", (x * 0.44, 0.02, z), (0.045, 0.04, 0.06), hot if i % 2 == 0 else gold, 2)


def build_crypt():
    shell = material("Cinder black crust", (0.035, 0.018, 0.016), (0.11, 0.018, 0.004), 0.65, 0.82, 0.34)
    orange = material("Cinder molten fracture", (0.95, 0.13, 0.01), (1.0, 0.14, 0.008), 5.5, 0.12, 0.2)
    yellow = material("Cinder hot center", (1.0, 0.58, 0.06), (1.0, 0.42, 0.025), 7.0)
    sphere("Cracked coal core", (0, 0.02, 0.72), (0.3, 0.22, 0.27), shell, 2)
    for i, points in enumerate([
        [(-0.2, -0.19, 0.76), (-0.1, -0.21, 0.86), (-0.02, -0.19, 1.02), (0.08, -0.18, 1.16)],
        [(0.05, -0.2, 0.58), (0.17, -0.21, 0.71), (0.14, -0.2, 0.85)],
        [(-0.24, -0.16, 0.65), (-0.34, -0.13, 0.56), (-0.42, -0.12, 0.46)],
    ]):
        curve("Molten coal fissure", points, 0.026 if i else 0.038, yellow if i == 0 else orange)
    rod("Ascending cinder shard", (-0.02, 0.01, 0.8), (0.2, 0.03, 1.42), 0.18, shell, 0.004)
    sphere("Cinder bright tip", (0.18, -0.02, 1.14), (0.06, 0.045, 0.13), orange, 2)
    for i in range(7):
        angle = math.tau * i / 7
        x, y = math.cos(angle), math.sin(angle)
        sphere("Flying ember fleck", (x * 0.47, y * 0.18, 0.73 + 0.15 * (i % 3)), (0.036, 0.032, 0.055), orange, 2)


def build_battlements():
    glass = material("Storm rain glass", (0.22, 0.48, 0.72), (0.19, 0.48, 0.84), 1.8, 0.35, 0.08)
    core = material("Lightning caught in raindrop", (0.72, 0.91, 1.0), (0.48, 0.74, 1.0), 4.2)
    curve("Wind-slanted rain filament", [(-0.42, 0.03, 1.55), (-0.25, 0.02, 0.96), (0.08, 0.01, 0.33), (0.24, 0.0, 0.02)], 0.026, glass)
    curve("Rain edge highlight", [(-0.34, -0.02, 1.41), (-0.16, -0.02, 0.9), (0.12, -0.02, 0.34)], 0.009, core)
    sphere("Backlit rain bead", (0.025, -0.035, 0.62), (0.046, 0.035, 0.11), core, 2)
    for i in range(4):
        x = -0.38 + i * 0.18
        z = 1.1 - i * 0.17
        curve("Fine parallel rain trace", [(x, 0.04, z + 0.4), (x + 0.11, 0.04, z), (x + 0.26, 0.04, z - 0.44)], 0.007, glass)


def setup():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.resolution_x = 128
    scene.render.resolution_y = 128
    scene.render.resolution_percentage = 100
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 64
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("Transparent particle studio")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.0
    scene.world = world

    camera_data = bpy.data.cameras.new("Particle orthographic camera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 2.45
    camera = bpy.data.objects.new("Particle orthographic camera", camera_data)
    scene.collection.objects.link(camera)
    camera.location = (0, -6.5, 1.2)
    camera.rotation_euler = (Vector((0, 0, 0.9)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera

    for name, location, color, energy, size in [
        ("Cool particle rim", (-3.4, -4.5, 4.8), (0.35, 0.65, 1.0), 550, 3.2),
        ("Warm particle key", (3.2, -3.2, 3.6), (1.0, 0.42, 0.18), 420, 2.8),
    ]:
        data = bpy.data.lights.new(name, "AREA")
        data.energy = energy
        data.color = color
        data.shape = "DISK"
        data.size = size
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.location = location
        obj.rotation_euler = (Vector((0, 0, 0.85)) - obj.location).to_track_quat("-Z", "Y").to_euler()


def render_variant(name, builder):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup()
    builder()
    path = os.path.join(OUT_DIR, f"vfx_biome_{name}.png")
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("BIOME_PARTICLE_RENDERED:", path)
    blend_path = os.path.join(BLEND_DIR, f"{name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("BIOME_PARTICLE_BLEND_SAVED:", blend_path)


def main():
    variants = [
        ("forest", build_forest),
        ("graveyard", build_graveyard),
        ("cathedral", build_cathedral),
        ("crypt", build_crypt),
        ("battlements", build_battlements),
    ]
    for name, builder in variants:
        render_variant(name, builder)


if __name__ == "__main__":
    main()
