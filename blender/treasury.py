"""Blender 5.2 • hinged treasure coffers, game Y up and +Z towards viewer."""
import bpy, bmesh
from math import sin,cos,pi,tau
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
mats=[]
def mat(name,color,metal=0,light=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    c=[(v/255)**2.2 for v in bytes.fromhex(color)]+[1]
    m.diffuse_color=c
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=c
    bs.inputs['Metallic'].default_value=metal
    bs.inputs['Roughness'].default_value=.31 if metal else .6
    bs.inputs['Emission Color'].default_value=c
    bs.inputs['Emission Strength'].default_value=light
    mats.append(m)
    return len(mats)-1
dark=mat('Blackened steel','191523',.54)
velvet=mat('Velvet','440b23')
gold=mat('Worn brass','ce893c',.68)
edge=mat('Polished edge','ffd881',.48)
coin=mat('Ducat','ffc038',.53,.28)
def finish(name,offset=(0,0,0)):
    global bm
    mesh=bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    bm=bmesh.new()
    for m in mats: mesh.materials.append(m)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.location=(offset[0]+(rank-3)*2.65,-offset[2],offset[1])
    return obj
def vertex(p):
    x,y,z=p
    return bm.verts.new((x,-z,y))
def face(m,vs):
    bm.faces.new(vs).material_index=m
def extrude(m,coords,delta,bevel=0):
    a=[vertex(p) for p in coords]
    b=[vertex(Vector(p)+Vector(delta)) for p in coords]
    face(m,a)
    face(m,b[::-1])
    for i in range(len(a)):
        face(m,[a[i-1],b[i-1],b[i],a[i]])
    if bevel:
        edges=list({e for v in a+b for e in v.link_edges})
        bmesh.ops.bevel(bm,geom=edges,offset=bevel,segments=2,affect='EDGES')
def box(m,x,y,z,w,h,d,b=.012):
    extrude(m,[(x+u*w*.5,y+v*h*.5,z-d*.5) for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]],(0,0,d),b)
def jewel(m,x,y,z,w,h,d,n=4):
    a,b=vertex((x,y+h,z)),vertex((x,y-h,z))
    ring=[vertex((x+w*cos(i*tau/n),y,z+d*sin(i*tau/n))) for i in range(n)]
    for i in range(n):
        face(m,[a,ring[i-1],ring[i]])
        face(m,[b,ring[i],ring[i-1]])
def arch(m,x,w,r):
    extrude(m,[(x-w*.5,.71+r*.86*sin(i*pi/16),r*cos(i*pi/16)) for i in range(17)],(w,0,0),.006)
bm=bmesh.new()
for rank,(body,trim,fire) in enumerate([('553826','85918f','55ff94'),('15355a','acc5de','30baff'),('411c5d','d6a057','ce59ff'),('932b1d','ffc04a','ffb314'),('261131','d68b49','ff1839')],1):
    oak=mat('Inlay'+str(rank),body)
    metal=mat('Ornament'+str(rank),trim,.62)
    gem=mat('Heart'+str(rank),fire,.09,3.8)
    box(dark,0,.125,0,1.74,.19,1.04,.037)
    for s in [-1,1]:
        box(oak,s*.796,.43,0,.121,.54,.99)
        for i in range(3):
            box(oak,0,.265+i*.169,s*.457,1.57,.156,.095)
        for y in [.18,.656]:
            box(metal,0,y,s*.495,1.78,.09,.069)
            box(metal,s*.85,y,0,.08,.09,1.07)
        for x in [.514,.804]:
            box(metal,s*x,.425,.508,.106,.56,.082)
            for y in [.257,.574]:
                jewel(edge,s*x,y,.556,.036,.036,.023,6)
        for z in [-.405,.405]:
            box(metal,s*.748,.087,z,.238,.174,.262,.028)
        if rank>=2:
            extrude(metal,[(s*x,y,.51) for x,y in [(.147,.52),(.457,.307),(.442,.426),(.288,.514),(.48,.608),(.41,.621)]],(0,0,.03))
            jewel(gem,s*.328,.516,.545,.055,.064,.021)
        if rank>=3:
            for j in range(3):
                x=.77+j*.053
                extrude(metal,[(s*x,.175,.44-j*.16),(s*(x+.1),.266,.44-j*.16),(s*(x+.218),.71-j*.077,.44-j*.16),(s*x,.465,.44-j*.16)],(0,0,.064),.009)
    box(velvet,0,.442,0,1.49,.082,.85)
    for j in range(7):
        for i in range(12):
            x,z=(i-5.5)*.117,(j-3)*.116
            y=.512+.109*cos(x*2.7)+.033*sin(i*8+j)
            extrude(coin if (j+i)%3 else gold,[(x+.083*cos(a*tau/10),y,z+.083*sin(a*tau/10)) for a in range(10)],(0,.026,0))
            if (i+j*3)%11==1:
                jewel(gem,x,y+.055,z,.055,.082,.05,6)
    finish('Coffer'+str(rank))
    arch(oak,0,1.69,.485)
    for s in [-1,1]:
        arch(metal,s*.813,.123,.526)
        arch(metal,s*.515,.09,.514)
        if rank>=2:
            arch(edge,s*.421,.023,.51)
        if rank>=3:
            for j in range(4):
                t=.28+j*.69
                jewel(gem,s*.514,.718+.46*sin(t),.518*cos(t),.032,.04,.031,6)
        if rank>=4:
            for j in range(3):
                x=.49+j*.118
                extrude(metal,[(s*x,1,.04),(s*(x+.139),1,.04),(s*(x+.24),1.31+j*.078,.04),(s*(x+.064),1.19,.04)],(0,0,.077),.009)
                jewel(gem,s*(x+.114),1.163,.126,.026,.067,.028)
        if rank==5:
            extrude(metal,[(s*x,y,.336) for x,y in [(.128,.835),(.345,.853),(.564,1.181),(.36,1.103),(.216,1.034),(.064,1.11)]],(0,0,.05),.008)
            jewel(gem,s*.23,1.213,.257,.064,.228,.069)
    box(metal,0,.742,0,1.772,.072,1.062)
    arch(metal,0,.182,.523)
    if rank>=4:
        jewel(metal,0,1.142,0,.25,.29,.19)
        jewel(gem,0,1.24,.103,.119,.162,.116,6)
    box(velvet,0,.699,0,1.465,.032,.822)
    finish('Cover'+str(rank))
    jewel(dark,0,.623,.555,.24,.29,.088)
    jewel(metal,0,.623,.597,.205,.251,.069)
    jewel(gem,0,.633,.647,.113,.163,.076,6)
    jewel(edge,0,.666,.713,.029,.065,.016)
    finish('Lock'+str(rank))
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender/Treasury.blend'))
for obj in bpy.context.scene.objects: obj.location=(0,0,0)
bpy.ops.export_scene.gltf(filepath=str(root/'assets/models/vfx/treasury.glb'),export_format='GLB')
