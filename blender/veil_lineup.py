"""One studio render using the four finished .blend sources."""
import sys
from pathlib import Path
import bpy
sys.path.insert(0,str(Path(__file__).resolve().parent))
from veil_party import PARTY, SOURCES, SHOTS, studio

bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.fps=30
scene.frame_end=96
for i,hero in enumerate(PARTY):
    group=bpy.data.collections.new(hero)
    scene.collection.children.link(group)
    with bpy.data.libraries.load(str(SOURCES/(hero+'.blend'))) as (src,dst):
        dst.objects=[n for n in src.objects if n==hero or n[:2].isdigit() or n.startswith('Portrait_')]
    for ob in dst.objects:
        group.objects.link(ob)
        if ob.type=='ARMATURE':
            ob.location=((-1.69,-.426,.61,1.654)[i],(.2,0,.03,.24)[i],0)
            ob.rotation_euler.z=(.018,-.028,.012,-.079)[i]
scene.frame_set(9)
studio(scene,center=(-.035,0,.96),lens=78,dist=11.85,angle=0.)
scene.render.resolution_x=2280
scene.render.resolution_y=994
scene.render.filepath=str(SHOTS/'Bloodveil.png')
bpy.ops.render.render(write_still=True)
