"""Render a studio preview from the editable Blood Knight Blender source."""

import os

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "blender", "characters", "blood_knight.blend")
OUTPUT = os.path.join(ROOT, "assets", "art", "characters", "blood_knight_blender_preview.png")


def aim(obj, point):
    obj.rotation_euler = (Vector(point) - obj.location).to_track_quat("-Z", "Y").to_euler()


bpy.ops.wm.open_mainfile(filepath=SOURCE)
scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1024
scene.render.resolution_y = 1536
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.film_transparent = False
scene.render.image_settings.color_mode = "RGBA"
scene.render.filepath = OUTPUT
world = bpy.data.worlds.new("Blood Knight preview world")
scene.world = world
world.color = (0.012, 0.01, 0.018)
scene.view_settings.view_transform = "AgX"
scene.render.engine = "BLENDER_EEVEE"
scene.render.image_settings.color_mode = "RGBA"

cam_data = bpy.data.cameras.new("Blood Knight preview camera")
cam = bpy.data.objects.new("Blood Knight preview camera", cam_data)
scene.collection.objects.link(cam)
cam.location = (2.0, -4.6, 2.2)
cam.data.lens = 58
aim(cam, (0.0, 0.0, 1.0))
scene.camera = cam


def area_light(name, location, energy, color, size):
    data = bpy.data.lights.new(name, "AREA")
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = location
    data.energy = energy
    data.color = color
    data.shape = "DISK"
    data.size = size
    aim(obj, (0.0, 0.0, 1.0))


area_light("Soft key", (3.2, -4.5, 5.2), 650, (1.0, 0.78, 0.68), 4.0)
area_light("Cool fill", (-3.5, -2.0, 2.8), 320, (0.53, 0.65, 1.0), 3.0)
area_light("Crimson rim", (0.0, 3.0, 3.5), 950, (0.7, 0.08, 0.13), 2.5)

# A matte floor gives the boots contact and anchors the character in the frame.
bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.02))
floor = bpy.context.object
floor.name = "Preview floor"
floor_mat = bpy.data.materials.new("Preview charcoal floor")
floor_mat.diffuse_color = (0.018, 0.015, 0.022, 1)
floor_mat.use_nodes = True
floor_mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.018, 0.015, 0.022, 1)
floor_mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.84
floor.data.materials.append(floor_mat)

scene.render.filepath = OUTPUT
scene.frame_set(1)
bpy.ops.render.render(write_still=True)
print("PREVIEW:", OUTPUT)
