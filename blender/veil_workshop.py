"""Blender surface tools for the Bloodveil party. All dimensions in metres.
Cross sections are authored from the sole up. Facing -Y, local left is +X.
"""
import math
from math import sin, cos, pi, tau, sqrt
from collections import defaultdict
import bpy
import numpy as np
from mathutils import Vector

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
SIDES = (('L', 1), ('R', -1))
CLOTH = ['Hero crimson cloth', 'Hero cream wool', 'Hero forest cloth', 'Hero night violet']


def clamp(x):
    return min(1., max(0., x))


def mix(a, b, t):
    return a + (b - a) * t


def rgb(code):
    return tuple(((v / 255. + .055) / 1.055) ** 2.4 for v in bytes.fromhex(code))


def swatch(kind):
    """Tileable, packed albedo. Tumbled grain, hammered steel and herringbone twill."""
    n = 512
    a, b = np.mgrid[:n, :n] / n
    rng = np.random.default_rng(42)
    def noise(nu, nv):
        g = rng.normal(0, 1, (nu, nv))
        x, y = a*nu, b*nv
        i, j = x.astype(int), y.astype(int)
        s, t = x-i, y-j
        s, t = s*s*(3-2*s), t*t*(3-2*t)
        r, k = (i+1) % nu, (j+1) % nv
        return mix(mix(g[i,j], g[r,j], s), mix(g[i,k], g[r,k], s), t)
    grain = noise(9,9)*.34 + noise(28,28)*.25 + noise(62,62)*.21 + noise(137,137)*.18
    if kind == 'twill':
        threads = np.cos(tau*(b*56 + np.abs(np.mod(a*12, 1)-.5)*5))
        v = .85 + grain*.14 + threads*.052 + np.sin(a*tau*109)*.03 + noise(n,n)*.028
    elif kind == 'kid':
        v = .82 + grain*.23 + noise(234,234)*.07 - .12*np.exp(-np.abs(noise(45,51))*10)
    else:
        v = .84 + grain*.16 + noise(268,6)*.055 + noise(n,n)*.025
        v += np.where(noise(184,9)>1.65, .12, 0)
    img = bpy.data.images.new('Atelier_'+kind, width=n, height=n, alpha=False)
    data = np.ones((n,n,4), dtype=np.float32)
    data[:,:,:3] = np.clip(v[:,:,None],.32,1.)**(1/2.2)
    img.pixels.foreach_set(data.ravel())
    img.pack()
    return img


def material(name, color, metal=0, rough=.55, image=None, emit=0.):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb(color), 1)
    mat.metallic, mat.roughness = metal, rough
    mat.use_nodes = True
    tree = mat.node_tree
    bs = tree.nodes.get("Principled BSDF")
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    bs.inputs['Base Color'].default_value = mat.diffuse_color
    if emit:
        bs.inputs['Emission Color'].default_value = mat.diffuse_color
        bs.inputs['Emission Strength'].default_value = emit
    if image:
        tex = tree.nodes.new('ShaderNodeTexImage')
        tex.image, tex.location = image, (-830,230)
        mult = tree.nodes.new('ShaderNodeMix')
        mult.data_type = 'RGBA'
        mult.blend_type = 'MULTIPLY'
        mult.inputs[0].default_value = 1.
        mult.inputs[7].default_value = mat.diffuse_color
        mult.location = (-500,230)
        tree.links.new(tex.outputs['Color'], mult.inputs[6])
        tree.links.new(mult.outputs[2], bs.inputs['Base Color'])
    return mat


def atelier(style):
    w, l, m = map(swatch, ('twill','kid','steel'))
    return {
        'cloth': material(CLOTH[style], ['991c36','efdeb7','1c7966','543d83'][style], 0,.76,w),
        'fold': material('Lining', ['540f26','8c2036','103e3e','281d47'][style],0,.72,w),
        'soft': material('Quilted worsted', ['252132','5a2430','283739','201c32'][style],0,.78,w),
        'hide': material('Grained hide', ['4f302a','743521','764331','383044'][style],.03,.54,l),
        'boot': material('Waxed cordovan', ['2e2126','462927','432822','1a1927'][style],.04,.47,l),
        'iron': material('Burnished plate', ['394358','9c6935','465550','343747'][style],.68,.34,m),
        'blue': material('Blued recesses', ['202537','563323','263435','181b31'][style],.56,.42,m),
        'metal': material('Polished edge', ['c4ae88','efb64f','e2af62','acaed3'][style],.73,.27,m),
        'silk': material('Brocade', ['cf9561','f2bd66','d7b777','b3a5db'][style],.23,.46,w),
        'bright': material('Chased silver', 'dae2eb',.74,.26,m),
        'glass': material('Votive glass', ['fc193e','ffb947','62ffcb','6aeeff'][style],.35,.2,None,1.35),
        'edge': material('Oxide red', ['ce3940','af2834','7ea354','6760aa'][style],.18,.44,l),
        'ink': material('Seam', '141221',.02,.76),
        'neck': material('Neck', ['b88165','7c4c39','d89b78','936b50'][style]),
    }


class Workshop:
    """Accumulate each wearable directly as a multi-material skinned mesh."""
    def __init__(self, style):
        self.style = style
        self.materials = atelier(style)
        self.groups = {}
        self.slot('Base')

    def slot(self, name):
        self.part = self.groups.setdefault(name, ([], [], [], [], []))

    def add(self, mat, bone, verts, faces, uv=None, smooth=True):
        vs, fs, tags, weights, coords = self.part
        offset = len(vs)
        vs.extend(verts)
        for f in faces:
            fs.append(tuple(offset+k for k in f))
            tags.append((mat, smooth))
        if callable(bone):
            weights.extend([bone(p) for p in verts])
        else:
            weights.extend([bone]*len(verts))
        coords.extend(uv if uv is not None else [(p[0]*2.7,p[2]*2.7) for p in verts])

    def assemble(self, arm):
        items = []
        for name,(vs,fs,tags,weights,uv) in self.groups.items():
            if not vs:
                continue
            mesh = bpy.data.meshes.new(name)
            mesh.from_pydata(vs, [], fs)
            obj = bpy.data.objects.new(name, mesh)
            bpy.context.scene.collection.objects.link(obj)
            indices = list(dict.fromkeys(t[0] for t in tags))
            for key in indices:
                mesh.materials.append(self.materials[key])
            for poly, (key, flat) in zip(mesh.polygons, tags):
                poly.material_index = indices.index(key)
                poly.use_smooth = flat
            # Reconstruct the U value across a closed profile's UV seam.
            tex = mesh.uv_layers.new(name='Surface')
            for poly in mesh.polygons:
                loops = poly.loop_indices
                points = [uv[k] for k in poly.vertices]
                seam = min(u for u,v in points)==0.0 and max(u for u,v in points)>.75
                for i,(u,v) in zip(loops,points):
                    tex.data[i].uv = (1 if u==0 and seam else u, v)
            mesh.update()
            by = defaultdict(list)
            for i,link in enumerate(weights):
                if isinstance(link, str):
                    by[link,1].append(i)
                else:
                    for b,w in link.items():
                        if w>0:
                            by[b,round(w,5)].append(i)
            slots = {}
            for (bone, weight), ids in by.items():
                if bone not in slots:
                    slots[bone] = obj.vertex_groups.new(name=bone)
                slots[bone].add(ids, weight, 'REPLACE')
            obj.parent = arm
            obj.modifiers.new('Bind','ARMATURE').object = arm
            items.append(obj)
        return items

    def grid(self, mat, bone, fn, u, v, closed=False, caps=False, flip=False, repeat=1., smooth=True):
        # fn(u, v) returns points, increasing u walks around +Z, v goes up.
        cols = u if closed else u+1
        verts, faces, uv = [], [], []
        for j in range(v+1):
            for i in range(cols):
                verts.append(fn(i/u,j/v))
                uv.append((i/u,repeat*j/v))
        for j in range(v):
            for i in range(u):
                a, b = j*cols+i, j*cols+(i+1)%cols
                faces.append((a,b,b+cols,a+cols))
        if caps:
            faces += [tuple(reversed(range(cols))),tuple(range(cols*v,cols*(v+1)))]
        if flip:
            faces = [f[::-1] for f in faces]
        self.add(mat,bone,verts,faces,uv,smooth)

    def form(self, mat, bone, rows, n=24, detail=None, caps=True, smooth=True):
        """rows (height, half width, depth radius [, center x, center y])."""
        def fn(u,t):
            z,rx,ry,*center = rows[round(t*(len(rows)-1))]
            x,y = center or (0,0)
            a = tau*u
            p = (x+rx*sin(a), y-ry*cos(a),z)
            return detail(p,a,t) if detail else p
        self.grid(mat,bone,fn,n,len(rows)-1,True,caps,repeat=(rows[-1][0]-rows[0][0])*2.4,smooth=smooth)

    def wire(self, mat, bone, path, r, n=6, closed=False, smooth=True):
        """Transport a round section along an open or closed polyline."""
        ps = [Vector(p) for p in path]
        if closed and (ps[0]-ps[-1]).length < .000001:
            ps.pop()
        radii = [r]*len(ps) if isinstance(r,(int,float)) else r
        vs, fs, uv = [],[],[]
        side = None
        dist = 0.
        for j,p in enumerate(ps):
            prev = ps[(j-1)%len(ps)] if j or closed else p
            nex = ps[(j+1)%len(ps)] if j<len(ps)-1 or closed else p
            d = (nex-prev).normalized()
            if side is None:
                side = X if abs(d.x)<.82 else Y
            side = (side-d*d.dot(side)).normalized()
            b = d.cross(side)
            dist += (p-prev).length
            for i in range(n):
                vs.append(p+float(radii[j])*(side*cos(tau*i/n)+b*sin(tau*i/n)))
                uv.append((i/n,dist*2.7))
                if closed or j<len(ps)-1:
                    a, c = n*j+i, n*j+(i+1)%n
                    fs.append((a,c,(c+n)%(n*len(ps)),(a+n)%(n*len(ps))))
        if not closed:
            fs.extend([tuple(reversed(range(n))),tuple(range(len(vs)-n,len(vs)))])
        self.add(mat,bone,vs,fs,uv,smooth)

    def loop(self,mat,bone,x,y,z,rx,ry,r,tilt=0,depth=0):
        self.wire(mat,bone,[(x+rx*sin(a),y-ry*cos(a),z+sin(a)*tilt+cos(a)*depth)
                             for a in [tau*i/32 for i in range(32)]],r,6,True)

    def gem(self, mat, bone, pos, size, n=6, axis=Y):
        """Faceted rivet, cabochon or seal, facing -axis."""
        x,y,z = size
        c = Vector(pos)
        normal = -Vector(axis).normalized()
        up = Z if abs(normal.z)<.94 else Y
        across = up.cross(normal).normalized()
        up = normal.cross(across)
        rows = [(-.6,.64),(-.12,1),(.2,1),(.8,.59),(1,.11)]
        def pt(u,v):
            d,r = rows[round(v*4)]
            return c+normal*y*d + r*(x*across*cos(tau*u)+z*up*sin(tau*u))
        self.grid(mat,bone,pt,n,4,True,True,smooth=False)

    def band(self, mat, bone, z, rx, ry, h, x=0, y=0, tilt=0, dip=0, rim=None, n=32):
        rows = [(z+h*t,rx+a,ry+a,x,y) for t,a in ((-.5,-.003),(-.45,0),(.45,0),(.5,-.003))]
        self.form(mat,bone,rows,n,lambda p,a,t:(p[0],p[1],p[2]+sin(a)*tilt+cos(a)*dip))
        if rim:
            for s in (-1,1):
                self.loop(rim,bone,x,y,z+s*h*.39,rx+.001,ry+.001,.0017,tilt,dip)
