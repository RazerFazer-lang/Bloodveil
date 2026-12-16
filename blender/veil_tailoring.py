"""Fitted garments, armour and accessories. The four wardrobes use the same joint locations."""
from veil_workshop import *


def blend(a,b,t):
    t = clamp(t)
    return {a:1-t,b:t}


def trunk(p):
    z = p[2]
    return blend('hips','spine',(z-1.024)/.14) if z<1.17 else blend('spine','chest',(z-1.18)/.17)


def seal(w,b,p,r,stone='glass'):
    x,y,z = p
    w.gem('metal',b,p,(r,r*.28,r*1.25),8)
    w.gem('blue',b,(x,y-.21*r,z),(r*.81,.27*r,r),8)
    w.gem(stone,b,(x,y-.45*r,z),(.48*r,.32*r,.82*r),6)
    for s in (-1,1):
        w.gem('bright',b,(x+s*r*.82,y-r*.22,z),(.11*r,.13*r,.14*r))


def crest(w,b,p,size,mat='metal',direction=1):
    """Raised split-wing insignia."""
    x,y,z=p
    for s in (-1,1):
        for j in range(3):
            def pos(t):
                return (x+s*size*(.15+.85*t-j*.14*t),
                        y+size*(.24*t*t-.035),
                        z+size*direction*(.12-.21*j + t*t*.56+t*.14))
            w.wire(mat,b,[pos(i/9) for i in range(10)],
                   [size*a for a in (.013,.045,.059,.067,.067,.061,.047,.03,.021,.005)],6,smooth=False)
    seal(w,b,p,size*.24)


def tunic(w):
    k=w.style
    sx=[1.06,1.0,.875,.965][k]
    d=[1.03,1.,.945,.975][k]
    rows=[(.888,.163,.104),(.945,.187,.126),(1.032,.178,.114),(1.11,.151,.101),
          (1.19,.151,.102),(1.26,.172,.12),(1.32,.194,.134),(1.395,.212,.142),
          (1.452,.216,.127),(1.484,.181,.105),(1.506,.123,.082),(1.52,.068,.064)]
    w.slot('01 Doublet')
    w.form('soft',trunk,[(z,x*sx,y*d) for z,x,y in rows],40)
    scale=.82 if k==2 else 1.
    w.form('neck','neck',[(1.476,.077,.065,0,.009),(1.545,.057*scale,.058*scale,0,.007),(1.616,.059*scale,.061*scale,0,.005),(1.67,.065*scale,.061*scale,0,.008)])
    # Ribbed lining under the chest and an asymmetric, overlapping waist
    w.slot('02 Cuirass')
    for j in range(4):
        z=1.07+j*.048
        rx,ry=(.173-.011*sin(j*1.22))*sx,(.124-.008*sin(j*1.22))*d
        if j==3:
            rx+=.006
            ry+=.008
        w.form('blue' if k in (0,3) else 'hide',trunk,[(z-.009,rx-.01,ry-.008),(z,rx+.002,ry+.002),(z+.012,rx+.002,ry+.002),(z+.07,rx,ry)],
            36,lambda p,a,t:(p[0],p[1],p[2]-.033*max(0,cos(a))**4))
        w.wire('iron' if k!=2 else 'metal',trunk,[(rx*sin(a),-ry*cos(a)-.004,z+.008-.033*max(0,cos(a))**4) for a in np.linspace(-1.5,1.5,29)],.003)
    # Front keel, rolled edges, collar cutout and flared ridges.
    color=['iron','cloth','hide','blue'][k]
    profile=[(1.218,.17,.13),(1.225,.181,.14),(1.257,.19,.144),(1.315,.208,.158),
             (1.381,.222,.166),(1.429,.222,.152),(1.457,.21,.139),(1.493,.158,.104),(1.52,.098,.08)]
    def plate(a,t,offset=0):
        index=min(len(profile)-2,int(t*(len(profile)-1)))
        r=t*(len(profile)-1)-index
        z,x,y=[mix(a1,a2,r) for a1,a2 in zip(profile[index],profile[index+1])]
        front=max(0,cos(a))
        keel=front**15*.016*(1-t) if k in (0,3) else front**5*.01
        return (sin(a)*(x*sx+offset),-cos(a)*(y*d+offset)-keel,
                z-(.085*(1-t)**3+.023*t**3)*front**5)
    w.grid(color,'chest',lambda u,v:plate(u*tau,v),48,16,True,True)
    for t,mat,r in [(.03,'metal',.004),(.082,'blue',.003),(.92,'metal',.003)]:
        w.wire(mat,'chest',[plate(a,t,.002) for a in np.linspace(-pi,pi,51)],r,6,True)
    for s in (-1,1):
        for i in range(2):
            path=[plate(s*(.055+i*.12+t*t*(1.15-i*.12)),.09+t*.72,.003) for t in np.linspace(0,1,24)]
            w.wire('metal' if i==0 else 'blue','chest',path,.0032 if i==0 else .002)
        for t in (.26,.42,.58,.74):
            p=plate(s*(.055+((t-.09)/.72)**2*1.15),t,.005)
            w.gem('metal','chest',p,(.004,.004,.004))
    if k==0:
        crest(w,'chest',(0,-.181,1.345),.102)
        w.wire('metal','chest',[plate(0,t,.003) for t in np.linspace(.035,.925,20)],.0026)
    if k in (1,3):
        for s in (-1,1):
            # embroidered stole
            def strip(u,v):
                return plate(s*(.28+u*.36+.13*v),v,.012)
            w.grid('fold' if k==1 else 'cloth','chest',strip,6,20,flip=s<0)
            for u in (.08,.92):
                w.wire('silk','chest',[strip(u,v) for v in np.linspace(.01,.99,20)],.0026)
            for v in (.23,.43,.63):
                w.gem('metal','chest',strip(.5,v),(.009,.005,.018),4)
        crest(w,'chest',(0,-.18,1.365),.079,'metal',-1 if k==3 else 1)
    if k==2:
        for i in range(7):
            a=plate(-.172,.2+i*.073,.009)
            b=plate(.172,.2+i*.073,.009)
            w.gem('metal','chest',a,(.006,.004,.006))
            w.gem('metal','chest',b,(.006,.004,.006))
            if i:
                for p,q in ((a,last[1]),(b,last[0])):
                    w.wire('silk','chest',[p,Vector(p).lerp(Vector(q),.5)-Y*.007,q],.0023)
            last=(a,b)
    # Slung baldric contoured to the chest
    if k!=1:
        def strap(u,v):
            return plate(-1.09+v*1.98+.27*u,.05+.85*v,.018)
        w.grid('boot' if k!=2 else 'hide','chest',strap,6,32)
        for u in (.09,.91):
            w.wire('hide' if k==0 else 'silk','chest',[strap(u,v) for v in np.linspace(.02,.99,34)],.0019)
        for t in (.645,.712):
            w.wire('metal','chest',[strap(u,t) for u in np.linspace(-.08,1.07,8)],.005)

    w.slot('03 Belt and purse')
    w.band('hide','hips',1.045,.195*sx,.144,.082,rim='metal',dip=-.016)
    w.band('boot','hips',1.0,.203*sx,.147,.045,tilt=-.042,dip=-.034,rim='hide')
    seal(w,'hips',(0,-.151,1.027),.043)
    for s in (-1,1):
        for i in range(4):
            a=s*(.38+i*.24)
            x,y,z=.196*sx*sin(a),-.146*cos(a),1.04-.016*cos(a)
            if i in (0,3):
                w.wire('boot','hips',[(x,y,z-.044),(x*1.034,y*1.034,z),(x,y,z+.046)],.011,8)
            w.gem('metal','hips',(x*1.06,y*1.06,z),(.005,.005,.006))
    x=.181*sx
    w.form('boot','hips',[(.865,.046,.023,x,-.059),(.881,.057,.036,x,-.06),(.957,.055,.039,x,-.06),(.988,.045,.023,x,-.06)],12)
    w.band('hide','hips',.951,.059,.041,.046,x,-.06,rim='metal')
    w.gem('metal','hips',(x,-.104,.934),(.012,.006,.013),8)
    for i in range(12):
        t=i/11
        w.gem('metal','hips',(-.045-.144*t,-.159+.069*t*t,.99-.05*sin(pi*t)-.024*t),(.007,.005,.007),6)


def leggings(w, side,s):
    k=w.style
    foot,shin,thigh='foot.'+side,'shin.'+side,'thigh.'+side
    x=.11*s
    w.slot('04 Breeches')
    def leg(p):
        return blend(shin,thigh,(p[2]-.483)/.1) if p[2]<.8 else blend(thigh,'hips',(p[2]-.89)/.111)
    def shifts(p,a,t):
        x,y,z=p
        off=.0027*sin(7*a+4*t)*sin(pi*t)**2
        return (x+off*sin(a),y-off*cos(a),z+.009*sin(2*a+6*t)*sin(pi*t))
    width=[1,.94,.892,.93][k]
    w.form('soft',leg,[(z,rx*width,ry*width,x if z<.813 else x*.86,y) for z,rx,ry,y in [
        (.235,.048,.045,.017),(.368,.063,.071,.008),(.469,.057,.065,-.006),(.493,.06,.067,-.007),(.532,.065,.073,-.015),
        (.57,.063,.068,-.01),(.603,.074,.076,-.008),(.623,.068,.071,-.004),(.652,.076,.084,-.001),
        (.733,.086,.093,.003),(.838,.097,.107,.005),(.922,.103,.119,.008),(.963,.097,.113,.01),(1.01,.087,.09,.01)]],24,shifts)
    w.slot('05 Boots')
    # Continuous heel, instep, toe box, welt and sole.
    profile=[(-.182,.025,.054),(-.172,.049,.069),(-.134,.063,.082),(-.087,.06,.098),(-.039,.054,.14),
             (.003,.055,.177),(.046,.052,.157),(.079,.048,.104),(.09,.036,.079)]
    def shoe(u,v):
        y,r,h=profile[round(v*(len(profile)-1))]
        a=tau*u
        return (x+.024*s*max(0,-y/.18)+r*sin(a),y,.023+(h-.023)*(1+cos(a))**.81/1.76)
    w.grid('boot',foot,shoe,20,len(profile)-1,True,True)
    def sole(u,v):
        y,r,h=profile[round(v*(len(profile)-1))]
        a=tau*u
        return (x+.024*s*max(0,-y/.18)+(r+.003)*sin(a),y,.018+.017*cos(a))
    w.grid('ink',foot,sole,16,len(profile)-1,True,True)
    for sign in (-1,1):
        w.wire('hide',foot,[(x+.024*s*max(0,-y/.18)+sign*r,y,.031) for y,r,h in profile],.004)
    for j in (1,2,3):
        y,r,h=profile[j]
        w.wire('iron' if k==0 else 'hide',foot,[shoe(u,j/8) for u in np.linspace(-.236,.236,15)],.005)
    w.form('boot',shin,[(z,r,r*1.1,x,y) for z,r,y in [(.067,.051,.02),(.12,.059,.015),(.152,.054,.012),(.17,.061,.008),(.191,.054,.009),(.275,.068,.01),(.357,.074,.006),(.431,.067,-.002),(.483,.069,-.01)]])
    for j,(z,r,y) in enumerate(((.153,.063,.011),(.227,.067,.012),(.389,.076,.001),(.463,.077,-.007))):
        w.band('hide',shin,z,r,r*1.08,.025 if j<3 else .05,x,y,dip=.007*(-1)**j,rim='metal' if j==3 else None)
        w.gem('metal',shin,(x+s*r*.87,y-r*.56,z),(.009,.007,.011))
    w.slot('05 Greaves')
    # Faceted greaves with a swept point over the knee
    if k in (0,3,2):
        def front(u,v):
            a=(u-.5)*2.12
            mid=1-abs(u*2-1)
            r=.058+.017*sin(pi*v*.83)
            return (x+sin(a)*r*1.055, .019-.029*v-cos(a)*(r*1.21+.014*mid**3),
                    .171+.294*v+(.048*v**4-.039*(1-v)**3)*mid)
        w.grid('iron' if k!=2 else 'hide',shin,front,12,9)
        for v in (0,1):
            w.wire('metal',shin,[front(i/18,v) for i in range(19)],.003)
        for u in (.02,.5,.98):
            w.wire('metal' if u==.5 else 'blue',shin,[front(u,i/14) for i in range(15)],.003)
    if k in (0,3):
        # Articulated poleyn
        for off in (0,.026):
            w.gem('blue' if not off else 'iron',shin,(x,-.062-off*.4,.51+off),(.079,.052,.094),8)
        w.wire('metal',shin,[(x-.065,-.092,.543),(x,-.11,.618),(x+.065,-.092,.543)],.004)
        w.gem('metal',shin,(x,-.122,.536),(.008,.006,.036),4)
    if k==2:
        w.band('hide',thigh,.689,.084,.093,.041,x,.001,dip=-.017,rim='metal')

def arms(w,side,s):
    k=w.style
    upper,fore,hand='upper_arm.'+side,'forearm.'+side,'hand.'+side
    def arm(p):
        z=p[2]
        if z>1.343:
            return blend(upper,'shoulder.'+side,(z-1.383)/.145)
        return blend(fore,upper,(z-1.097)/.134) if z>1.02 else blend(hand,fore,(z-.88)/.066)
    def center(z):
        f=clamp((1.455-z)/.30)
        g=clamp((1.155-z)/.256)
        return (.218*s+(.06*f+.039*g)*s,.008*f-.045*g)
    def sleeve(p,a,t):
        x,y,z=p
        return (x,y,z+.012*sin(2*a+13*t)*sin(pi*t)**2)
    w.slot('06 Sleeves')
    size=[1.05,1.05,.86,.92][k]
    w.form('cloth' if k==1 else 'soft',arm,
        [(z,size*r,size*r*1.1,*center(z)) for z,r in [(.865,.038),(.924,.042),(1.,.049),(1.091,.058),
        (1.135,.052),(1.16,.061),(1.175,.056),(1.196,.062),(1.226,.06),(1.259,.067),(1.304,.073),
        (1.377,.075),(1.44,.079),(1.47,.07),(1.494,.052),(1.503,.026)]],24,sleeve)
    w.band('hide',upper,1.254,.075*size,.081*size,.034,*center(1.254),tilt=-s*.012,rim='metal')
    if k==1:
        w.form('cloth',upper,[(z,r,r*1.06,*center(z)) for z,r in [(1.123,.091),(1.14,.097),(1.22,.093),(1.325,.085),(1.396,.096),(1.441,.072)]],
                    32, lambda p,a,t:(p[0]+sin(a)*cos(a*9)*.005,p[1]-cos(a)*cos(a*9)*.005,p[2]-.033*(1-t)*sin(a)*s))
        w.band('fold',upper,1.145,.103,.106,.048,*center(1.145),tilt=-s*.032,rim='metal')
    w.slot('07 Bracers')
    w.form('iron' if k in (0,3) else 'hide',fore,
        [(z,r,r*1.07,*center(z)) for z,r in [(.902,.046),(.92,.049),(.951,.045),(1.017,.054),(1.089,.066),(1.123,.069),(1.139,.066)]],
        24,lambda p,a,t:(p[0],p[1],p[2]+t**4*.037*s*sin(a)))
    for i,(z,r) in enumerate(((.926,.053),(1.03,.061),(1.102,.073))):
        w.band('hide' if k!=1 else 'fold',fore,z,r,1.08*r,.026 if i!=1 else .018,*center(z),tilt=.012*s,rim='metal' if i!=1 else None)
        cx,cy=center(z)
        w.gem('metal',fore,(cx+r*s*.65,cy-r*.84,z+.006),(.009,.007,.01))
    def guard(u,v):
        z=.917+.206*v+(.048*v**3-.032*(1-v)**3)*(1-abs(u*2-1))
        x,y=center(z)
        a=(u-.5)*1.84+.99
        r=.056+v*.023+.007*(1-abs(u*2-1))
        return (x+s*sin(a)*r,y-cos(a)*r,z)
    w.grid('blue' if k!=1 else 'metal',fore,guard,10,7,flip=s<0)
    for u in (0,.5,1):
        w.wire('metal' if k!=1 else 'bright',fore,[guard(u,t) for t in np.linspace(0,1,11)],.0026)
    for v in (0,1):
        w.wire('metal',fore,[guard(t,v) for t in np.linspace(0,1,11)],.0033)
    # Gauntlet, thumb and four individually curled fingers.
    w.slot('08 Gloves')
    w.form('boot',hand,[(z,r,d,x*s,y) for z,r,d,x,y in [
        (.776,.021,.027,.33,-.046),(.792,.033,.039,.329,-.045),(.828,.038,.045,.328,-.042),
        (.863,.04,.043,.322,-.047),(.892,.036,.035,.317,-.038),(.925,.035,.036,.315,-.033)]],16)
    for j in range(4):
        z=.856-.021*j
        x=(.318+.003*j)*s
        w.wire('boot',hand,[(x+.021*s,-.053,z+.004),(x+.026*s,-.081,z),(x+.016*s,-.094,z-.003),
            (x-.012*s,-.096,z-.004),(x-.027*s,-.073,z-.002),(x-.022*s,-.057,z+.001)],
            [.013,.014,.013,.012,.011,.008],9)
        w.gem('iron' if k!=1 else 'hide',hand,(x+.017*s,-.093,z),(.014,.007,.009),8)
    w.wire('hide',hand,[(.299*s,-.04,.868),(.286*s,-.07,.862),(.286*s,-.09,.842),(.299*s,-.097,.828)],
           [.016,.017,.015,.01],10)
    w.gem('iron' if k in (0,3) else 'hide',hand,(.356*s,-.048,.852),(.036,.012,.044),8,axis=(-s,0,0))


def pauldrons(w,side,s):
    k=w.style
    b='upper_arm.'+side
    w.slot('09 Mantle '+side)
    size=([1.13,.91,1.02,.92] if s==1 else [.91,1.02,.72,1.03])[k]
    # Scalloped lames with raised borders. Sections flare away from the deltoid.
    for j in reversed(range([3,1,2,3][k])):
        bone='shoulder.'+side if j==0 else b
        def cap(u,v):
            angle=tau*u
            rad=(1-.77*v**2.5) if j==0 else (1-.19*v)
            mid=.229+.018*j
            rx=(.121-.013*j)*size
            ry=(.151-.012*j)*size
            x=mid-.023*v+rx*rad*sin(angle)
            y=-ry*rad*cos(angle)
            z=1.415-j*.046+(.12 if not j else .082)*v*size
            z-=sin(angle)*(.043+.012*j)*(1-v)
            z+=.02*cos(2*angle)*(1-v)**2
            return (s*x,y,z)
        mat=['iron','cloth','fold','iron'][k] if not j%2 else 'blue'
        w.grid(mat,bone,cap,36,9,True,True,flip=s<0)
        for t,mat,r in [(.012,'blue',.007),(.049,'metal',.004),(.149,'metal' if not j else 'iron',.0018)]:
            w.wire(mat,bone,[cap(i/36,t) for i in range(36)],r,7,True)
        for i in range(7):
            p=cap((i-1)/18,.114)
            w.gem('metal',bone,p,(.004,.005,.004),8)
        if not j:
            for a in (.06,.26,.45):
                w.wire('metal',bone,[cap(a,t) for t in np.linspace(.21,1,12)],.0023)
            x,y,z=cap(.029,.36)
            seal(w,bone,(x,y-.003,z),.023)
    if k in (2,3):
        # Distinct overlapping leaf and raven-feather silhouettes
        for j in range(2):
            for i in range(9):
                a=(i/8-.5)*2.72
                h=.081+.03*sin(i*.82)+j*.021
                c=Vector((s*(.23+.082*cos(a)),.104*sin(a),1.461+j*.036))
                d=Vector((s*cos(a),sin(a),0))
                per=Vector((-s*sin(a),cos(a),0))
                def feather(u,t):
                    return c+d*(.026+.041*t+.025*sin(t*pi)+.013*j)+per*((u-.5)*.064*(.62+.51*sin(pi*t)-.56*t*t))+Z*(.01*sin(pi*u)-h*t+.015*sin(pi*t))
                w.grid(['cloth','fold','edge'][(i+j*2)%3] if k==2 else ['blue','iron','fold'][(i+j*2)%3],b,feather,4,6,flip=s>0)
                w.wire('silk' if k==2 else 'metal',b,[feather(.5,t) for t in np.linspace(.19,.97,7)],.00125)


def mantle(w):
    k=w.style
    w.slot('10 Gorget')
    # Stand collar. An open front, with an embroidered fold cresting at the back.
    def collar(u,t):
        a=(u-.5)*5.97+pi
        r=.135-.034*sin(t*2.7)+.008*t
        return (r*sin(a),-.921*r*cos(a)+.002,1.465+.135*t-.039*cos(a)*t)
    w.grid('fold','chest',collar,42,9)
    for t in (.85,1.):
        w.wire('metal' if t==1 else 'silk','chest',[collar(u,t) for u in np.linspace(0,1,44)],.003)
    for i in range(4):
        rx=[.235,.243,.254,.212][k]-.028*i
        ry=[.146,.167,.174,.159][k]-.018*i
        z=1.458+.028*i
        def pleat(a,t):
            f=sin(5*a+2*t+i)*.006
            return ((rx+f-.031*t)*sin(a),-(ry+f-.016*t)*cos(a),
                    z+.05*t-(.028 if k!=2 else .051)*max(0,cos(a))**4+(.035 if k in (0,2) else .009)*sin(a)+.006*sin(4*a+t))
        w.grid('cloth' if k!=1 or i<2 else 'fold','chest',lambda u,t:pleat(u*tau,t),48,6,True)
        w.wire('silk' if i in (0,3) else 'fold','chest',[pleat(a,0) for a in np.linspace(0,tau,49)],.0035,6,True)
    if k in (0,2):
        seal(w,'chest',(-.123,-.143,1.443 if k==0 else 1.427),.036)
    if k==1:
        # Chain of hammered holy discs
        for i in range(19):
            a=1.08*(i/9-1)
            w.gem('metal','chest',(.221*sin(a),-.185*cos(a),1.422+.053*abs(a)),(.012,.008,.014),8)
    if k==3:
        for i in range(2):
            w.band('fold','neck',1.538+.026*i,.107,.101,.054,tilt=(-1)**i*.025,dip=-.011,rim='cloth')


def trains(w):
    k=w.style
    w.slot('11 Cloak')
    def back(p):
        z=p[2]
        if z>1.26: return blend('drape.01','chest',(z-1.28)/.18)
        if z>.845: return blend('drape.02','drape.01',(z-.865)/.325)
        return blend('drape.03','drape.02',(z-.44)/.36)
    def cape(u,v):
        t=1-v
        a=2*u-1
        z=1.496-[1.222,1.289,.74,.995][k]*t
        z+=t**4*(.088*a*a+.036*sin(5*pi*u+.2)+(.11 if k in (2,3) else .049)*a)
        width=.206+([.181,.123,.114,.135][k])*t
        x=a*width+([.07,0,-.074,.12][k])*t*t
        y=.136+.317*t+.07*sin(pi*t)-(.097+.022*t)*a*a
        y+=(.012+.022*t)*sin(a*16+t*1.2)+.007*cos(a*31-t*.9)
        y+=.024*(1-t)**12
        if k==2:
            y-=.084*sin(t*pi/2)
        return x,y,z
    w.grid('cloth' if k!=3 else 'fold',back,cape,64,28,flip=True,repeat=2.1)
    w.form('cloth','chest',[(1.414,.198,.101,0,.079),(1.423,.211,.106,0,.078),(1.455,.216,.104,0,.073),(1.494,.153,.094,0,.066)])
    w.wire('silk','chest',[(.207*sin(a),.079+.107*cos(a),1.424) for a in np.linspace(-1.42,1.42,31)],.003)
    for u in (.017,.038,.962,.983):
        w.wire('silk',back,[cape(u,v) for v in np.linspace(.017,.987,36)],.0028)
    for v in (.015,.058):
        w.wire('silk',back,[cape(u,v) for u in np.linspace(.012,.988,75)],.0035)
    for i in range(20):
        w.wire('silk',back,[cape(.038+.924*(i+t)/20,.037+.018*sin(t*tau)) for t in np.linspace(0,1,9)],.0017)
    for s in (-1,1):
        for j in (0,1):
            w.wire('silk',back,[cape(.5+s*(.014+.162*(sin(t*pi))**1.8+j*.034*sin(pi*t)),.528+.35*t) for t in np.linspace(0,1,30)],.0046)
    w.wire('silk',back,[cape(.5,.46+t*.43) for t in np.linspace(0,1,18)],.006)
    # Split, thigh-weighted coat tails. Keep the centre open on active classes.
    w.slot('12 Skirts')
    for side,s in SIDES:
        def hemweight(p):
            t=clamp((p[2]-.872)/.137)
            return blend('thigh.'+side,'hips',.23+.77*t)
        for j in (0,1):
            length=([.435,.774,.267,.478] if not j else [.287,.633,.20,.327])[k]
            def flap(u,v):
                t=1-v
                a=(.04 if k==1 else .145)+u*(2.02 if not j else 1.61)+t*.16
                r=.204+.048*t+.012*j
                x=r*sin(a)+t*t*(.076 if k!=1 else .048)
                y=-(.138+.026*t+j*.012)*cos(a)+.012*sin(u*13+t)
                z=1.021-t*length+.024*sin(a*2)
                z+=(.068*cos(u*tau+.7)+.024*sin(u*12)-.045*u)*t**3
                return (x*s,y,z)
            color=['fold','cloth','fold','fold'][k] if j==0 else ['cloth','fold','cloth','blue'][k]
            w.grid(color,hemweight,flap,24,16,flip=s<0)
            for u in (.014,.983):
                w.wire('silk',hemweight,[flap(u,t) for t in np.linspace(.01,.973,21)],.0025)
            for v in (.018,.049):
                w.wire('silk',hemweight,[flap(u,v) for u in np.linspace(.02,.98,36)],.0023)
            for i in range(7):
                w.wire('silk',hemweight,[flap(.077+i*.138+.041*sin(t*tau),.127-.061*cos(t*tau)) for t in np.linspace(0,1,13)],.0016)
        if k==1:
            def stole(u,v):
                t=1-v
                return (s*(.04+u*.098+.063*t*t),-.17-.016*sin(t*5)+.011*cos(u*5),1.017-.67*t-.052*(1-abs(u*2-1))*t**6)
            w.grid('cloth',hemweight,stole,8,16,flip=s<0)
            for u in (.067,.933):
                w.wire('metal',hemweight,[stole(u,t) for t in np.linspace(0,.99,20)],.0028)
            for i in range(4):
                t=.117+i*.211
                w.wire('silk',hemweight,[stole(.5+.32*sin(u),t+.075*cos(u)) for u in np.linspace(0,tau,21)],.0038)
