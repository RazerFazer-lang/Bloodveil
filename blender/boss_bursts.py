"""Blender 5.2: unit-radius impact meshes. UV channels hold heat and opacity."""
import bpy
from math import tau, cos, sin
from pathlib import Path
root=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
for idx,name in enumerate(['commander','eikthyrn','ayame','aurel','morvath','sanguis','ignis','draculis']):
    verts,faces,uv=[],[],[]
    def face(*points):
        n=len(verts)
        for radius,angle,h,heat,alpha in points:
            verts.append((radius*cos(angle),radius*sin(angle),h))
            uv.append((heat,1-alpha))
        faces.append(tuple(range(n,len(verts))))
    for i in range(72):
        a,b=i*tau/72,(i+1)*tau/72
        for r,w in [(.94,.014),(.82,.006),(.4,.011)]:
            if r==.82 and i%6==0:
                continue
            face((r,a,.028,.28,.8),(r,b,.028,.28,.8),(r+w,b,.028,.9,.72),(r+w,a,.028,.9,.72))
        face((.08,a,.01,.88,.17),(.08,b,.01,.88,.17),(.94,b,.01,.1,.036),(.94,a,.01,.1,.036))
    count=[8,13,28,24,12,10,17,12][idx]
    for i in range(count):
        a=tau*i/count
        h=.42+.29*(i%3)
        def p(r,v,z,t=.42,alpha=.6):
            return r,a+v,z,t,alpha
        if name=='eikthyrn':
            for j in range(7):
                def briar(k,w):
                    u=k/7
                    return p(.46+.39*u,.22*sin(u*4)+w*(1-u),h*u,.84-u*.7,.78)
                face(briar(j,-.1),briar(j,.1),briar(j+1,.1),briar(j+1,-.1))
                if j in (2,4):
                    face(briar(j,0),briar(j+1,0),briar(j+2,.51))
        elif name=='ayame':
            r=.34+.18*(i%4)
            y=h*.53
            for s in [-1,1]:
                face(p(r-.12,0,y-.15,.89),p(r,.17*s,y),p(r+.1,.07*s,y+.04),p(r+.04,0,y+.04,.75))
        elif name=='aurel':
            for s in [-1,1]:
                face(p(.15,0,.032,.88),p(.55,.076*s,.17),p(.98,0,.06,.12),p(.5,0,.24,.82))
        elif name=='morvath':
            for j in range(10):
                def spirit(k,w):
                    u=k/10
                    return p(.73+.14*sin(6*u),u*.71+w*(1-u),u*h,.92-u*.84,.84-u*.76)
                face(spirit(j,-.094),spirit(j,.094),spirit(j+1,.094),spirit(j+1,-.094))
        elif name=='draculis':
            for s in [-1,1]:
                face(p(.58,0,h*.32),p(.71,.136*s,h*.58,.79),p(.79,.276*s,h*.32),p(.74,.12*s,h*.39,.13),p(.65,0,h*.28))
        else:
            for s in [-1,1]:
                if name=='commander':
                    face(p(.42,0,.04,.86),p(.73,s*.19,.22),p(.94,s*.19,.54),p(.71,0,.27,.11))
                elif name=='sanguis':
                    face(p(.69,0,.025,.75),p(.69,.083*s,.49),p(.69,0,.85,.82))
                    face(p(.69,0,.38),p(.69,.176*s,.46,.88),p(.69,0,.51))
                else:
                    face(p(.37,0,.01,.89),p(.61,.12*s,.13),p(.88,.16*s,h,.05,.16),p(.62,0,.38,.55))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    layer=mesh.uv_layers.new(name='Firelight')
    for loop in mesh.loops:
        layer.data[loop.index].uv=uv[loop.vertex_index]
    obj=bpy.data.objects.new('Burst_'+name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.location=(idx%4*2.7,idx//4*2.7,0)
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender/BossBursts.blend'))
for obj in bpy.context.scene.objects:
    obj.location=(0,0,0)
bpy.ops.export_scene.gltf(filepath=str(root/'assets/models/vfx/boss_bursts.glb'),export_format='GLB')
