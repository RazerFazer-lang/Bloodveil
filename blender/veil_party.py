"""Build the Bloodveil party from scratch. Run with Blender 5.2 in background.
blender -b --factory-startup --python-exit-code 1 -P blender/veil_party.py
Options after --: --only=blood_knight,crimson_cleric  --draft  --portraits
"""
import sys
from pathlib import Path
import math
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from veil_workshop import Workshop, SIDES
from veil_tailoring import tunic, leggings, arms, pauldrons, mantle, trains
from veil_loadout import wardrobe
from veil_heads import build_head
from veil_motion import animate

ROOT=HERE.parent
PARTY=('blood_knight','crimson_cleric','woodland_archer','shadow_assassin')
DRAFT='--draft' in sys.argv
STAGE=ROOT/'build'/'atelier'
STAGE.mkdir(exist_ok=True,parents=True)
SOURCES=STAGE if DRAFT else HERE/'characters'
ASSETS=STAGE if DRAFT else ROOT/'assets'/'models'/'heroes'
SHOTS=STAGE if DRAFT else ROOT/'docs'/'party'


def skeleton(hero,k):
    bones={
        'root':((0,0,0),(0,.25,0),None),
        'relic':((.485,0,1.58),(.485,0,1.71),'root'),
        'hips':((0,0,.98),(0,0,1.1),'root'),
        'spine':((0,0,1.1),(0,0,1.27),'hips'),
        'chest':((0,0,1.27),(0,0,1.5),'spine'),
        'neck':((0,0,1.5),(0,0,1.6),'chest'),
        'head':((0,0,1.6),(0,0,1.86),'neck'),
        'drape.01':((0,.12,1.48),(0,.22,1.03),'chest'),
        'drape.02':((0,.22,1.03),(0,.33,.62),'drape.01'),
        'drape.03':((0,.33,.62),(0,.43,.20),'drape.02'),
    }
    for side,s in SIDES:
        bones.update({
            'shoulder.'+side:((.06*s,0,1.45),(.218*s,0,1.455),'chest'),
            'upper_arm.'+side:((.218*s,0,1.455),(.278*s,.008,1.155),'shoulder.'+side),
            'forearm.'+side:((.278*s,.008,1.155),(.317*s,-.037,.899),'upper_arm.'+side),
            'hand.'+side:((.317*s,-.037,.899),(.322*s,-.059,.764),'forearm.'+side),
            'thigh.'+side:((.1*s,0,.98),(.11*s,-.01,.53),'hips'),
            'shin.'+side:((.11*s,-.01,.53),(.11*s,.02,.1),'thigh.'+side),
            'foot.'+side:((.11*s,.02,.1),(.11*s,-.13,.03),'shin.'+side)})
    for name,parent,p in [('head','head',(0,-[.097,.108,.11,.102][k],1.774)),
                          ('chest','chest',(0,-.193,1.366)),
                          ('boots','shin.L',(.11,-.105,.409)),
                          ('charm','hips',(.179,-.113,.932)),
                          ('ring','hand.R',(-.357,-.09,.836))]:
        bones['socket_'+name]=(p,(p[0],p[1],p[2]+.024),parent)
    bones['draw']=((.32,.137,.828),(.32,.137,.9),'hand.L')
    data=bpy.data.armatures.new(hero+'_rig')
    arm=bpy.data.objects.new(hero,data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active=arm
    bpy.ops.object.mode_set(mode='EDIT')
    for name,(a,b,parent) in bones.items():
        eb=data.edit_bones.new(name)
        eb.head,eb.tail=a,b
        if parent:
            eb.parent=data.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    arm.data.display_type='STICK'
    return arm


def make(hero):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.render.fps=30
    scene.frame_end=96
    scene.unit_settings.system='METRIC'
    k=PARTY.index(hero)
    arm=skeleton(hero,k)
    w=Workshop(k)
    tunic(w)
    for side,s in SIDES:
        leggings(w,side,s)
        arms(w,side,s)
        pauldrons(w,side,s)
    mantle(w)
    trains(w)
    wardrobe(w)
    parts=w.assemble(arm)
    build_head(hero)
    head=bpy.data.objects['Portrait_'+hero]
    head.vertex_groups.new(name='head').add(list(range(len(head.data.vertices))),1.,'REPLACE')
    head.parent=arm
    head.modifiers.new('Bind','ARMATURE').object=arm
    parts.append(head)
    animate(arm,hero)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=arm
    for ob in [arm,*parts]:
        ob.select_set(True)
    if not DRAFT:
        ASSETS.mkdir(exist_ok=True,parents=True)
        bpy.ops.export_scene.gltf(filepath=str(ASSETS/(hero+'.glb')),export_format='GLB',use_selection=True,
            export_yup=True,export_skins=True,export_animations=True,export_animation_mode='NLA_TRACKS',
            export_force_sampling=True,export_frame_step=1,export_lights=False,export_cameras=False)
    print(hero,len(arm.data.bones),'bones',sum(sum(len(f.vertices)-2 for f in p.data.polygons) for p in parts),'triangles')
    bpy.ops.object.select_all(action='DESELECT')
    for ob in parts:
        if ob.name.startswith(('kit_', 'gear_')):
            ob.hide_render=True
            ob.hide_set(True)
    scene.frame_set(1)
    return arm


def studio(scene, center=(0,0,1), lens=65, dist=4.05, angle=.13):
    def aim(ob,pt):
        ob.rotation_euler=(Vector(pt)-ob.location).to_track_quat('-Z','Y').to_euler()
    world=bpy.data.worlds.new('Sanctum')
    scene.world=world
    world.use_nodes=True
    bg=world.node_tree.nodes.get('Background')
    bg.inputs[0].default_value=(.23,.264,.344,1)
    bg.inputs[1].default_value=.56
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    scene.render.engine='BLENDER_EEVEE'
    scene.render.resolution_x=850
    scene.render.resolution_y=1180
    scene.render.resolution_percentage=64 if DRAFT else 100
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGB'
    cam=bpy.data.objects.new('Portrait',bpy.data.cameras.new('Portrait'))
    scene.collection.objects.link(cam)
    cam.location=(math.sin(angle)*dist,-math.cos(angle)*dist,1.395)
    cam.data.lens=lens
    aim(cam,center)
    scene.camera=cam
    for name,position,power,color,size in [
        ('Window',(-2.2,-3.15,3.8),277,(1,.852,.73),2.6),
        ('Silver',(2.2,-2.1,2.38),103,(.64,.77,1),2.3),
        ('Skylight',(1.26,1.3,3.4),384,(.65,.78,1),1.94),
        ('Candle',(-1.53,.81,1.11),101,(1,.392,.216),1.53)]:
        data=bpy.data.lights.new(name,'AREA')
        data.energy,data.color,data.size=power,color,size
        ob=bpy.data.objects.new(name,data)
        scene.collection.objects.link(ob)
        ob.location=position
        aim(ob,(0,0,1.12))
    backdrop=bpy.data.meshes.new('Cyclorama')
    ys=[(-6,-.005),(.9,-.005)]+[(.9+1.4*math.sin(i*math.pi/24),1.395-1.4*math.cos(i*math.pi/24)) for i in range(1,13)]+[(2.3,8)]
    backdrop.from_pydata([(x,y,z) for y,z in ys for x in (-20,20)],[],[(i,i+1,i+3,i+2) for i in range(0,len(ys)*2-2,2)])
    for f in backdrop.polygons: f.use_smooth=True
    ob=bpy.data.objects.new('Studio • backdrop',backdrop)
    scene.collection.objects.link(ob)
    mat=bpy.data.materials.new('Basalt')
    mat.use_nodes=True
    bs=mat.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(.036,.039,.056,1)
    bs.inputs['Roughness'].default_value=.86
    backdrop.materials.append(mat)
    return cam


def portrait(hero):
    arm=make(hero)
    scene=bpy.context.scene
    angle=[.44,.19,.41,-.27][PARTY.index(hero)]
    if '--back' in sys.argv:
        arm.rotation_euler.z=2.78
        angle=0.0
    if '--side' in sys.argv:
        arm.rotation_euler.z=-1.38
        angle=0.0
    studio(scene,center=(0,0,.97),angle=angle)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.region_3d.view_perspective='CAMERA'
            space.overlay.show_overlays=False
            space.shading.type='MATERIAL'
    SHOTS.mkdir(exist_ok=True,parents=True)
    SOURCES.mkdir(exist_ok=True,parents=True)
    scene.render.filepath=str(SHOTS/(hero+'.png'))
    if not DRAFT:
        bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES/(hero+'.blend')),compress=True)
    if DRAFT or '--portraits' in sys.argv:
        bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    only=next((x.split('=',1)[1].split(',') for x in sys.argv if x.startswith('--only=')),PARTY)
    for hero in only:
        portrait(hero)
