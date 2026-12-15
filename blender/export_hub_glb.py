"""Export the fortress-village assets and the hero as glTF models for the 3D hub.

Reuses the builders from generate_hub_village.py, so the 2D renders and the 3D
models always come from the same geometry. glTF cannot carry procedural Cycles
nodes, so noise/brick textures are flattened to their base colour here; Godot
adds the surface detail back with a shared triplanar noise.

Each asset becomes one joined mesh (material slots become surfaces) with its
ground origin at (0, 0, 0), which keeps draw calls low.

Output: assets/models/hub/<name>.glb and assets/models/heroes/hero.glb

Run:
  blender --background --factory-startup --python blender/export_hub_glb.py
  blender --background --factory-startup --python blender/export_hub_glb.py -- --only=smithy,prop_lamppost,hero
"""

import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_hub_village as gv  # noqa: E402  (module only defines builders)

ROOT = gv.ROOT
HUB_OUT = os.path.join(ROOT, "assets", "models", "hub")
HERO_OUT = os.path.join(ROOT, "assets", "models", "heroes")
CHAR_BLEND = os.path.join(ROOT, "blender", "bloodveil_characters_and_enemies.blend")
ONLY = gv.ONLY


def flatten_materials():
    """Drop procedural links into Base Color and Normal; keep the plain values."""
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf is None:
            continue
        for socket_name in ("Base Color", "Normal"):
            for link in list(bsdf.inputs[socket_name].links):
                mat.node_tree.links.remove(link)


def select_only(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]


def join_collection(col):
    objects = [o for o in col.all_objects if o.type in {"MESH", "CURVE"}]
    if not objects:
        return None
    select_only(objects)
    bpy.ops.object.convert(target="MESH")  # applies modifiers (bevel, solidify)
    objects = [o for o in col.all_objects if o.type == "MESH"]
    select_only(objects)
    if len(objects) > 1:
        bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    joined.name = col.name
    return joined


def export_selected(path):
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_animations=False,
        export_lights=False,
        export_cameras=False,
    )


def export_hub():
    os.makedirs(HUB_OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    mats = gv.build_materials()
    flatten_materials()
    for name, builder in gv.ASSETS:
        if ONLY and name not in ONLY:
            continue
        col = bpy.data.collections.new(name)
        scene.collection.children.link(col)
        builder(col, mats)
        joined = join_collection(col)
        if joined is None:
            continue
        select_only([joined])
        export_selected(os.path.join(HUB_OUT, name + ".glb"))
        tris = sum(len(p.vertices) - 2 for p in joined.data.polygons)
        print(f"HUB_GLB: {name} tris={tris} mats={len(joined.data.materials)}")
        joined.hide_set(True)


def export_hero():
    """The hero is a hierarchy of parts on empties; Godot animates the empties."""
    os.makedirs(HERO_OUT, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=CHAR_BLEND)
    scene = bpy.context.scene
    col = bpy.data.collections.get("Char_Hero")
    if col is None:
        print("HUB_GLB: Char_Hero collection missing")
        return
    scene.frame_set(1)  # neutral pose: walk phase 0
    for obj in col.all_objects:
        obj.animation_data_clear()
    root = bpy.data.objects.get("Hero_Root")
    root.rotation_euler = (0.0, 0.0, 0.0)  # facing comes from movement in Godot
    root.location = (0.0, 0.0, 0.0)
    flatten_materials()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in col.all_objects:
        obj.hide_set(False)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = root
    export_selected(os.path.join(HERO_OUT, "hero.glb"))
    print(f"HUB_GLB: hero parts={len(col.all_objects)}")


if __name__ == "__main__":
    want_hero = not ONLY or "hero" in ONLY
    if not ONLY or any(n != "hero" for n in ONLY):
        export_hub()
    if want_hero:
        export_hero()
