"""Separate, skinned fantasy props for each role."""
from veil_workshop import *


def nimbus(w,b,center,r,count,sun=False):
    for radius,mat,thickness in [(1,'metal',.0048),(.912,'silk',.002),(.715,'metal',.003)]:
        w.wire(mat,b,[center+radius*r*(X*cos(a)+Z*sin(a)) for a in np.linspace(0,tau,49)],thickness,8,True)
    for i in range(count):
        a=tau*i/count
        d=X*cos(a)+Z*sin(a)
        t=X*sin(a)-Z*cos(a)
        h=1.36 if i%4==0 else (1.22 if i%2==0 else 1.09)
        if sun:
            h+=.17
        w.wire('metal',b,[center+r*v*d for v in (.73,.95,1.055,h)],[.001,.008,.006,.0007],5,smooth=False)
        w.gem('glass' if i%4==0 else 'bright',b,center+.95*r*d-Y*.007,(.0038,.0038,.006),6)
        if sun:
            w.wire('silk',b,[center+r*(.76*d+.07*t),center+r*.57*d,center+r*(.76*d-.07*t)],.0024)


def moon(w,side,s):
    b='hand.'+side
    w.slot('13 Moonthorn')
    palm=Vector((.32*s,-.059,.828))
    w.wire('boot',b,[palm-Z*.12,palm+Z*.12],.016,12)
    for q in (-1,1):
        def branch(t):
            return palm+Vector((.042*s*sin(pi*t),-.119*sin(pi*t)+.196*t*t,.687*q*t))
        ts=np.linspace(.105,1,25)
        w.wire('hide',b,[branch(t) for t in ts],[.012+.014*sin(pi*t)-.008*t for t in ts],10)
        w.wire('metal',b,[branch(t)+Vector((.009*(1-t),-.012-.008*sin(pi*t)+.008*t,0)) for t in ts],.0038)
        w.wire('silk',b,[branch(t) for t in ts[-6:]], [.014,.014,.013,.012,.008,.003])
        for i in range(4):
            t=.132+.101*i
            w.wire('metal',b,[branch(t),branch(t+.061)+Vector((0,-.055,q*.015)),branch(t+.152)], [.008,.013,.002])
            w.gem('glass',b,branch(t+.061)+Vector((0,-.058,q*.015)),(.007,.009,.014))
        w.wire('silk',lambda p:'draw' if abs(p[2]-.828)<.05 else b,[branch(1),palm+Y*.196],.0016)
        w.gem('metal',b,branch(.16),(.029,.033,.036),8)
    w.slot('14 Quiver')
    b='chest'
    c=Vector((-.211,.218,1.487))
    axis=Vector((-.47,-.54,.88)).normalized()
    w.wire('boot',b,[c-axis*.51,c-axis*.45,c], [.046,.057,.085],18)
    for t in (0,-.02,-.145,-.452):
        w.wire('metal',b,[c+axis*(t-.006),c+axis*(t+.006)],.09+t*.063,18)
    for i in range(7):
        a=i*tau/7
        p=c+Vector((.048*sin(a),.048*cos(a),.018*sin(a*3)))
        end=p+axis*(.18+.04*cos(3*a))+Vector((.06*sin(a),.068*cos(a),0))
        w.wire('hide',b,[p-axis*.05,end],.005)
        for q in (-1,1):
            w.wire('edge' if i%2 else 'silk',b,[end-axis*.104,end-axis*.027+X*q*.012,end-X*.002],[.002,.013,.002],4,smooth=False)


def liturgy(w):
    w.slot('13 Vespers')
    b='hand.R'
    p=Vector((-.32,-.059,.828))
    w.wire('hide',b,[p+Z*z for z in (-.935,-.848,-.224,.134,.57,.694)],[.009,.019,.016,.018,.02,.029],14)
    for z in [-.902,-.88,-.171,-.155,.123,.154,.51,.548,.68]:
        w.wire('metal',b,[p+Z*(z-.009),p+Z*(z+.009)],.024,14)
    for k in range(3):
        w.wire('metal',b,[p+Vector((.019*cos(t*9+k*tau/3),.019*sin(t*9+k*tau/3),.145+t*.43)) for t in np.linspace(0,1,30)],.003)
    c=p+Z*.805
    nimbus(w,b,c,.129,16,True)
    w.gem('glass',b,c,(.042,.042,.076),8)
    for s in (-1,1):
        w.wire('metal',b,[p+Vector((s*.092*sin(pi*t),0,.579+t*.293)) for t in np.linspace(0,1,23)],
            [.003+.011*sin(pi*t)**2 for t in np.linspace(0,1,23)])
        w.wire('silk',b,[c+X*.153*s,c+X*.156*s-Z*.125],.002)
        w.gem('glass',b,c+X*.156*s-Z*.133,(.011,.011,.029),6)
    w.slot('14 Aureole')
    nimbus(w,'chest',Vector((0,.149,1.71)),.179,32)
    for s in (-1,1):
        w.wire('metal','chest',[(.095*s,.091,1.487),(.112*s,.151,1.576)],.012)


def talon(w,side,s):
    k=w.style
    b='hand.'+side
    w.slot('13 Oath' if k==0 else '13 Hollow '+side)
    p=Vector((.32*s,-.059,.828))
    d=Vector((-.16,-.95,-.27) if k==0 else (.46*s,-.79,-.415)).normalized()
    axis=Vector((1,0,.32*s))
    n=axis.cross(d).normalized()
    cross=d.cross(n)
    length=.805 if k==0 else .352
    for i in range(-4,5):
        w.wire('hide' if i%2 else 'boot',b,[p+d*(i*.024-.012),p+d*(i*.024+.012)],.018,10)
    w.gem('metal',b,p-d*.128,(.031,.031,.035))
    w.gem('glass',b,p-d*.128-Y*.015,(.017,.017,.024))
    base=p+d*.112
    def shape(t):
        t=float(t)
        return base+length*t*d+(.033*s*t*t if k==3 else 0)*cross
    for q in (-1,1):
        def wing(t):
            t=float(t)
            return base+q*cross*t*(.139 if k==0 else .077)+d*(.046*sin(1.09*t*pi)-.012)
        w.wire('metal',b,[wing(t) for t in np.linspace(0,1,11)],[.023,.022,.018,.014,.012,.009,.01,.01,.012,.009,.002],7,smooth=False)
        w.wire('blue',b,[base,q*.045*cross+base+.032*d,shape(.132)],[.015,.019,.005])
        for j in range(2):
            def facet(u,v):
                width=(.047 if k==0 else .036)*(.83+.19*min(1,v*15)-.31*v-.7*max(0,(v-.774)/.226))
                return shape(v)+q*cross*width*u+n*(1 if j else -1)*(.012*(1-v*.9)*(1-u))
            w.grid('bright' if k==0 else 'iron',b,facet,2,16,flip=(j==0)^(q<0),smooth=False)
            w.wire('bright',b,[facet(1,t) for t in np.linspace(0,1,17)],.0019)
            w.wire('glass',b,[facet(.24,t) for t in np.linspace(.035,.77,17)],.0022)
    w.gem('metal',b,base,(.035,.035,.038),8)
    w.gem('glass',b,base-Y*.029,(.017,.01,.019),6)


def bastion(w):
    w.slot('14 Reliquary')
    b='forearm.L'
    center=Vector((.377,-.022,1.025))
    n=Vector((.955,-.295,0)).normalized()
    across=Z.cross(n)
    def relief(x,z,dist=0.):
        return center+across*float(x)+Z*float(z)+n*float(.048-.89*x*x+dist)
    rim=[(0,.324),(.137,.248),(.202,.273),(.225,.151),(.204,-.031),(.14,-.201),(0,-.367),
         (-.14,-.201),(-.204,-.031),(-.225,.151),(-.202,.273),(-.137,.248)]
    for i,a in enumerate(rim):
        c=rim[(i+1)%len(rim)]
        def panel(u,v):
            return relief(mix(a[0],c[0],u)*v,mix(a[1],c[1],u)*v)
        w.grid('blue' if i%2 else 'iron',b,panel,6,9)
    for scale,mat,r in [(1,'metal',.011),(.963,'ink',.006),(.9,'metal',.003),(.772,'fold',.009)]:
        pts=[]
        for i,(x,z) in enumerate(rim):
            x1,z1=rim[(i+1)%len(rim)]
            pts.extend(relief(mix(x,x1,t)*scale,mix(z,z1,t)*scale,.005) for t in np.arange(6)/6)
            if scale==.9:
                w.gem('bright',b,relief(x*scale,z*scale,.011),(.009,.009,.009),8)
        w.wire(mat,b,pts,r,7,True)
    for s in (-1,1):
        for i in range(4):
            w.wire('metal',b,[relief(x*s,z-i*.045,.015) for x,z in [(.012,.061),(.07,.091),(.121,.15),(.135,.185)]],[.015,.018,.009,.001],6)
    for i,mat in enumerate(('metal','ink','glass')):
        w.gem(mat,b,relief(0,0,.011+i*.015),(.064-i*.015,.021,.153-i*.031),4,axis=-n)


def regalia(w):
    if w.style==0:
        talon(w,'R',-1)
        bastion(w)
    elif w.style==1:
        liturgy(w)
    elif w.style==2:
        moon(w,'L',1)
    else:
        for side,s in SIDES:
            talon(w,side,s)
