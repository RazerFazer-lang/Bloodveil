"""Two hand-authored meadow layouts. Run in Blender 5.2 in background mode."""
import bpy, math, random
from math import sin, cos, pi, tau
from mathutils import Vector as V
from pathlib import Path
from collections import defaultdict

root=Path(__file__).resolve().parents[1]
src=root/'blender/worlds'
game=root/'assets/models/worlds'
src.mkdir(exist_ok=True)
game.mkdir(exist_ok=True)
Z=V((0,0,1))
X=V((1,0,0))
Y=V((0,1,0))
rng=random.Random()
rand=rng.uniform
pick=rng.choice
def radial(a):
    return X*cos(a)+Y*sin(a)

def polygon(mat,vs):
    i=len(verts)
    verts.extend(vs)
    faces.append(tuple(range(i,i+len(vs))))
    colors.append(mat)

def finish(name,origin=V((0,0,0))):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([p-origin for p in verts],[],faces)
    keys=list(dict.fromkeys(colors))
    for k in keys:
        mesh.materials.append(mats[k])
    mesh.polygons.foreach_set('material_index',[keys.index(k) for k in colors])
    mesh.update()
    ob=bpy.data.objects.new(name,mesh)
    ob.location=origin
    bpy.context.collection.objects.link(ob)
    verts.clear()
    faces.clear()
    colors.clear()
    return ob

def pole(p,q,r,s,m,n=8):
    axis=(q-p).normalized()
    u=axis.orthogonal().normalized()
    v=axis.cross(u)
    rings=[[a+size*(u*cos(t*tau/n)+v*sin(t*tau/n)) for t in range(n)] for a,size in [(p,r),(q,s)]]
    a,b=rings
    for j in range(n):
        polygon(m,[a[j-1],a[j],b[j],b[j-1]])
    polygon(m,b)
    polygon(m,a[::-1])

def oval(p,r,mat,n=8):
    rows=[]
    for h,w in [(-.93,.36),(-.39,.94),(.25,1),(.78,.68),(.98,.21)]:
        row=[]
        for j in range(n):
            a=tau*j/n+h*.46
            row.append(p+V((r[0]*w*cos(a),r[1]*w*sin(a),h*r[2]))*rand(.83,1.14))
        if rows:
            last=rows[-1]
            for j in range(n):
                polygon(mat,[last[j-1],last[j],row[j],row[j-1]])
        rows.append(row)
    polygon(mat,row)
    polygon(mat,rows[0][::-1])

def tree(p,h):
    b=p+Z*h*.46+X*h*.065
    pole(p,b,h*.052,h*.028,'bark')
    for j in range(6):
        d=radial(j*2.39)
        pole(p+Z*.46,p+d*.72,.16,.03,'bark',5)
        q=b+d*rand(.1,.32)*h+Z*h*rand(.14,.41)
        pole(b-Z*.18,q,.12,.038,'bark')
        for k in range(6):
            size=rand(.14,.245)*h
            c=q+radial(k*2.39)*h*.138+Z*h*rand(-.08,.12)
            palette=['rose','pink','pearl'] if spring else ['pine','leaf','sunleaf']
            oval(c,(size,size*.86,size*.64),palette[k%3],7)
            for l in range(5):
                m=c+radial(rand(0,tau))*size*.86+Z*rand(-.3,.52)
                d=radial(rand(0,tau))*.19
                polygon(pick(palette[1:]),[m-d,m-Y*.11+Z*.16,m+d,m+Y*.16])
    finish('Canopy',p)

def mill(p):
    pole(p,p+Z*4.6,1.48,1,'plaster',18)
    pole(p+Z*4.48,p+Z*6.37,1.49,.082,'roof',18)
    for h,r in [(.22,1.51),(3.48,1.2),(4.5,1.46)]:
        pole(p+Z*h,p+Z*(h+.12),r,r,'bark',18)
    for k in range(8):
        d=radial(k*pi/4)
        pole(p+d*1.35,p+d*1.03+Z*4.5,.077,.055,'timber')
        for h in [1.32,2.77]:
            c=p+radial(k*pi/4+.37)*(1.43-h*.1)+Z*h
            oval(c,(.22,.22,.33),'amber',6)
    pole(p-Y*1.37,p-Y*1.37+Z*1.77,.44,.33,'bark')
    finish('Mill',p)
    c=p-Y*1.68+Z*3.86
    pole(c-Y*.26,c+Y*.83,.24,.15,'timber')
    for j in range(4):
        a=j*pi/2+.5
        d=X*cos(a)+Z*sin(a)
        v=X*sin(a)-Z*cos(a)
        pole(c,c+d*3.22,.085,.045,'bark')
        for k in range(8):
            b=c+d*(.72+.304*k)
            end=b+d*.298
            polygon('linen',[b,b+v*.63,end+v*.63,end])
            pole(b,b+v*.68,.023,.02,'timber',4)
        pole(c+d*.72+v*.63,c+d*3.16+v*.63,.032,.03,'timber',5)
    finish('Sails',c)

def shrine(p):
    for s in [-1,1]:
        q=p+X*1.72*s
        pole(q,q+Z*4.3,.209,.148,'vermilion',12)
        pole(q,q+Z*.58,.25,.24,'slate')
        pole(q+Z*.55,q+Z*.63,.24,.24,'gold')
        for h in (3.15,3.98):
            pole(p+Z*h-X*2.53,p+Z*h+X*2.53,.145,.145,'vermilion')
        for j in range(8):
            def roof(t):
                return p+X*t*s*3+Z*(4.28+t**4*.43)
            pole(roof(j/8),roof((j+1)/8),.224,.224,'slate')
        q=p+X*s*2.18+Z*2.48
        pole(q,q+Z*.74,.024,.024,'gold')
        pole(q,q+Z*.5,.184,.184,'amber',10)
        for h in (0,.5):
            pole(q+Z*h,q+Z*(h+.08),.217,.206,'slate')
    pole(p+Z*3.15,p+Z*4.12,.28,.28,'gold',4)
    finish('Sanctuary',p)

def stream(y):
    return -4.7+2.6*sin(.28*y)+1.2*sin(.57*y)

def patch(p):
    hue=pick(['pearl','pink','gold'] if spring else ['iris','lilac','iris','linen','gold'])
    for j in range(29):
        c=p+radial(rand(0,tau))*rand(.06,1.34)
        d=radial(j*2.4)
        h=rand(.14,.44)
        tip=c+Z*h+d*.07
        polygon(pick(['grass','leaf','sunleaf']),[c-X*.055,c+X*.055,tip+d*.12])
        polygon('grass',[c-Y*.046,c+Y*.046,tip-d*.14])
        if j%2:
            continue
        pole(c,tip,.014,.009,'grass',3)
        if not spring and hue in ('iris','lilac'):
            pole(tip-Z*.09,tip+Z*.16,.07,.025,hue,5)
            continue
        for k in range(5):
            a=tau*k/5
            v=tip+radial(a)*.115+Z*.05
            t=radial(a+pi/2)*.054
            polygon(hue,[tip,v-t,v+radial(a)*.048,v+t])
        polygon('amber',[tip+Z*.026+radial(k*tau/6)*.051 for k in range(6)])

for spring,name in [(True,'sakura_ford'),(False,'honey_vale')]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng.seed(181 if spring else 346)
    verts,faces,colors=[],[],[]
    mats={}
    for key,hexcode in dict(bark='543237',timber='976242',plaster='fff0cb',roof='ac412f',linen='fff5d8',rose='cb5477',pink='ff99b9',pearl='ffe2df',vermilion='d13921',gold='ffb82e',amber='ffcb62',slate='37425a',leaf='679647',pine='246552',sunleaf='b1c95d',grass='528445',iris='804ac5',lilac='c694ff',stone='78868c',chalk='bbbba7').items():
        mat=bpy.data.materials.new(key)
        mat.use_nodes=True
        bs=mat.node_tree.nodes.get('Principled BSDF')
        color=[(v/255)**2.2 for v in bytes.fromhex(hexcode)]+[1.]
        bs.inputs['Base Color'].default_value=color
        mat.diffuse_color=color
        if key=='amber':
            bs.inputs['Emission Color'].default_value=color
            bs.inputs['Emission Strength'].default_value=2
        mats[key]=mat
    landmark=shrine if spring else mill
    landmark(V((5.6,5.1,0)))
    for x,y in [(-8,4.2),(9.8,-1.7),(-10,-5.7)]:
        tree(V((x,y,0)),rand(4,5.4))
    for i in range(64):
        x,y=rand(-54,54),rand(-54,54)
        if abs(x)<14 and abs(y)<11 or spring and abs(x-stream(y))<2.6:
            continue
        (landmark(V((x,y,0))) if i%10==0 else tree(V((x,y,0)),rand(3.2,6)))
    for j in range(470):
        x,y=rand(-55,55),rand(-55,55)
        if j<48:
            x,y=rand(-12,12),rand(-9,9)
        if spring and abs(x-stream(y))<1.6 or x*x+y*y<3:
            continue
        patch(V((x,y,0)))
        if j%22==0:
            finish('Wildflowers')
    if verts:
        finish('Wildflowers')
    if spring:
        for i in range(405):
            y=rand(-55,55)
            x=stream(y)+pick([-1,1])*rand(1.38,1.99)
            r=rand(.078,.39)
            oval(V((x,y,.04)),(r,r*.75,r*.63),pick(['stone','slate','chalk']),6)
        for y in range(-48,52,8):
            for j in range(7):
                oval(V((stream(y)+(j-3)*.51,y+rand(-.14,.14),.006)),(.297,.37,.075),'chalk',7)
        finish('Ford')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(src/(name+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(game/(name+'.glb')),export_format='GLB',export_animations=False,export_cameras=False)
