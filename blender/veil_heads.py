"""Portrait sculpts for the Bloodveil party. All dimensions below in millimetres.
X across, +D toward viewer, Z from chin. Objects are authored in rig bind space.
"""
from math import cos, sin, sqrt, exp, pi, tau
from random import Random

import bpy
from mathutils import Vector


SKIN = {
    "blood_knight": (.50, .255, .168),
    "crimson_cleric": (.215, .092, .055),
    "woodland_archer": (.65, .339, .213),
    "shadow_assassin": (.33, .16, .12)
}
GOLD = (.76, .415, .135)
DARK = (.011, .005, .006)


def clamp(t):
    return min(1., max(0., t))


def tone(col, n):
    return tuple(c*n for c in col)


def mix(c, d, t):
    return tuple(a + (b-a)*t for a,b in zip(c,d))


def bell(x, r):
    return exp(-(x / r)**2)


def spline(points, t):
    f = clamp(t)*(len(points)-1)
    i = min(int(f), len(points)-2)
    a, b = points[max(i-1, 0)], points[i]
    c, d = points[i+1], points[min(i+2, len(points)-1)]
    f -= i
    return tuple(q + .5*f*(r-p + f*(2*p-5*q+4*r-s+f*(3*(q-r)+s-p))) for p,q,r,s in zip(a,b,c,d))


class Sculpt:
    def __init__(self):
        self.v, self.faces, self.c, self.groups = [], [], [], []

    def grid(self, fn, u, v, mat=0, flip=False, wrap=False):
        start = len(self.v)
        stride = u if wrap else u+1
        for j in range(v+1):
            for i in range(stride):
                (x, y, z), rgb = fn(i/u, j/v)
                self.v.append((x*.001, -y*.001, 1.6+z*.001))
                self.c.extend((*rgb, 1.))
                if j == v or i == u:
                    continue
                a = start + j*stride+i
                b = a+1 if i+1 < stride else a+1-stride
                f = (a,b,b+stride,a+stride)
                self.faces.append(f[::-1] if flip else f)
                self.groups.append(mat)

    def lock(self, path, color, normal=(0,1,0), mat=1, ns=8, step=3, flutes=0):
        """Sweep shaped hair locks, pleats and metal welts in a moving frame."""
        n = (len(path)-1)*step
        prev = None
        aim = Vector(normal)
        samples = []
        for j in range(n+1):
            t = j/n
            p = spline(path,t)
            axis = (Vector(spline(path,t+.002)[:3])-Vector(spline(path,t-.002)[:3])).normalized()
            a = axis.cross(aim)
            if a.length < .02:
                a = axis.orthogonal()
            a.normalize()
            if prev is not None and a.dot(prev) < 0:
                a.negate()
            prev = a
            b = a.cross(axis)
            samples.append((Vector(p[:3]), a * max(.04,p[3]), b*max(.04,p[4])))
        def ring(u,v):
            ctr,a,b = samples[round(v*n)]
            w = u*tau
            f = cos(w*flutes+v) if flutes else 0
            return ctr + (a*cos(w)+b*sin(w))*(1+.06*f), tone(color, (1+.34*f)*(.64+.36*sin(pi*v)))
        start = len(self.v)
        self.grid(ring, ns,n,mat,wrap=True)
        end=start+ns*n
        self.faces += [tuple(reversed(range(start,start+ns))), tuple(range(end,end+ns))]
        self.groups.extend([mat,mat])

    def wire(self, path, r, color, mat=1, **kw):
        self.lock([(*p,r,r) for p in path],color,mat=mat,**kw)

    def dot(self, ctr, scale, color, mat=0, n=8):
        def form(u,v):
            el = (v-.5)*3.13
            d = cos(el)
            return (ctr[0]+scale[0]*d*sin(u*tau),ctr[1]+scale[1]*d*cos(u*tau),ctr[2]+scale[2]*sin(el)),color
        self.grid(form,n,n//2,mat,wrap=True)

    def finish(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.v, [], self.faces)
        mesh.update()
        for material,rough,metal,glow in [
            ('Complexion',.625,0,0),('Fibre',.635,.025,0),('Cornea',.57,0,0),('Gilding',.32,.68,0),('Witchlight',.29,0,1.43)
        ]:
            label = 'Veil · '+material
            m = bpy.data.materials.get(label)
            if m is None:
                m = bpy.data.materials.new(label)
                m.use_nodes = True
                nodes=m.node_tree.nodes
                shader=nodes.get('Principled BSDF')
                color=nodes.new("ShaderNodeVertexColor")
                color.layer_name='COLOR_0'
                color.location=(-510,100)
                m.node_tree.links.new(color.outputs['Color'],shader.inputs['Base Color'])
                shader.inputs['Roughness'].default_value=rough
                shader.inputs['Metallic'].default_value=metal
                if material=='Cornea':
                    shader.inputs['IOR'].default_value=1.32
                if glow:
                    shader.inputs['Emission Color'].default_value=(.24,.82,1.,1.)
                    shader.inputs['Emission Strength'].default_value=glow
            mesh.materials.append(m)
        colors = mesh.color_attributes.new(name="COLOR_0", type='FLOAT_COLOR', domain='POINT')
        colors.data.foreach_set("color",self.c)
        mesh.polygons.foreach_set('material_index',self.groups)
        for f in mesh.polygons:
            f.use_smooth=True
        ob=bpy.data.objects.new(name,mesh)
        bpy.context.scene.collection.objects.link(ob)


# Cranial cross sections at chin, jaw, cheek, socket, temple and crown.
# Z, radius, max front, max rear
SKULL = [
    (0, 3, 70, 67), (3, 21, 86, 47), (10, 36, 90, 20),
    (20, 49, 90, -8), (31, 59, 88, -22), (42, 64, 90, -31),
    (56, 68, 91, -49), (72, 72, 88, -67), (93, 79, 87, -87),
    (110, 80, 85, -102), (119, 78, 85, -107), (135, 77, 93, -111),
    (150, 79, 93, -110), (168, 80, 91, -103), (185, 77, 87, -95),
    (205, 70, 73, -80), (223, 54, 53, -61), (236, 30, 25, -35),
    (240, 2, -2, -5)
]


class Portrait(Sculpt):
    def __init__(self,hero):
        super().__init__()
        self.arch=hero=='woodland_archer'
        self.rogue=hero=='shadow_assassin'
        self.knight=hero=='blood_knight'
        self.priest=hero=='crimson_cleric'
        self.skin=SKIN[hero]
        self.hair= (.261,.062,.015) if self.arch else (.314,.315,.311) if self.priest else (.018,.012,.014)
        self.rng=Random(72)
        self.cache={}

    def profile(self,z):
        if z not in self.cache:
            i=next((k for k in range(len(SKULL)-1) if SKULL[k+1][0]>=z),len(SKULL)-2)
            f=clamp((z-SKULL[i][0])/(SKULL[i+1][0]-SKULL[i][0]))
            _,r,d,b=spline(SKULL,(i+f)/(len(SKULL)-1))
            if self.arch or self.rogue:
                r*=1-(.205 if self.arch else .13)*bell(z-35,39)-.025
                d-=6*bell(z-21,50)
            if self.priest:
                r*=1.015+.086*bell(z-64,45)
                d+=3*bell(z-44,34)
            self.cache[z]=r,d,b
        return self.cache[z]

    def depth(self,x,z):
        r,d,b=self.profile(z)
        x=abs(x)
        mid=(d+b)/2
        n=2.06+.48*bell(z-124,65)
        # Cheekbone, lower orbital rim, brow, glabella, hollows below zygoma.
        base=mid+(d-mid)*max(0.,1-(x/r)**n)**(1/n)
        q=(7*bell(x-46,21)*bell(z-95,17)
            - (6 if self.arch else 9)*bell(x-33,20)*bell(z-117,12)
            + (3 if self.arch else 6)*bell(x-31,25)*bell(z-134-.15*x,7)
            - (1 if self.arch else 5)*bell(x-48,15)*bell(z-63,19)
            + 3*bell(x-9,15)*bell(z-50,18)
            - 2*bell(x-26,10)*bell(z-43,12))
        # Bridge, rounded tip, wings, columella and philtrum.
        nasal=(15*bell(z-101,33)*bell(x,11.44 if self.priest else 9.5)
               + 17*bell(z-82,10)*bell(x,13.2 if self.priest else 11)
               + 10*bell(z-78,7)*bell(x-(14.5 if self.priest else 11),6 if self.priest else 5)
               + 5*bell(z-74,5)*bell(x,4)
               + 1.6*bell(z-63,9)*bell(x-4,2.5))
        q+=2*bell(x-34,16)*bell(z-77,22) if self.arch else 0
        return base+(q+nasal*(.75 if self.arch else .91 if self.priest else 1.04))*clamp((r-x)*.12)

    def pigment(self,x,z):
        x=abs(x)
        skin=self.skin
        cheek=bell(x-45,24)*bell(z-93,17)+bell(x,16)*bell(z-81,10)
        color=mix(skin,tone((.92,.17,.08),self.skin[0]*1.35),cheek*(.5 if self.arch else .28))
        cavity=bell(x-33,21)*bell(z-119,15)
        color=mix(color,(.035,.007,.012),cavity*(.92 if self.rogue else .77))
        if self.knight or self.priest:
            jaw=clamp((31 + .56*x+25*bell(x-68,13)-z)/15)
            stache=bell(x-12,11)*bell(z-60+.22*x,5)
            color=mix(color,tone(self.hair,.59),clamp(jaw+stache)*(.59 if self.knight else 1))
        return color

    def sculpt(self):
        def cross(u,v):
            z=spline(SKULL,v)[0]
            r,d,b=self.profile(z)
            a=tau*(u-.5)
            x=r*sin(a)
            if cos(a) >= -1.e-6:
                return (x,self.depth(x,z),z), self.pigment(x,z)
            return (x,(d+b)/2+cos(a)*(d-b)/2,z),tone(self.skin,.78)
        self.grid(cross,136,99,wrap=True)
        for s in (-1,1):
            self.eye(s)
            self.dot((s*79,2,97),(12,16,30),self.skin,n=14)
            self.dot((s*85,12,100),(6.1,8.5,20),tone(self.skin,.54),n=10)
            self.wire([(s*x,y,z) for x,y,z in [(76,15,113),(85,15,125),(91,7,118),(89,5,92),(82,5,77)]],3.7,self.skin,0)
            if self.arch or self.priest:
                self.dot((s*85,11,76),(3.8,3.8,4.2),GOLD,3)
                if self.arch:
                    self.wire([(s*85,10,75),(s*92,10,63),(s*86,10,55),(s*80,10,63),(s*85,10,75)],1.35,GOLD,3)
            # Nostrils taper over the alar wings.
            naris=[(5,73.6,.18),(8,76,1.3),(11,76.4,1.75),(14,75.1,.1)]
            if self.priest:
                naris=[(x*1.24,z,r*1.16) for x,z,r in naris]
            self.lock([(s*x,self.depth(x,z)+.45,z,r,r*.75) for x,z,r in naris],tone(self.skin,.13), mat=0)
        self.lips()
        if self.arch:
            for i in range(90):
                x=self.rng.uniform(-58,58)
                z=self.rng.gauss(95+.09*abs(x),4.6)
                r=self.rng.uniform(.25,1.12)
                if abs(x)<15: r*=.7
                self.dot((x,self.depth(x,z)+.12,z),(r,.43,r*.84),tone(self.skin,self.rng.uniform(.31,.67)),n=6)
        if self.knight:
            for i in range(390):
                z=self.rng.uniform(8,67)
                x=self.rng.uniform(-65,65)
                if abs(x)+3>self.profile(z)[0] or z>24+.5*abs(x)+18*bell(abs(x)-65,9):
                    continue
                self.dot((x,self.depth(x,z)+.18,z),(.36,.34,.82),tone(self.hair,2.5),n=4)
            scar=[(49,151,.1),(46,140,1.3),(41,129,.75),(39,124,.12)]
            for path in [scar, [(36,111,.25),(34,103,.94),(30,85,.2)]]:
                self.lock([(-x,self.depth(x,z)+.45,z,r,r*.7) for x,z,r in path],(.49,.15,.111),mat=0)

    def eye(self,s):
        half=17.5 if self.arch else 15.9
        center=33 if self.arch else 34.6 if self.priest else 32.8
        def eye_pos(t,k):
            x=center + half*t
            arch=clamp(1-t*t)**.75
            z=115.8+(3.2 if self.rogue else 1.3)*t
            z+=arch*((11 if self.arch else 8.6)*k-(4.1 if self.arch else 3.55))
            return x,z
        def eye_surface(x,z):
            return self.depth(x,z)+1.2+4.4*max(0.,1-((x-center)/half)**2-((z-116)/12)**2)
        def globe(u,v):
            x,z=eye_pos(2*u-1,v)
            c=tone((.79,.716,.602),(.455 if self.arch else .354)-.23*v**2)
            if self.rogue: c=(.043,.161,.193)
            return (s*x,eye_surface(x,z),z),c
        self.grid(globe,24,7,2,flip=s<0)
        iris=(.021,.151,.09) if self.arch else (.137,.048,.009) if not self.rogue else (.47,.94,.98)
        iris_r=7.9 if self.arch else 7.42
        def disc(u,v):
            x=center-.68+cos(u*tau)*v*iris_r
            lo=eye_pos((x-center)/half,0)[1]
            hi=eye_pos((x-center)/half,1)[1]
            z=min(hi,max(lo,116.5+sin(u*tau)*v*iris_r))
            c=DARK if v<.52 or v>.84 else tone(iris,1.06-.79*sin(u*tau))
            return (s*x,eye_surface(x,z)+.41,z),c
        self.grid(disc,22,10,4 if self.rogue else 2,flip=s>0,wrap=True)
        for upper in [True,False]:
            def lid(u,v):
                t=2*u-1
                x,z=eye_pos(t,1. if upper else 0.)
                loft=clamp(1-t*t)**.5
                z+=(1 if upper else -1)*loft*v*(8 if upper else 6)
                d=self.depth(x,z)
                y=d+(eye_surface(x,z)-d+1.6)*(1-v**1.25) - .38*v
                return (s*x,y,z),tone(self.skin,(.27 if upper else .52)+.1*v)
            self.grid(lid,24,5,flip=(s<0)==upper)
            points=[]
            for j in range(13):
                t=j/6-1
                x,z=eye_pos(t,1. if upper else 0.)
                r=(1-t*t)*(1.12 if upper else .33)+.45
                if upper and self.arch: r*=1.52
                points.append((s*x,eye_surface(x,z)+1.47,z,r,r*.74))
            self.lock(points,DARK if upper else tone(self.skin,.16),ns=6,step=2)
        x=center-.68-2*s
        self.dot((s*x,eye_surface(x,118)+.96,118),(.78,.48,.78),(.76,.701,.562),2)
        # Hand-shaped arch, with angled inner edge and a defined temple.
        rise=4 if self.arch or self.priest else -2 if self.rogue else 0
        brow=[(12,133+rise,1.5),(19,133+rise,4.5),(34,136+rise,4.6),(46,138.5,3.8),(55,136,2.9),(62,131,.2)]
        if self.priest: brow=[(x,z,r*1.14) for x,z,r in brow]
        col=tone(self.hair,.69) if self.priest else tone(self.hair,.42 if self.arch else .73)
        self.lock([(s*x,self.depth(x,z)-.1,z,r*(.69 if self.arch else 1),2.1) for x,z,r in brow],col,ns=12,step=5,flutes=5)
        if self.priest:
            for k in range(2):
                self.lock([(s*x,self.depth(x,z)+.14,z,.45,.28) for x,z in [(24,108-2*k),(37,105-4*k),(47,107-3*k),(55,112-2*k)]],tone(self.skin,.53),mat=0)

    def lips(self):
        w=27 if self.priest else 23.5 if self.arch else 26
        def seam(t):
            return 46+.96*cos(t*pi)-.92*bell(t,.21)+(3 if self.arch else .9)*t*t
        shade=(.485,.106,.066) if self.arch else (.144,.056,.04) if self.priest else (.335,.129,.094)
        for upper in (True,False):
            def lip(u,v):
                t=2*u-1
                arch=(1-abs(t)**1.6)
                h=(5+2.6*bell(abs(t)-.29,.21) if upper else -7.5)*arch*(1.22 if self.priest else 1.)
                z=seam(t)+v*h
                d=self.depth(t*w,z)+(3+2.5*sin(v*pi)-3.4*v)*arch
                return (t*w,d,z),tone(shade,.68 if upper else 1.06)
            self.grid(lip,28,5,flip=not upper)
        self.lock([(t*w,self.depth(t*w,seam(t))+3.15*(1-abs(t)**1.6)+.28,seam(t),.95-.73*t*t,.65) for t in (j/8-1 for j in range(17))],tone(shade,.16),ns=6,step=2)

    def coiffure(self):
        def cap(u,v):
            angle=(u-.5)*tau
            c=cos(angle)
            floor=76+97*c if c>0 else 76+40*c
            floor+=8*bell(abs(angle)-.38,.29)
            z=floor+(240-floor)*v
            r,d,b=self.profile(z)
            depth=(d+b)/2+(d-b)/2*c
            if c>=0: depth=self.depth(r*sin(angle),z)
            return ((r+4*(1-v**4))*sin(angle), depth+c*5*(1-v**4),z+6*v),tone(self.hair,.45+.25*v)
        self.grid(cap,64,17,1,wrap=True)
        def strand(pts,n,scale):
            self.lock(pts,tone(self.hair,scale),normal=n,ns=18,step=4,flutes=6)
        for side in (-1,1):
            # Layering at temples and nape is deliberately asymmetric.
            def lock(nodes,normal=(.42,1,.35),boost=1):
                strand([(x*side,y,z,r,d) for x,y,z,r,d in nodes],
                    (side*normal[0],normal[1],normal[2]),self.rng.uniform(.73,1.37)*boost)
            if self.knight:
                for j in range(9):
                    a=.12+j*.208
                    x,y=sin(a),-cos(a)
                    drop=self.rng.uniform(-74,-28)
                    lock([(22*x,32*y,240,8,7),(74*x,87*y,209,26,13),
                        (88*x,117*y,150,25,11),(82*x,108*y-5,98,28,12),
                        (89*x,94*y-6,43,23,14),(76*x,85*y-2,drop+24,15,8),
                        (99*x,85*y-4,drop,.3,.2)],(x,y,.15))
                for j in range(5):
                    a=j/5
                    k=self.rng.uniform(-7,8)
                    lock([(-2,30-66*a,241,10,8),(53,30-76*a,234,30,17),
                        (86,40-96*a,191,28,15),(93,34-114*a,148,23,12),
                        (87,15-115*a,112-20*a+k,20,10),(92+k,-16-106*a,95+k-45*a,.15,.15)],
                        (.83,.5-a,.35),.86)
                for j in range(4):
                    k=j/3
                    y=94-26*k
                    lock([(-2,28+25*k,234,9,10),(25,y-23,245-21*k,21,15),
                        (55,y-12,237-28*k,24,17),(72,y,193-18*k,19,15),
                        (80,y-21,163-13*k,18,14),(95+k*8,y-57,137-22*k,12,8),
                        (109-k*8,y-76,142-42*k+side*7,.4,.6)],(.53,1,.32))
                fall=42 if side>0 else 19
                lock([(0,72,217,5,4),(27,91,215,16,11),(50,99,205,12,11),
                     (55,95,181,9,9),(68,86,159,9,5),(75,64,139-fall*.55,4,4),
                     (62,61,134-fall,.3,.3)],(.27,1,.1),1.12)
                lock([(0,86,209,6,6),(26,99,203,8,7),(39+5*side,99,183,5,4),
                     (36+5*side,101,163,3,2),(42+5*side,101,146+side*7,.1,.1)])
                lock([(-2,67,211,9,6),(13,89,224,12,9),(31,101,213,11,8),
                      (61,90,183,13,9),(77,73,145,9,5),(59,73,102+side*18,.25,.25)])
                lock([(78,45,144,14,9),(81,42,110,14,9),(89,31,76,10,7),(83,23,31,4,4),(88,14,16,.25,.25)],(1,.4,0))
                for j in range(3):
                    lock([(-2,87,201+4*j,2,2),(29,100,199+4*j,6,6),(52,98,189+4*j,5,4),
                      (65,88,162+4*j,4,3),(86,72,124+8*j,.2,.2)],(.6,1,.12),1.2)
            else:
                for j in range(12):
                    a=j/11
                    lock([(3+74*a,87-42*a,174-33*a+11*sin(a*pi),6,4),
                           (5+77*a,101-52*a,193-36*a+8*sin(a*pi),11,9),
                           (8+78*a,84-53*a,218-51*a,15,11),
                           (9+81*a,38-53*a,243-67*a,18,14),
                           (12+69*a,-36-38*a,240-71*a,21,12),
                           (14+41*a,-91-9*a,213-59*a,17,13),
                           (3+12*a,-116+21*a,167-98*a if self.priest else 201-20*a,.1,.3)],(a,.25,1.1-a))
                for j in range(5):
                    a=j/4
                    lock([(80,37-52*a,125-23*a,8,6),(86,1-46*a,156-69*a,18,9),
                        (68,-68,159-77*a,19,14),(39,-102,177-98*a,21,15),
                        (-4,-109+16*a,113-66*a if self.priest else 191,.4,.4)],(1,-.38,.22),.78)
                # Bend temple locks over the widest part of the skull.
                for j in range(6):
                    f=j/5
                    lock([(30+38*f,83-35*f,178-32*f,2,2),(39+35*f,81-38*f,190-28*f,10,7),
                        (58+26*f,62-32*f,213-43*f,13,9),(64+27*f,-6-21*f,219-42*f,17,12),
                        (53+16*f,-81,202-41*f,18,11),
                        (21,-112,166-62*f if self.priest else 190,6,5)],(.61+.28*f,.04,.57-.42*f))
                if self.arch:
                    k=12*side
                    lock([(25,81,197,6,5),(58,81,197,14,9),(71,68,167,10,8),
                        (74,61,133,7,5),(66,65,101+k,5,4),(75,48,69+k,.3,.3)])
                    lock([(20,86,202,4,5),(48,99,180,4,3),(58,91,148,2,2),
                        (53,87,134,.25,.2)])
                else:
                    lock([(77,38,151,15,7),(79,36,102,12,9),(72,32,66,12,7),
                          (66,28,48,5,4)],(1,.32,.12))
                    for j in range(5):
                        k=j/4
                        lock([(9+47*k,-53,216-34*k,12,10),
                              (12+33*k,-100+6*k,188-42*k,18,16),
                              (7+19*k,-123+6*k,145-42*k,16,13),
                              (-3+17*k,-108+9*k,89-32*k,.3,.25)],(.5,-1,.3),.87)
        if self.arch:
            self.ponytail(strand)
        if self.priest:
            self.beard()

    def ponytail(self,strand):
        self.lock([(0,-85,192,27,27),(0,-116,212,37,35),(0,-132,219,33,30)],(.033,.077,.044),ns=22)
        for p in (0,1):
            self.lock([(0,-108-p*15,207+p*7,37,35),(0,-112-p*15,209+p*7,37,35)],GOLD,mat=3,ns=24)
        for j in range(13):
            a=tau*j/13
            x,y=cos(a),sin(a)
            strand([(x*11,-120+y*10,215,13,12),(x*28,-158+y*15,237+17*y,20,18),
                (x*39,-214+29*y,200,26,23),(-23+x*39,-207+36*y,123,24,17),
                (-24+x*30,-173+y*32,55,18,15),(-4+x*26,-184+y*28,0,13,13),
                (-5+x*18,-209+y*16,self.rng.uniform(-85,-19),.4,.4)],(x,y,.04),self.rng.uniform(.7,1.46))

    def beard(self):
        def chin(u,v):
            x,y,z,r = spline([(1,1,-23,92),(23,18,-11,82),(39,31,2,66),(58,45,16,45),(66,41,33,24)],v)
            a=tau*u
            return (x*sin(a),r+y*cos(a),z),tone(self.hair,.51)
        self.grid(chin,24,16,1,wrap=True)
        for s in (-1,1):
            for j in range(6):
                q=j/5
                self.lock([(s*74,26+32*q,117-49*q,2,3),(s*77,27+29*q,80-35*q,11,8),
                      (s*70,37+31*q,44-22*q,13,9),(s*(49-q*3),47+31*q,6-q*9,13,9),
                      (s*21,68+30*q,-15-10*q,.2,.3)],tone(self.hair,.64+.08*j),(.81*s,.48,0),ns=15,flutes=5)
            for j in range(12):
                a=j/11
                x=a*67
                z=29+46*a*a
                y=self.depth(x,z)
                low=-32+67*a*a+self.rng.uniform(-5,5)
                self.lock([(s*x,y-2,z+4,3,3),(s*(x+3),y+2,z-13,11,12),
                        (s*(x-3*a),y+7,low+19,12,12),(s*x*.76,y+4,low,.2,.3)],
                    tone(self.hair,self.rng.uniform(.55,1.01)),(.8*s*a,1-a*.45,0),ns=13,step=4,flutes=5)
            self.lock([(s*2,96,62,3,3),(s*12,98,60,8,6),(s*24,94,53,9,7),
                        (s*32,89,40,8,6),(s*38,74,7,.4,.6)],self.hair,ns=15,step=4,flutes=6)

    def shroud(self):
        cloth=(.029,.026,.067)
        edge=(.22,.19,.28)
        # Cut one side from the volute at the collar up to the apex of the hood.
        sections=[
            (-59,146,153,.91),(-19,118,132,.95),(58,108,133,.99),
            (142,106,131,.78),(178,107,137,.47),(208,100,131,.0),
            (236,84,108,.0),(259,47,63,.0),(266,23,36,0.),(268,.08,.08,.0)]
        def coat(u,v):
            z,rx,ry,rim=spline(sections,v)
            rim=max(0,rim)
            s=1 if u<1 else -1
            u=min(u,2-u)
            fold=cos(17*u+3*v)
            k=1+(.05*fold+.04*sin(8*u-6*v))*(1-v)
            a=rim+u*(pi-rim)
            x=rx*k*sin(a)
            y=ry*k*cos(a)-7+21*(1-u)**8*clamp(7*(.91-v))
            z+=(7*sin(10*u)-20)*clamp((.35-v)*3)+(1-u)**8*11*bell(v-.59,.115)
            return (s*x,y,z),tone(cloth,.72+.26*sin(17*u+3*v)+.14*(1-u))
        self.grid(lambda u,v:coat(u*2,v),80,45,1)
        # A soft brim wraps around the skull below the hood.
        def inner(u,v):
            a=(u-.5)*pi
            z=157+8*sin(a*2)**2+56*v
            return (89*sin(a),101*cos(a)-5-10*v*v,z),tone(cloth,.56+.42*v)
        self.grid(inner,28,8,1)
        self.wire([inner(i/32,0)[0] for i in range(33)],2.3,edge,3,step=1)
        for s in (-1,1):
            for u,rad,c,m in [(0,6.6,(.09,.064,.148),1),(.025,1.9,edge,3),(.043,1,(.414,.31,.215),3)]:
                self.wire([coat(u if s>0 else 2-u,i/54)[0] for i in range(31)],rad,c,m,normal=(s,1,.21),step=1)
            for j in range(5):
                p=[(.044,0),(.086,.023),(.044,.045),(.026,.023),(.044,0)]
                self.wire([coat(u if s>0 else 2-u,v+.344+.04*j)[0] for u,v in p],1.22,edge,3,normal=(s,1,.12),step=2)
        def mask(u,v):
            a=(u-.5)*4.3
            k=cos(a)
            d=v**3*23
            x=89*sin(a)*(.85+.15*v)
            y=(109+d+2.6*sin(v*17-a*2))*k
            z=-27+v*(107+29*max(k,0)**5)-8*cos(a)*sin(v*pi)
            return (x,y,z),tone((.028,.018,.046),.83+.28*sin(v*17-2*a))
        self.grid(mask,42,17,1)
        self.wire([mask(i/32,1)[0] for i in range(33)],1.8,edge,3,step=1)
        for side in (-1,1):
            for h in range(2):
                points=[mask(.5+side*.238*i/20,.61-.081*h+.36*i/20)[0] for i in range(21)]
                self.wire(points,1.35 if h==0 else .7,edge,3,step=1)
        self.dot((0,117,53),(3.1,2.4,6),(.27,.58,.6),3)


def build_head(hero_id):
    model=Portrait(hero_id)
    model.sculpt()
    if model.rogue:
        model.shroud()
    else:
        model.coiffure()
    model.finish('Portrait_'+hero_id)
