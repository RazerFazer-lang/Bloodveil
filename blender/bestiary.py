"""Blender 5.2: Bloodveil bestiary. Run in background with --factory-startup.
Author in game coordinates (+Y up, +Z forward), export one surface per species.
The shader animates UV2 joint groups, UV1 stores pivot depth and luminosity.
"""
import bpy
from math import cos, sin, tau, pi
from mathutils import Vector as V
from pathlib import Path

root = Path(__file__).resolve().parents[1]
out = root / 'assets/models/bestiary'
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
# hide, mantle, trim, magic
skins = {
    'ghoul':'75827b 552436 e3cfaa adff49',
    'bat':'3a2149 8f2049 e6a4ad ff2c64',
    'mage':'292340 633691 b6a0db ca66ff',
    'hellhound':'302537 86222b be8152 ff6015',
    'exploder':'3e5240 85952c d4e673 b9ff19',
    'knight':'34415b 922635 c7ad79 ff3932',
    'commander':'261e36 a91337 f4b050 ff1940',
    'eikthyrn':'533729 286743 d7c587 57ff9f',
    'ayame':'214267 b62b61 ffdbab ff81cd',
    'aurel':'483255 92529b ffc65a ffd731',
    'morvath':'253752 275071 a2bbc4 36e7ff',
    'sanguis':'651024 b5173a ffd079 ff2044',
    'ignis':'282137 762c23 cb6940 ff6709',
    'draculis':'241e39 8a0d39 b8b4e8 ff2157'
}
H,C,T,F,D,B = range(6)
models = []
def limb(g=0, a=0, b=0):
    global joint
    joint=(g,a,b)

def poly(m,*pts):
    n=len(vertices)
    vertices.extend((x,-z,y) for x,y,z in pts)
    faces.append(tuple(range(n,n+len(pts))))
    data.append((m,joint))

def loft(m,rows,n=9):
    # rows: x,y,z, horizontal and sagittal radii
    rings=[]
    for x,y,z,w,d in rows:
        rings.append([(x+w*cos(tau*i/n),y,z+d*sin(tau*i/n)) for i in range(n)])
    for lo,hi in zip(rings,rings[1:]):
        for i in range(n):
            poly(m,lo[i-1],hi[i-1],hi[i],lo[i])
    poly(m,*rings[0])
    poly(m,*reversed(rings[-1]))

def oval(m,p,w,h,d,n=8):
    x,y,z=p
    loft(m,[(x,y+h*v,z,w*r,d*r) for v,r in [(-1,.22),(-.5,.87),(.16,1),(.72,.72),(1,.19)]],n)

def rod(m,p,q,r,s=None,n=6):
    p,q=V(p),V(q)
    axis=(q-p).normalized()
    u=axis.orthogonal().normalized()
    v=axis.cross(u)
    rings=[]
    for pt,rad in [(p,r),(q,r if s is None else s)]:
        rings.append([pt+rad*(cos(tau*i/n)*u+sin(tau*i/n)*v) for i in range(n)])
    a,b=rings
    for i in range(n):
        poly(m,a[i-1],a[i],b[i],b[i-1])
    poly(m,*reversed(a))
    poly(m,*b)

def branch(m,*points):
    for a,b in zip(points,points[1:]):
        rod(m,a[:3],b[:3],a[3],b[3])

def gem(m,x,y,z,w,h):
    loft(m,[(x,y-h,z,.002,.002),(x,y,z,w,w*.69),(x,y+h,z,.002,.002)],4)

def halo(m,y,z,r,thick,arcs=1):
    for i in range(48):
        if arcs>1 and i % (48//arcs)==0:
            continue
        def p(j,d):
            return (d*cos(j*tau/48),y+d*sin(j*tau/48),z)
        poly(m,p(i,r),p(i+1,r),p(i+1,r+thick),p(i,r+thick))

def motes(count,r,h):
    limb(5)
    for i in range(count):
        a=tau*i/count
        gem(F,r*cos(a),h+.16*cos(a*3),r*sin(a),.032,.085 if count>6 else .053)
    limb()

def wings(y,span,drop):
    for s in (-1,1):
        limb(3 if s<0 else 4,s*.16,y)
        def p(x,v,d=0):
            return (s*(.16+span*x),y+v*drop,-.11-d)
        elbow=p(.46,.79,.19)
        branch(H,(*p(0,0),.09),(*elbow,.067),(*p(.8,1,.16),.036),(*p(1,.73),.003))
        rod(T,elbow,p(.51,1.1,.2),.054,.003)
        tips=[p(0,-.24),p(.26,-.64,.18),p(.57,-.46,.28),p(.84,-.09,.22),p(1,.73)]
        for a,b in zip(tips,tips[1:]):
            middle=(V(a)+V(b))*.5+V((0,.21*drop,-.06))
            poly(C,elbow,a,middle)
            poly(C,elbow,middle,b)
            rod(H,elbow,b,.044,.006)
            rod(T,a,middle,.013,.007,4)
        poly(C,p(0,0),elbow,tips[0])
        poly(C,elbow,p(.8,1,.16),tips[-1])
    limb()

def beast(bat):
    if bat:
        oval(H,(0,.29,0),.24,.39,.2)
        wings(.48,1.28,.65)
        for s in [-1,1]:
            branch(T,(s*.09,.12,0,.045),(s*.14,-.11,.02,.025),(s*.14,-.17,.12,.002))
        y,z=.57,.16
    else:
        oval(H,(0,.62,0),.34,.34,.74)
        oval(C,(0,.72,.36),.38,.42,.33)
        branch(H,(0,.67,-.51,.13),(0,.91,-.97,.092),(0,.85,-1.23,.035))
        gem(F,0,.89,-1.22,.085,.18)
        for j in range(6):
            rod(F,(0,.97-j*.037,.37-j*.14),(0,1.29-j*.06,.14-j*.14),.074,.003)
        for s in [-1,1]:
            for f in [-1,1]:
                limb(1 if s==f else 2,f*.43,.64)
                x=s*.215
                branch(H,(x,.71,f*.43,.15),(x,.36,f*.43-.13*f,.095),(x,.08,f*.43,.062))
                oval(C,(x,.09,f*.43+.055),.113,.09,.16)
                rod(T,(x,.16,f*.43),(x,.23,f*.43),.089)
        limb()
        y,z=.94,.67
    oval(H,(0,y,z),.265,.245,.242)
    oval(D,(0,y-.095,z+.21),.166,.104,.18)
    for s in [-1,1]:
        rod(H,(s*.15,y+.09,z),(s*.29,y+.46,z-.1),.115,.003)
        rod(C,(s*.16,y+.14,z+.058),(s*.26,y+.39,z-.057),.065,.003)
        rod(F,(s*.045,y,z+.237),(s*.195,y+.067,z+.165),.036,.022)
        rod(B,(s*.106,y-.09,z+.32),(s*.12,y-.236,z+.32),.036,.002)

def ghoul():
    loft(H,[(0,.64,0,.2,.16),(0,.94,.045,.155,.14),(0,1.21,.17,.35,.23),(0,1.34,.24,.21,.17)])
    oval(B,(0,1.38,.435),.206,.224,.205)
    oval(D,(0,1.28,.57),.158,.095,.105)
    for s in [-1,1]:
        oval(D,(.086*s,1.41,.603),.09,.071,.047,6)
        gem(F,.084*s,1.41,.648,.042,.04)
        for i in range(3):
            rod(B,(s*(.033+i*.041),1.33,.666),(s*(.033+i*.041),1.24,.67),.017,.006,4)
            rod(B,(s*.02,1.16-i*.074,.377-i*.033),(s*(.27-i*.035),1.21-i*.079,.245-i*.02),.033,.02)
            rod(B,(s*.15,1.26,.14-i*.093),(s*.19,1.57,.05-i*.13),.056,.002)
        limb(1 if s>0 else 2,.15,1.22)
        branch(H,(s*.32,1.23,.17,.13),(s*.47,.88,.13,.083),(s*.47,.72,.54,.11))
        for j in range(3):
            x=s*(.39+j*.078)
            branch(B,(x,.73,.53,.04),(x,.65,.71,.023),(x,.52,.76,.002))
        limb()
    loft(C,[(0,.51,0,.32,.223),(0,.76,0,.235,.19)])

def robe():
    limb(6)
    loft(C,[(0,.11,-.16,.52,.37),(0,.41,-.09,.408,.29),(0,.94,0,.24,.2)],14)
    for i in range(12):
        a=tau*i/12
        def p(t,y,r):
            return (r*cos(t),y,r*.73*sin(t)-.15*(1-y))
        poly(H,p(a-.27,.8,.3),p(a+.27,.8,.3),p(a,.04+.14*(i%2),.62))
        rod(T,p(a,.13,.555),p(a,.62,.34),.018,.007,4)
    limb()

def legs():
    for s in [-1,1]:
        limb(1 if s<0 else 2,0,.78)
        x=s*.17
        branch(H,(x,.8,0,.147),(x,.46,.057,.12),(x,.14,-.01,.087))
        oval(D,(x,.102,.069),.134,.099,.206)
        rod(C,(x,.19,0),(x,.39,.045),.1,.129)
        gem(T,x,.4,.16,.078,.115)
    limb()

def cyst():
    oval(H,(0,.91,0),.495,.557,.43,10)
    oval(D,(0,1.31,.27),.25,.235,.21)
    for s in [-1,1]:
        gem(F,s*.086,1.34,.462,.045,.056)
        limb(1 if s>0 else 2,0,1.14)
        branch(H,(s*.38,1.14,0,.135),(s*.53,.92,.07,.086),(s*.54,.67,.15,.13))
        limb()
    for i in range(13):
        a=i*2.4
        y=.8+.054*i
        r=.45 if i<9 else .29
        x,z=r*cos(a),r*sin(a)-.09
        oval(C,(x,y,z),.195,.214,.18,6)
        oval(F,(x*1.22,y+.083,z*1.23),.103,.14,.1,6)
    for i in range(5):
        a=i*tau/5
        rod(D,(.23*cos(a),1.27,.23*sin(a)-.16),(.37*cos(a),1.79,.37*sin(a)-.21),.091,.002)

def faceplate(k):
    oval(D,(0,1.66,.018),.21,.253,.202)
    if k=='mage':
        loft(C,[(0,1.41,0,.32,.27),(0,1.78,-.01,.248,.232),(0,1.99,-.11,.142,.144),(0,2.1,-.28,.012,.02)])
        oval(D,(0,1.655,.147),.18,.182,.123)
        halo(T,1.67,.271,.199,.015,4)
        gem(F,0,1.72,.274,.028,.075)
    elif k=='ayame':
        loft(B,[(0,1.42,.155,.04,.074),(0,1.64,.11,.203,.16),(0,1.79,.084,.186,.148)])
        for s in [-1,1]:
            rod(B,(s*.133,1.76,.12),(s*.25,2.08,.063),.09,.003)
            rod(C,(s*.139,1.76,.182),(s*.232,2,.119),.051,.004)
            branch(D,(s*.195,1.73,0,.075),(s*.29,1.36,-.19,.102),(s*.41,.82,-.48,.008))
            gem(C,.12*s,1.58,.23,.023,.052)
        gem(C,0,1.53,.252,.045,.03)
        halo(F,1.68,-.3,.51,.018,8)
    elif k=='eikthyrn':
        loft(B,[(0,1.34,.322,.07,.092),(0,1.65,.14,.233,.159),(0,1.87,.06,.19,.18)])
        for s in [-1,1]:
            branch(T,(s*.137,1.77,0,.09),(s*.39,1.98,-.05,.074),(s*.739,2.08,-.09,.06),(s*.9,2.41,-.159,.034),(s*.84,2.72,-.13,.002))
            for x,y in [(.37,1.98),(.6,2.05),(.83,2.29)]:
                branch(T,(s*x,y,-.079,.045),(s*(x-.06),y+.24,0,.03),(s*(x-.015),y+.46,.064,.002))
            rod(F,(s*.127,1.727,.229),(s*.181,1.786,.198),.026,.006)
        gem(F,0,1.756,.291,.042,.083)
    else:
        loft(H,[(0,1.44,.05,.145,.16),(0,1.68,.041,.231,.205),(0,1.81,0,.219,.209),(0,1.934,-.027,.092,.084)])
        if k in ['commander','ignis','draculis']:
            for s in [-1,1]:
                branch(T if k!='ignis' else D,(s*.155,1.74,0,.097),(s*.34,1.94,-.081,.077),(s*.39,2.22,-.11,.04),(s*.29,2.37,0,.002))
        if k=='sanguis':
            loft(C,[(0,1.8,0,.221,.199),(0,2.15,0,.27,.12),(0,2.46,0,.016,.026)],8)
            rod(T,(0,1.807,.218),(0,2.431,.034),.043,.012)
            gem(F,0,2.104,.187,.055,.098)
            halo(T,1.84,-.35,.76,.045)
            halo(F,1.84,-.35,.692,.013,8)
        if k=='knight':
            branch(C,(0,1.88,0,.079),(0,2.109,-.13,.123),(0,2.015,-.39,.096),(0,1.83,-.55,.002))
        if k in ['commander','aurel','morvath','draculis']:
            for i in range(9):
                a=tau*i/9
                rod(T,(.186*sin(a),1.769,.189*cos(a)),(.301*sin(a),2.02+.18*(i%2),.249*cos(a)),.067,.002)
            if k=='aurel':
                halo(T,1.71,-.24,.586,.038)
                for i in range(20):
                    a=tau*i/20
                    rod(F if i%2 else T,(.59*cos(a),1.71+.59*sin(a),-.25),(.82*cos(a),1.71+.82*sin(a),-.26),.049,.002)
            if k=='morvath':
                for i in range(-2,3):
                    rod(B,(i*.046,1.57,.235),(i*.042,1.45,.198),.023,.014)
        for s in [-1,1]:
            rod(T,(0,1.7,.269),(s*.211,1.764,.147),.04,.022)
        gem(T,0,1.61,.253,.037,.176)
    for s in [-1,1]:
        z=.267 if k=='mage' else .251
        rod(F,(s*.045,1.635,z),(s*.159,1.667,z-.047),.03,.018)

def mantle(k):
    priest=k in ['ayame','mage','morvath','sanguis','aurel']
    if priest:
        robe()
    else:
        legs()
    broad=1.27 if k in ['commander','ignis'] else .92 if priest else 1.05
    loft(H,[(0,.67,0,.29,.2),(0,.96,0,.24,.197),(0,1.286,0,.38*broad,.242),(0,1.456,0,.273,.17)],12)
    loft(T,[(0,.777,0,.293,.221),(0,.86,0,.282,.229)])
    for i in range(3):
        y=.916+i*.088
        loft(C if priest else H,[(0,y,0,.283+i*.04,.217),(0,y+.105,0,.318+i*.04,.247)])
    if k=='ayame':
        for s in [-1,1]:
            rod(B,(s*.245,1.423,.172),(-s*.166,1.01,.231),.051,.036)
            oval(C,(s*.138,.912,.256),.145,.077,.077)
        oval(T,(0,.92,.304),.062,.062,.047)
    elif k=='ignis':
        for i in range(4):
            for s in [-1,1]:
                rod(F,(0,.946+i*.118,.25),(s*(.237+i*.054),1.032+i*.118,.126),.022,.008)
        for s in [-1,1]:
            for i in range(4):
                gem(H,s*(.42+.117*i),1.4-i*.063,-.052,.168,.298)
    elif k=='sanguis':
        for s in [-1,1]:
            rod(T,(s*.19,1.46,.18),(s*.261,.18,.27),.06,.079)
            for i in range(6):
                gem(F,s*(.19+i*.012),1.36-i*.217,.262+i*.018,.026,.057)
            for i in range(10):
                u=i/9
                oval(T,(s*u*.34,1.117+.28*u*u,.286-.111*u),.031,.033,.033,5)
        gem(F,0,1.01,.291,.042,.116)
    elif k=='morvath':
        for s in [-1,1]:
            for i in range(5):
                branch(B,(0,.93+i*.083,.271,.026),(s*(.216+i*.019),.99+i*.084,.205,.03),(s*.32,1+i*.086,.092,.01))
            oval(B,(s*.462,1.436,.136),.164,.167,.136)
            for j in [-1,1]:
                oval(D,(s*.462+j*.059,1.44,.256),.053,.048,.03,6)
                gem(F,s*.462+j*.059,1.44,.281,.02,.025)
    elif k=='eikthyrn':
        for i in range(-3,4):
            branch(T,(i*.084,1.418,.181,.052),(i*.067,1.149,.27,.034),(i*.036,.82,.253,.006))
    elif k=='draculis':
        for s in [-1,1]:
            poly(C,(s*.076,1.14,.239),(s*.622,1.961,-.244),(s*.49,1.376,-.25))
            rod(T,(s*.076,1.14,.239),(s*.622,1.961,-.244),.034,.009)
            for i in range(3):
                rod(T,(0,.96+i*.089,.247),(s*.248,1.06+i*.089,.209),.014)
        gem(F,0,1.186,.269,.058,.094)
    else:
        gem(T,0,1.248,.242,.139,.23)
        gem(F,0,1.244,.322,.076,.129)
        gem(F,0,.821,.224,.056,.075)
    if k=='draculis':
        wings(1.37,1.7,1.2)
    if k=='ayame':
        for s in [-1,1]:
            for i in range(4):
                x=s*(.47+.151*i)
                h=1.819-.239*i
                branch(B if i%2 else C,(s*.12,.91,-.129,.134),(x,.87,-.57,.168),(x*1.17,h,-.62,.092),(x*1.18,h+.218,-.491,.002))
    for s in [-1,1]:
        limb(6)
        for i in range(4):
            x=s*i*.074
            poly(C,(x,1.4,-.17),(x+s*.119,1.4,-.14),(x*2.35+s*.179,.35+.19*(i%2),-.55),(x*2.35,.16+.15*(i%2),-.62))
        limb()
        x=.39*s*broad
        oval(H,(x,1.371,0),.253,.184,.284)
        rod(T,(x,1.29,0),(x,1.339,0),.266,.269,10)
        if k in ['commander','ignis','eikthyrn','morvath','aurel','draculis']:
            for i in range(3):
                rod(F if k=='ignis' else T,(x,1.435,.128-i*.12),(x+s*(.248+.062*i),1.65+.104*i,.157-i*.153),.086,.002)
        if k=='eikthyrn':
            for i in range(5):
                oval(C,(x+s*i*.048,1.421-.062*i,-.028),.174,.142,.258,6)
        limb(1 if s>0 else 2,0,1.313)
        hand=x+s*.171
        branch(H,(x,1.332,0,.134),(hand,1.026,.021,.112),(hand,.874,.273,.099))
        rod(C,(hand,1.087,.015),(hand,.911,.218),.14,.184 if priest else .121)
        rod(T,(hand,.929,.189),(hand,.908,.219),.182 if priest else .142)
        oval(D,(hand,.84,.295),.106,.13,.109)
        if k=='ayame':
            for j in range(10):
                def fan(i):
                    a=i*.228-.66
                    return (hand+s*.479*cos(a),.84+.479*sin(a),.4)
                poly(C if j%2 else B,(hand,.84,.398),fan(j),fan(j+1))
                rod(T,fan(j),fan(j+1),.012)
        elif k=='eikthyrn':
            for j in range(4):
                x=hand+s*(j-1)*.063
                branch(H,(x,.813,.32,.052),(x+s*.093,.534,.427,.038),(x,.252+.041*j,.53,.003))
                gem(F,x,.666,.398,.018,.062)
        elif k=='aurel':
            for j in range(3):
                p=(hand+s*(.12+j*.111),1.46-j*.162,.368)
                rod(T,(hand,.787,.335),p,.019,.009)
                for i in range(6):
                    x=p[0]+(-1)**i*.047
                    gem(T,x,p[1]+i*.055,p[2],.067,.084)
                gem(F,p[0],p[1]+.355,p[2],.038,.128)
        elif k=='sanguis':
            rod(T,(hand,.83,.4),(hand,.34,.401),.014)
            gem(T,hand,.35,.4,.131,.206)
            gem(F,hand,.35,.469,.089,.111)
        elif priest:
            gem(F,hand,.789,.494,.08,.134)
        elif k in ['commander','knight']:
            gem(H,hand,.911,.39,.255,.47)
            gem(T,hand,.911,.504,.18,.326)
            gem(C,hand,.911,.568,.138,.26)
            gem(F,hand,.911,.617,.054,.139)
        else:
            for j in range(3):
                rod(F if k=='ignis' else T,(hand+s*(j-1)*.067,.811,.325),(hand+s*(j-1)*.101,.541,.528),.042,.002)
        limb()
    faceplate(k)
    if k!='knight':
        motes(5 if k=='mage' else 11,.84 if k=='mage' else 1.03,1.17)

for index,(key,palette) in enumerate(skins.items()):
    vertices,faces,data=[],[],[]
    limb()
    if key in ['hellhound','bat']:
        beast(key=='bat')
    elif key=='ghoul':
        legs()
        ghoul()
    elif key=='exploder':
        legs()
        cyst()
    else:
        mantle(key)
    mesh=bpy.data.meshes.new(key)
    mesh.from_pydata(vertices,[],faces)
    obj=bpy.data.objects.new(key,mesh)
    bpy.context.collection.objects.link(obj)
    obj.location=((index%7-3)*4.4,(index//7)*4,0)
    colors=[]
    for i,hexcode in enumerate(palette.split()+['141120','eee2ca']):
        c=[(v/255)**2.2 for v in bytes.fromhex(hexcode)]
        metal=.75 if i==T else .39 if key in ['knight','commander','draculis','ignis'] and i==H else .02
        colors.append((*c,metal))
        mat=bpy.data.materials.new(key+'_'+str(i))
        mat.diffuse_color=(*c,1)
        mat.use_nodes=True
        bs=mat.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=(*c,1)
        bs.inputs['Metallic'].default_value=metal
        if i==F:
            bs.inputs['Emission Color'].default_value=(*c,1)
            bs.inputs['Emission Strength'].default_value=3.0
        mesh.materials.append(mat)
    mesh.uv_layers.new(name='pivot')
    mesh.uv_layers.new(name='joints')
    attr=mesh.color_attributes.new('pigment','FLOAT_COLOR','CORNER')
    for f,(m,(g,a,b)) in zip(mesh.polygons,data):
        f.material_index=m
        for li in f.loop_indices:
            attr.data[li].color=colors[m]
            mesh.uv_layers[0].data[li].uv=(a,.73 if m==F else 0)
            mesh.uv_layers[1].data[li].uv=(g,b)
    mesh.color_attributes.active_color=attr
    models.append(obj)

bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender/Bestiary.blend'))
for obj in models:
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    obj.location=(0,0,0)
    obj.data.materials.clear()
    bpy.ops.export_scene.gltf(filepath=str(out/(obj.name+'.glb')),export_format='GLB',use_selection=True,
                              export_vertex_color='ACTIVE',export_materials='NONE',export_animations=False)
    print(obj.name,sum(len(p.vertices)-2 for p in obj.data.polygons),'triangles')
