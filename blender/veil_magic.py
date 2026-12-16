"""Blender 5.2. One origin per effect, one draw surface per burst.
UV.x encodes the hot core, UV.y the luminous coverage (glTF flips V).
"""
import bpy
from math import sin, cos, pi, tau
from mathutils import Vector
from pathlib import Path
from random import Random

root = Path(__file__).resolve().parents[1]
output = root / 'assets/models/vfx'
output.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(3894)
rand = rng.uniform
Z = Vector((0,0,1))
def ray(a):
    return Vector((cos(a),sin(a),0))

verts,faces,uvs,objects = [],[],[],[]
def vertex(p,hot,alpha):
    verts.append(p)
    uvs.append((hot,1-alpha))
    return len(verts)-1

def ribbon(path,side,width,hot=.75,strength=1,n=36):
    prev=None
    for j in range(n+1):
        t=j/n
        c=path(t)
        wing=side(t)*max(.00008,width(t) if callable(width) else width)
        row=[vertex(c+wing*s,hot if not s else .03,strength if not s else .025) for s in (-1,0,1)]
        if prev:
            for k in range(2):
                faces.append((prev[k],prev[k+1],row[k+1],row[k]))
        prev=row

def spike(p,q,w,hot=.93):
    axis=(q-p).normalized()
    x=axis.orthogonal().normalized()
    y=axis.cross(x)
    c=p.lerp(q,.23)
    base=vertex(p,.05,.22)
    tip=vertex(q,hot,.86)
    a=[vertex(c+w*(x*cos(i*pi*.5)+y*sin(i*pi*.5)),.1+.65*(i%2),.82) for i in range(4)]
    for j in range(4):
        faces.extend([(base,a[j-1],a[j]),(tip,a[j],a[j-1])])

def circle(r,w,z=.01,count=1,sweep=1,hot=.7):
    for i in range(count):
        def a(t): return (i+t*sweep)*tau/count
        ribbon(lambda t:ray(a(t))*r+Z*z,lambda t:ray(a(t)),w,hot,n=max(8,108//count))

def finish(name,hexcode):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    layer=mesh.uv_layers.new(name='Radiance')
    for loop in mesh.loops:
        layer.data[loop.index].uv=uvs[loop.vertex_index]
    mat=bpy.data.materials.new(name)
    mat.diffuse_color=tuple((v/255)**2.2 for v in bytes.fromhex(hexcode))+(1,)
    mesh.materials.append(mat)
    mesh.update()
    ob=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    objects.append(ob)
    verts.clear()
    faces.clear()
    uvs.clear()

for n,r in [(1,.96),(3,.78),(5,.61)]:
    circle(r,.027,.02,n,.92 if n!=1 else 1)
for j in range(16):
    v=ray(j*pi/8)
    spike(v*.72,v*(1 if j%2==0 else .87),.042)
    for s in [-1,1]:
        ribbon(lambda t:ray((j+s*t)*pi/8)*(.43+.28*t),lambda t: v,.015,n=10)
finish('Sigil','ff2144')
for j in range(5):
    a=j*tau/5
    ribbon(lambda t:ray(a+t*4)*(.17+t*.78)+Z*(.035+.39*t*t),lambda t:Z+ray(a+t*4)*.3,
           lambda t:.074*sin(t*pi),.84)
for j in range(12):
    d=ray(j*pi/6)
    spike(d*.74,d*.74+Z*(.21 if j%2 else .45),.026)
circle(.73,.03)
finish('Benediction','ffde74')

for name,col in [('Fire','ff6013'),('Venom','98ef24'),('Blood','f51440')]:
    circle(.95,.049,count=6,sweep=.89)
    circle(.76,.022)
    for i in range(26):
        a=i*tau/26
        height=rand(.24,1.05)
        if name=='Blood':
            v=ray(a)
            spike(v*rand(.12,.43),v*rand(.65,1.14)+Z*height*.61,rand(.014,.073))
        else:
            def angle(t): return a+t*(.4 if name=='Fire' else 1.4)
            ribbon(lambda t:ray(angle(t))*(.45+.31*sin(t*2.7))+Z*(t*height),
                   lambda t:ray(angle(t)+pi/2),lambda t:.138*sin(pi*t)**.62*(1.3-t),.52,.83,15)
            if name=='Venom':
                p=ray(a)*.64+Z*height
                spike(p,p+Z*.048,.018)
    finish(name,col)

for j in range(23):
    d=ray(j*2.4)
    h=rand(.25,1.18)
    spike(d*.36,d*rand(.6,1.08)+Z*h,.046+h*.052)
    spike(d*.48,d*.98+Z*.095,.025)
circle(.98,.024)
finish('Frost','48dafa')

def bolt(start,end,w,n,branch):
    p=start
    for j in range(1,n+1):
        q=start.lerp(end,j/n)
        if j!=n: q+=ray(rand(0,tau))*w*2.4
        for d in [ray(0),ray(pi/2)]:
            ribbon(lambda t:p.lerp(q,t),lambda t:d,w,.99,1,1)
        if branch and j%3==0:
            bolt(q,q+ray(rand(0,tau))*.53-Z*.57,.019,6,False)
        p=q
bolt(Z*3.4,Z*.012,.065,17,True)
for j in range(8):
    bolt(Z*.11,ray(j*pi/4)*.98,.023,7,False)
finish('Storm','6cafff')

for j in range(4):
    def a(t): return -1.32+t*2.64+j*.11
    ribbon(lambda t:ray(a(t))*(.98-j*.089)+Z*(t*.2+j*.065),lambda t:ray(a(t))+Z*.19,
           lambda t:(.139 if not j else .028)*sin(pi*t)**.7)
finish('Crescent','ffac39')
for j in range(7):
    y=(j-3)*.075
    ribbon(lambda t:Vector((-t*(1-abs(y)),y+.03*sin(5*t+j),.06*cos(j+t*3))),lambda t:Z+ray(pi/2),
           lambda t:.063*(1-t),.84,.92,12)
spike(ray(pi)*.22,ray(0)*.26,.092)
finish('Comet','67fded')
for j in range(42):
    d=ray(j*2.4)
    h=rand(.15,.83)
    r=rand(.28,.99)
    spike(d*r*.67+Z*h*.69,d*r+Z*h,.019)
finish('Impact','ffd570')
for j in range(8):
    a=j*pi/4
    ribbon(lambda t:ray(a+2.6*t)*(.97-.84*t)+Z*t*2.8,lambda t:ray(a+2.6*t+pi/2),
           lambda t:.065*sin(t*pi),.8,.93)
    spike(ray(a)*.79,ray(a)*.79+Z*rand(.3,1.4),.042)
circle(.97,.04)
circle(.84,.018,count=12,sweep=.72)
finish('Ascend','ffd458')

bpy.ops.export_scene.gltf(filepath=str(output/'veil_magic.glb'),export_format='GLB',export_animations=False)
for i,ob in enumerate(objects):
    ob.location=((i%4-1.5)*2.8,(i//4-1)*3.2,0)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender/VeilMagic.blend'),compress=True)
