"""Blender 5.2 • Grauwacht, court of the evening star. Coordinates in game metres."""
import bpy, math, random
from math import sin, cos, tau
from pathlib import Path
from mathutils import Vector
root = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(183)
mats = []
for name, hexcol in zip("basalt slate ash brass gilt ember velvet roof window oak wine fire amber".split(),
                        "252636 484658 736872 b77c39 fcd785 ff9232 990d27 222138 ffb953 402129 862231 d34c20 ff9224".split()):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    c = [pow(v / 255, 2.2) for v in bytes.fromhex(hexcol)] + [1]
    bs = mat.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = c
    if name in ("gilt","window","ember"):
        bs.inputs["Emission Color"].default_value = c
        bs.inputs["Emission Strength"].default_value = dict(gilt=.6,window=3,ember=9)[name]
    if name == "brass":
        bs.inputs["Metallic"].default_value = .68
    mats.append(mat)

verts, faces, slots = [], [], []
def face(m,*vs):
    i = len(verts)
    verts.extend((x,-z,y) for x,y,z in vs)
    faces.append(tuple(range(i,len(verts))))
    slots.append(m)
def finish(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    for m in mats: mesh.materials.append(m)
    mesh.polygons.foreach_set('material_index',slots)
    bpy.context.collection.objects.link(bpy.data.objects.new(name,mesh))
    verts.clear()
    faces.clear()
    slots.clear()
def polar(x,y,z,r,a):
    return x+r*cos(a),y,z+r*sin(a)
def drum(x,z,y,h,r,s,m,n=12):
    for i in range(n):
        a,b=i*tau/n,(i+1)*tau/n
        u,v=polar(x,y+h,z,s,a),polar(x,y+h,z,s,b)
        face(m,polar(x,y,z,r,a),u,v,polar(x,y,z,r,b))
        face(m,(x,y+h,z),v,u)
def band(r,s,y,m,n=96):
    for i in range(n):
        pts=[polar(0,y,10.4,d,t*tau/n) for d,t in [(r,i),(r,i+1),(s,i+1),(s,i)]]
        face(m,*pts)
drum(0,10.4,0,.045,2.78,2.75,0,96)
for r,s,m in [(.05,1.98,1),(2,2.04,4),(2.08,2.12,3),(2.46,2.5,4),(2.55,2.7,2)]:
    band(r,s,.048,m)
for i in range(96):
    a=tau*i/96
    def p(r,b=0): return polar(0,.053,10.4,r,a+b)
    face(4 if i%4==0 else 3,p(2.15),p(2.3,.018),p(2.43),p(2.3,-.018))
    if i%6==0:
        tip=p(1.94 if i%12==0 else 1.48)
        face(4,p(.48),p(.85,.19),tip)
        face(3,p(.48),tip,p(.85,-.19))
finish("Compass court")
for side in [-1,1]:
    x=side*3.48
    for z in [6.4,-9.6]:
        for y,h,r,s,m in [(0,.25,.58,.47,1),(.25,.12,.48,.48,3),(.37,.55,.34,.24,0),(.92,.08,.28,.29,4),(1,.32,.28,.56,3),(1.32,.08,.58,.58,0),(1.4,.04,.5,.38,5)]:
            drum(x,z,y,h,r,s,m)
    for z in [4.8,-11.8,-25.5]:
        bx=side*4.45
        drum(bx,z,0,6,.085,.06,3)
        drum(bx,z,6,.45,.16,.005,4,6)
        for y in [.12,.4,5.75]:
            drum(bx,z,y,.14,.19,.19,3)
        def cloth(u,v,d=0):
            return bx+u*.88,5.78-3.1*v-.78*v*abs(u),z+.045*sin(6*u+2*v)+.19*v*v+d
        for i in range(32):
            a,b=i/16-1,(i+1)/16-1
            for u,v,m in [(0,.04,3),(.04,.94,6),(.94,.97,4),(.97,1,6)]:
                face(3 if i in (0,31) else m,cloth(a,v),cloth(b,v),cloth(b,u),cloth(a,u))
            if abs(a)<.46 and abs(b)<.46:
                for sign in [-1,1]:
                    face(4,*[cloth(t,.44+sign*(.44-abs(t))*.55+e,.095) for t,e in [(a,.021),(b,.021),(b,0),(a,0)]])
        face(4,cloth(0,.26,.12),cloth(-.14,.44,.12),cloth(0,.62,.12),cloth(.14,.44,.12))
finish("Sun standards and censers")
for y,h,r,s,m in [(0,.18,1.58,1.58,1),(.18,.18,1.36,1.36,2),(.36,.09,1.21,1.15,3),(.45,.75,1.02,.92,0),(1.2,.06,1.03,1.03,4),(1.26,.14,1.16,1.16,1)]:
    drum(430/64,360/41.14,y,h,r,s,m,8)
finish("Memorial")
def spire(x,z,r,h):
    drum(x,z,0,h,r,r*.86,1,10)
    for q in [.54,.78,.95,1]:
        drum(x,z,h*q,.35,r*.98,r,2,10)
    drum(x,z,h,2.8*r,1.23*r,.01,7,10)
    drum(x,z,h+2.8*r,1.8,.14,.01,4,6)
    for j in range(10):
        a=tau*(j+.5)/10
        for y in [.61,.82]:
            def win(k,t): return polar(x,h*y+t,z,r*.945,a+k)
            face(8,win(-.065,0),win(.065,0),win(.065,1.1),win(0,1.45),win(-.065,1.1))
for i in range(46):
    a=tau*i/46
    spire(cos(a)*rng.uniform(43,58),sin(a)*rng.uniform(48,66),rng.uniform(1.6,4),rng.uniform(7,22))
for x,h,r in [(0,24,4.7),(-6,18,2.2),(6,18,2.2),(-10,14,1.4),(10,14,1.4)]:
    spire(x,-42+abs(x)*.68,r,h)
finish("The distant citadel")
# layered foliage
import bmesh
bm=bmesh.new()
bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1)
for side in [-1,1]:
    for x,z in [(8.6,4),(10,-12),(13,15),(16,-3),(22,-18)]:
        x*=side
        drum(x,z,0,5,.44,.15,9)
        for i in range(36):
            a=rng.random()*tau
            d=rng.random()*3.05
            cx,cy,cz=x+d*cos(a),6-d*.5+rng.uniform(-.6,.9),z+d*sin(a)
            m=rng.choice([10,11,11,12]) if cy>5 else rng.choice([10,10,11])
            r=rng.uniform(.65,1.58)
            for f in bm.faces:
                face(m,*[(cx+v.co.x*r,cy+v.co.y*r*.68,cz+v.co.z*r) for v in f.verts])
bm.free()
finish("Copper beeches")
bpy.ops.wm.save_as_mainfile(filepath=str(root/"blender/Grauwacht.blend"))
bpy.ops.export_scene.gltf(filepath=str(root/"assets/models/Grauwacht.glb"),export_format='GLB')
