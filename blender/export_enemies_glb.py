"""Export the arena enemies as single-surface glTF meshes for GPU instancing.

The enemies in bloodveil_characters_and_enemies.blend are hierarchies of parts on
empties (the source of the 2D sprite sheets). For the 3D arena each enemy becomes
ONE mesh with ONE surface, so a MultiMesh can draw every enemy of a type in one
call. Everything the shader needs is baked into the vertices:

  COLOR      rgb = base colour (linear), a = metallic
  UV  (u)    pivot A: limb pivot Z (Godot) for legs/arms, pivot X for wings
  UV  (v)    emission strength / 4
  UV2 (u)    swing group: 0 none, 1 swings +phase, 2 swings -phase, 3 left wing, 4 right wing
  UV2 (v)    pivot B: limb pivot height (Godot Y)

glTF flips V on export (v' = 1 - v); shaders/enemy_3d.gdshader flips it back.

Output: assets/models/enemies/<type>.glb
Run:    blender --background --factory-startup --python blender/export_enemies_glb.py
"""

import os

import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND = os.path.join(ROOT, "blender", "bloodveil_characters_and_enemies.blend")
OUT = os.path.join(ROOT, "assets", "models", "enemies")

COLLECTIONS = {
    "Enemy_Ghoul": "ghoul",
    "Enemy_Bat": "bat",
    "Enemy_Mage": "mage",
    "Enemy_Hellhound": "hellhound",
    "Enemy_Exploder": "exploder",
    "Enemy_Knight": "knight",
    "Enemy_Boss": "boss",
}
PLUS = ("LegL", "ArmR", "_FL", "_BR")      # swing with +phase
MINUS = ("LegR", "ArmL", "_FR", "_BL")     # swing with -phase


def swing_info(obj):
    """(group, pivot_a, pivot_b) from the nearest animated limb empty above obj."""
    node = obj.parent
    while node is not None:
        name = node.name
        if "WingL_Pivot" in name or "WingR_Pivot" in name:
            p = node.matrix_world.translation
            return (3 if "WingL" in name else 4, p.x, p.z)
        if name.endswith(PLUS) or name.endswith(MINUS):
            p = node.matrix_world.translation
            return (1 if name.endswith(PLUS) else 2, -p.y, p.z)
        node = node.parent
    return (0, 0.0, 0.0)


def material_values(mat):
    col, metal, emit = (0.6, 0.6, 0.6), 0.0, 0.0
    if mat and mat.use_nodes:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            c = bsdf.inputs["Base Color"].default_value
            col = (c[0], c[1], c[2])
            metal = bsdf.inputs["Metallic"].default_value
            if "Emission Strength" in bsdf.inputs:
                emit = bsdf.inputs["Emission Strength"].default_value
                ec = bsdf.inputs["Emission Color"].default_value
                if emit > 0.0 and max(ec[0], ec[1], ec[2]) < 0.01:
                    emit = 0.0
    return col, metal, emit


def bake(obj):
    """Write colour, material values and swing data into obj's own mesh."""
    group, pa, pb = swing_info(obj)
    me = obj.data
    if me.users > 1:
        obj.data = me = me.copy()
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    uv1 = me.uv_layers.new(name="UVPivot")
    uv2 = me.uv_layers.new(name="UVSwing")
    for poly in me.polygons:
        mat = obj.material_slots[poly.material_index].material if obj.material_slots else None
        col, metal, emit = material_values(mat)
        for li in poly.loop_indices:
            attr.data[li].color = (col[0], col[1], col[2], metal)
            uv1.data[li].uv = (pa, min(emit / 4.0, 1.0))
            uv2.data[li].uv = (float(group), pb)
    # only the baked layers survive the join
    for layer in list(me.uv_layers):
        if layer.name not in ("UVPivot", "UVSwing"):
            me.uv_layers.remove(layer)
    me.uv_layers.active = me.uv_layers["UVPivot"]
    me.color_attributes.active_color = attr


def export_enemy(col_name, out_name):
    col = bpy.data.collections.get(col_name)
    if col is None:
        print(f"ENEMY_GLB: {col_name} missing")
        return
    root = next((o for o in col.all_objects if o.name.endswith("_Root")), None)
    for obj in col.all_objects:
        obj.animation_data_clear()
        if obj.type == "EMPTY" and obj is not root:
            obj.rotation_euler = (0.0, 0.0, 0.0)   # rest pose: limbs straight
            obj.scale = (1.0, 1.0, 1.0)
    if root:
        root.rotation_euler = (0.0, 0.0, 0.0)      # facing comes from Godot
        root.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()
    meshes = [o for o in col.all_objects if o.type == "MESH"]
    for obj in meshes:
        bake(obj)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        obj.hide_set(False)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    joined.data.materials.clear()
    joined.name = out_name
    bpy.ops.object.select_all(action="DESELECT")
    joined.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, out_name + ".glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_animations=False,
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_materials="NONE",
        export_lights=False,
        export_cameras=False,
    )
    tris = sum(len(p.vertices) - 2 for p in joined.data.polygons)
    dims = joined.dimensions
    print(f"ENEMY_GLB: {out_name} tris={tris} size=({dims.x:.2f}, {dims.y:.2f}, {dims.z:.2f})")
    joined.hide_set(True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    bpy.context.scene.frame_set(1)
    for col_name, out_name in COLLECTIONS.items():
        export_enemy(col_name, out_name)
