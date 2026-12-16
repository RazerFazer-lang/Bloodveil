"""Original atmospheric meshes for Bloodveil. UV channels control tint and opacity.
Run with blender -b --factory-startup -P blender/veil_weather.py
"""
import bpy
from math import sin,cos,pi,tau
from mathutils import Vector as V
from random import Random
from pathlib import Path

root=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=Random(708)
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
O=V((0,0,0))
verts,faces,uvs,obs=[],[],[],[]
def ray(a):
    return X*cos(a)+Y*sin(a)

def point(p,k=.5,a=1):
    verts.append(p)
    uvs.append((k,1-a))
    return len(verts)-1

def fan(c,outline,k=.8,edge=.22,alpha=1,rim=1):
    m=point(c,k,alpha)
    ids=[point(p,edge,rim) for p in outline]
    for j in range(len(ids)):
        faces.append((m,ids[j-1],ids[j]))

def strip(fn,side,n=12,mid=.95,edge=.2,rim=0,fade=False):
    for i in range(n+1):
        t=i/n
        c=fn(t)
        d=side(t)
        a=sin(pi*t)**.65 if fade else 1
        row=[point(c-d,edge,rim*a),point(c,mid,a),point(c+d,edge,rim*a)]
        if i:
            for j in range(2):
                faces.append((prev[j],prev[j+1],row[j+1],row[j]))
        prev=row

def disc(c,r,k,edge=.2,rim=0,n=12):
    fan(c,[c+ray(j*tau/n)*r for j in range(n)],k,edge,1,rim)

def save(name,color):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    layer=mesh.uv_layers.new(name='Tint and veil')
    for loop in mesh.loops:
        layer.data[loop.index].uv=uvs[loop.vertex_index]
    mat=bpy.data.materials.new(name)
    mat.diffuse_color=tuple((b/255)**2.2 for b in bytes.fromhex(color))+(1,)
    mat.use_backface_culling=False
    mesh.materials.append(mat)
    mesh.update()
    ob=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    obs.append(ob)
    verts.clear()
    faces.clear()
    uvs.clear()

# Folded, notched blossom and serrated elm leaf.
for name,size in [('Petal',.105),('Elm',.18)]:
    path=[]
    for i in range(24):
        a=tau*i/24
        x=sin(a)*(.67+.21*cos(a))
        y=cos(a)
        if name=='Petal':
            y-=.27*max(0,cos(a))**74
        else:
            x*=.77+.11*(-1)**i
        path.append(V((x,y,.36*x*x+.21*y*y+.11*x))*size)
    fan(-Z*.014,path,.13,.94)
    strip(lambda t:Y*(t-.6)*size*1.52,lambda t:X*.007,5,.95,.6)
    save(name,'ffaac9' if name=='Petal' else '84b842')

disc(O,.24,.63,.03,0)
disc(Z*.002,.044,1,.95,.85,8)
fan(Z*.052,[ray(i*pi/3)*.035 for i in range(6)],1,.85)
save('Pollen','fffba1')

# Shafts of sunlight with feathered ends and fine parallel streaks.
for j,(x,w) in enumerate([(0,.94),(-1.12,.068),(.78,.28),(1.32,.11)]):
    strip(lambda t:V((x+3.1*t,1.3*t,.05+7*t)),lambda t:V((w,-.3*w,0))*(1.32-.55*t),14,.82,.16,0,True)
save('Shaft','fff4b8')

for j,r in enumerate([.58,.79,1.]):
    strip(lambda t:ray(t*tau*.94+j*2)*r,lambda t:ray(t*tau*.94+j*2)*.027,48,1,.37,0,True)
save('Ripple','c2fcff')

# Koi swim towards Blender +Y. Continuous tail weighted by longitudinal position.
for j,(y,w,h) in enumerate([(-.42,.022,.015),(-.24,.05,.035),(-.055,.084,.052),(.1,.107,.079),(.22,.08,.066),(.285,.034,.032),(.3,.002,.001)]):
    row=[point(V((w*cos(i*pi/5),y,h*sin(i*pi/5))),.88 if j in (2,4,5) else .16) for i in range(10)]
    if j:
        for i in range(10):
            faces.append((prev[i-1],prev[i],row[i],row[i-1]))
    prev=row
for s in (-1,1):
    for y,x in [(-.36,.1),(.09,.17),(-.13,.098)]:
        fan(V((x*s*.52,y-.05,0)),[V((0,y+.045,0)),V((s*x,y-.072,.018)),V((s*x*.66,y-.134,0)),V((0,y-.06,0))],.32,.9,.95,.42)
save('Koi','ffa454')

for s in (-1,1):
    for cy,r in [(.053,.108),(-.064,.075)]:
        c=V((r*s,cy,.012))
        path=[c+V((s*r*cos(a),r*(.78*sin(a)+.38*cos(a)),.03*sin(a))) for a in [tau*i/14 for i in range(14)]]
        fan(c,path,.84,.025)
        for i in [0,2,4,11]:
            disc(c.lerp(path[i],.72)+Z*.009,.013,1,.8,1,6)
strip(lambda t:Y*(t-.5)*.24,lambda t:X*.014,3,.04,.12,1)
save('Butterfly','bf82fc')

for i in range(11):
    d=ray(i*tau/11)
    strip(lambda t:Z*.096*t+.097*t*t*d,lambda t:X*.005+Y*.002,4,1,.7,.25)
strip(lambda t:Z*(t-1)*.09,lambda t:X*.011,2,.56,.14,.45)
save('Thistle','ffefbc')

for j in range(4):
    a=j*pi*.5
    strip(lambda t:Z*(.86*t)+ray(a+t*4)*(.14*sin(t*pi))+X*t*t*.26,
          lambda t:ray(a+1.57)*(.014+.113*sin(pi*t)**.7)*(1-.66*t),18,.97,.22,0,True)
disc(Z*.176,.47,.56,.05)
save('Wisp','7bfaff')
for i in range(3):
    strip(lambda t:V((t*8-4,.33*sin(8*t+i*3),.15+.12*i+.10*sin(10*t+i))),
          lambda t:V((0,1,.22))*(.53+.23*sin(9*t+i)),26,.54,.16,0,True)
save('Mist','a69fd2')

for s in (-1,1):
    fan(V((s*.19,0,.03)),[V((x*s,y,z)) for x,y,z in [(0,.06,0),(.21,.14,.1),(.4,.055,0),(.52,-.04,-.09),(.36,-.022,0),(.39,-.10,.01),(.17,-.066,.04),(0,-.05,0)]],.14,.36)
fan(O,[V((0,.24,.02)),V((.067,0,0)),V((.09,-.24,0)),V((-.09,-.24,0)),V((-.067,0,0))],.12,.06)
save('Raven','342447')

# Stained glass rose with lancet tracery.
for j in range(12):
    a=tau*j/12
    d=ray(a)
    for r,w in [(.5,.31),(.84,.12)]:
        fan(d*r,[d*(r+w*cos(t))+ray(a+pi/2)*w*.36*sin(t) for t in [tau*k/14 for k in range(14)]],1 if j%2 else .42,.17,.85,.2)
    strip(lambda t:ray(a+t*pi/6)*(.85+.13*sin(pi*t)),lambda t:ray(a+t*pi/6)*.034,12)
for r in [.18,.29,.8,1.03]:
    strip(lambda t:ray(t*tau)*r,lambda t:ray(t*tau)*.019,80)
save('Rosette','da2c55')

for j in range(5):
    a=tau*j/5
    def branch(t):
        return ray(a)*t+ray(a+pi/2)*(.05*sin(t*28)*t+.12*t*t)
    strip(branch,lambda t:ray(a+pi/2)*(.055*(1-t)+.003),32,.94,.06,0,True)
    for k in range(2):
        c=branch(.29+k*.34)
        strip(lambda t:c+ray(a+(-1)**k*.82)*t*.25,lambda t:ray(a+1.57)*.022*(1.01-t),6,.74)
disc(O,.49,.33,.06)
save('Fissure','ff6d13')
strip(lambda t:V((.018*sin(t*4),0,t*.32)),lambda t:X*.024,6,1,.3,0,True)
disc(Z*.08,.118,.98,.14)
save('Cinder','ff9314')
strip(lambda t:V((.21*t,.14*t,t*.95)),lambda t:X*.025,4,.93,.35,0,True)
save('Rain','bbddff')
for j in range(6):
    d=ray(tau*j/6)
    strip(lambda t:d*t*.18+Z*.19*sin(t*2.2),lambda t:ray(tau*j/6+1.57)*.018,5,.91,.56,0,True)
save('Splash','cff5ff')
bpy.ops.export_scene.gltf(filepath=str(root/'assets/models/vfx/weather.glb'),export_format='GLB',export_animations=False)
for i,ob in enumerate(obs):
    ob.location=((i%4-1.5)*5,(i//4-2)*5,0)
    if max(ob.dimensions)<1: ob.scale*=3
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender/Weather.blend'),compress=True)
