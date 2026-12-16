"""Interchangeable meshes. The export names are also Godot's equipment IDs."""
from veil_workshop import *
from veil_tailoring import trunk, seal
from veil_regalia import regalia, nimbus

SIGNATURES = ('knight_sword','seraphic_bell','moonbow','blood_daggers')


def wardrobe(w):
    hero = w.style
    for name,color in [('ember','ff5427'),('ice','63dfff'),('moss','55ef95'),('ether','ac76ff')]:
        w.materials[name] = material('Enamel '+name,color,.28,.27,emit=.88)
    for name,color in [('wool','754331'),('jade','145144'),('ash','8e1424'),('azure','243064')]:
        w.materials[name] = material('Lacquer '+name,color,.36,.33)
    for style,weapon in enumerate(SIGNATURES):
        w.style = style
        regalia(w)
        for key in list(w.groups):
            if key.startswith(('13 ','14 ')):
                w.groups['kit_'+weapon+'__'+key[3:].replace(' ','_')] = w.groups.pop(key)
    for key in list(w.groups):
        if key.startswith('kit_'+SIGNATURES[hero]+'__'):
            w.groups['13 '+key.split('__')[1]] = w.groups.pop(key)
    w.style = hero
    arsenal(w)
    for i,name in enumerate(('wool_mantle','moss_heart','phoenix_mantle')):
        w.slot('gear_'+name)
        jacket(w,i)
    for i,name in enumerate(('hunter_grips','nightstalker_boots')):
        w.slot('gear_'+name)
        boots(w,i)
    crown(w)
    jewels(w)


def arsenal(w):
    b='hand.R'
    p=Vector((-.32,-.059,.828))
    w.slot('kit_crimson_scythe')
    w.wire('blue',b,[p+t*Z for t in (-.58,-.54,.56,.67)],[.005,.023,.019,.036],12)
    for t in (-.54,-.14,.13,.51,.6):
        w.wire('metal',b,[p+t*Z,p+(t+.022)*Z],.028,12)
    def crescent(u,v):
        a=u*2.53-.82
        reach=.32+.45*sin(a)
        return p+Vector((-.65*reach,-.76*reach,.31+(.27+.144*(1-u)**.68*v)*cos(a)))
    for i,mat in enumerate(('bright','ash','blue','metal')):
        limits=(0,.13,.45,.9,1)
        w.grid(mat,b,lambda u,v:crescent(u,mix(limits[i],limits[i+1],v)),36,3)
    for v in (0,1):
        w.wire('metal' if v else 'bright',b,[crescent(t,v) for t in np.linspace(0,1,36)],.005)
    seal(w,b,p+Z*.61-Y*.027,.059,'ember')

    w.slot('kit_frost_crossbow')
    c=p-Y*.18+Z*.087
    w.wire('blue',b,[p-Z*.089,p+Z*.085,c,c-Y*.225],[.016,.036,.053,.013],8)
    for s in (-1,1):
        for j in range(3):
            end=c+Vector((s*(.33-.049*j),.11-j*.06,.035+j*.057))
            w.wire(('bright','azure','ice')[j],b,[c,c+X*s*.16-Y*.076+Z*j*.026,end],
                   [.032,.048-j*.008,.002],5,smooth=False)
        w.wire('ice',b,[c+X*s*.02,c-Y*.27],[.013,.002])
    seal(w,b,c-Y*.065,.054,'ice')

    w.slot('kit_soul_orbitals')
    for s,side in ((1,'L'),(-1,'R')):
        hand='hand.'+side
        center=Vector((s*.32,-.19,.828))
        w.wire('metal',hand,[center+Y*.05,center+Y*.21],.016)
        nimbus(w,hand,center,.131,8)
        for j in range(3):
            a=tau*j/3
            points=[center+(X*cos(a+t)+Z*sin(a+t))*(.12+t*.108) for t in np.linspace(0,.99,12)]
            w.wire('ether',hand,points,[.036*(1-i/12) for i in range(12)],4,smooth=False)

    for name,stone,body in [('hellfire_nova','ember','ash'),('lightning_storm','ice','azure'),
                            ('plague_flask','moss','jade'),('bone_minions','ether','blue')]:
        w.slot('kit_'+name)
        c=p+Z*.32-Y*.056
        w.wire('hide',b,[p-Z*.18,p,p+Z*.13,c-Z*.11],[.012,.02,.023,.055],10)
        for t in (-.14,.124,.159):
            w.wire('metal',b,[p+Z*t,p+Z*(t+.014)],.028,12)
        if name=='plague_flask':
            w.form(body,b,[(c.z+z,r,r,c.x,c.y) for z,r in [(-.13,.052),(-.088,.097),(.024,.108),(.098,.034),(.161,.035)]])
            for z,r in ((-.077,.1),(.025,.109),(.145,.043)):
                w.loop('metal',b,c.x,c.y,c.z+z,r,r,.008)
            seal(w,b,c-Y*.104,.047,stone)
            w.gem(stone,b,c+Z*.18,(.037,.04,.034))
            continue
        w.gem(stone,b,c,(.068,.068,.123),5)
        if name=='bone_minions':
            nimbus(w,b,c,.144,12)
            w.gem('silk',b,c,(.09,.084,.093),8)
            for s in (-1,1):
                w.gem('ink',b,c+X*s*.037-Y*.065,(.029,.026,.032))
                w.gem(stone,b,c+X*s*.037-Y*.09,(.011,.008,.017))
                w.wire('silk',b,[c+X*s*.063,c+X*s*.134+Z*.084,c+X*s*.123+Z*.193],[.04,.025,.001])
        elif name=='hellfire_nova':
            for j in range(9):
                a=tau*j/9
                path=[c+(.045+.078*sin(pi*t))*(X*sin(a+t)+Y*cos(a+t))+Z*(t*.35-.138) for t in np.linspace(0,1,14)]
                w.wire(body if j%2 else stone,b,path,[.026*(1-i/14) for i in range(14)],5)
        else:
            for s in (-1,1):
                path=[c+s*x*X+Z*z for x,z in [(0,-.14),(.156,.032),(.088,.032),(.153,.21)]]
                w.wire('bright',b,path,[.018,.032,.028,.001],4)
                w.wire(stone,b,[pt-Y*.021 for pt in path],.006)


def jacket(w,i):
    sx=(1.06,1,.875,.965)[w.style]
    sy=(1.03,1,.945,.975)[w.style]
    body=('wool','jade','ash')[i]
    stone=('silk','moss','ember')[i]
    rows=[(1.052,.178,.129),(1.15,.168,.119),(1.26,.19,.146),(1.36,.222,.17),
          (1.43,.231,.157),(1.489,.186,.121),(1.52,.11,.09)]
    def surface(a,v):
        j=min(5,int(v*6))
        z,x,y=[mix(l,r,v*6-j) for l,r in zip(rows[j],rows[j+1])]
        return (sx*x*sin(a),-sy*y*cos(a),z-.041*max(0,cos(a))**4)
    w.grid(body,trunk,lambda u,v:surface(tau*u,v),48,24,True,True)
    for v in (.18,.26,.34,.86):
        w.wire('metal' if v in (.34,.86) else 'blue',trunk,[surface(a,v) for a in np.linspace(-1.6,1.6,36)],.005)
    for side,s in SIDES:
        for j in range(3+i):
            points=[surface(s*(.055+t*(.74+.13*j)),.33+.061*j+.17*t) for t in np.linspace(0,1,18)]
            w.wire('metal' if j%2==0 else stone,trunk,points,.004)
        b='shoulder.'+side
        for j in reversed(range(i+1)):
            def shell(u,v):
                a=tau*u
                r=1-.81*v*v if not j else 1-.22*v
                return (s*(.225+.026*j+.127*sin(a)*r-.019*v),-.149*cos(a)*r,
                        1.409-.053*j+.126*v-.063*sin(a)*(1-v)+i*.012*sin(a))
            w.grid(body if not j else 'blue',b,shell,36,10,True,True,flip=s<0)
            for v in (.02,.13):
                w.wire('metal' if v<.1 else stone,b,[shell(t,v) for t in np.linspace(0,1,41)],.004)
        for j in range(2+i*2):
            c=Vector(shell(.02+.046*j,.54))
            end=c+Vector((s*(.043+.032*i),-.025,.01+.027*i+.026*sin(j)))
            w.wire('silk' if not i else 'metal',b,[c,(c+end)*.5+Z*.013,end],[.016,.022,.001],5)
            if i:
                w.wire(stone,b,[c-Y*.018,end],[.009,.001],5)
    seal(w,trunk,(0,-.17*sy,1.338),(.042,.073,.064)[i],stone)


def boots(w,i):
    for side,s in SIDES:
        x=.11*s
        b='shin.'+side
        def shin(u,v):
            a=(u-.5)*2.65
            r=.064+.019*sin(v*pi*.81)
            return (x+sin(a)*r,.015-.027*v-cos(a)*r*1.24,
                    .172+.289*v+(.042+.047*i)*v**4*cos(a)**3)
        w.grid('azure' if i else 'wool',b,shin,24,12)
        for u in (0,.5,1):
            w.wire('metal',b,[shin(u,t) for t in np.linspace(0,1,16)],.004)
        for v in (.12,.63,.94):
            w.wire('bright' if i else 'hide',b,[shin(t,v) for t in np.linspace(0,1,24)],.006 if i else .013)
        seal(w,b,(x,-.109,.418),.037,'ice' if i else 'metal')
        if i:
            for j in range(3):
                c=Vector((x+s*.067,-.027,.325+.04*j))
                w.wire('ice',b,[c,c+Vector((s*.049,.09,.078))],[.019,.001],4)


def crown(w):
    w.slot('gear_storm_crown')
    b='head'
    rx=(.121,.131,.126,.14)[w.style]
    ry=(.122,.132,.131,.14)[w.style]
    z=(1.798,1.806,1.797,1.796)[w.style]
    w.band('metal',b,z,rx,ry,.037,dip=-.019,rim='bright')
    w.loop('azure',b,0,0,z,rx+.002,ry+.002,.006,depth=-.019)
    for j in range(14):
        a=tau*j/14
        c=Vector((rx*sin(a),-ry*cos(a),z-.019*cos(a)))
        d=Vector((sin(a),-cos(a),0))
        h=.142 if j==0 else (.111 if j%2==0 else .071)
        w.wire('metal',b,[c,c+d*.009+Z*.038,c+d*.034+Z*h],[.023,.022,.001],5,smooth=False)
        w.gem('ice',b,c+d*.025+Z*.032,(.011,.009,.024),4,axis=-d)
    seal(w,b,(0,-ry-.019,z-.012),.032,'ice')


def jewels(w):
    w.slot('gear_mist_ring')
    b='hand.R'
    for x,mat,r in [(-.335,'bright',.003),(-.341,'azure',.006),(-.347,'metal',.003)]:
        w.wire(mat,b,[(x,-.093+.017*cos(a),.832+.016*sin(a)) for a in np.linspace(0,tau,28,endpoint=False)],r,8,True)
    seal(w,b,(-.342,-.113,.833),.018,'moss')

    # Two linked chains meet on the left side of the breastplate.
    for name in ('bone_charm','stormglass_pendant'):
        w.slot('gear_'+name)
        c=Vector((.096,-.189,1.266))
        for start in [Vector((-.058,-.134,1.478)),Vector((.164,-.084,1.485))]:
            for j in range(19):
                t=j/18
                p=start.lerp(c,t)-Y*.04*sin(pi*t)
                w.wire('metal',trunk,[p+(.007*X if j%2 else .007*Y)*cos(a)+Z*.011*sin(a) for a in np.linspace(0,tau,12,endpoint=False)],.0024,5,True)
        seal(w,trunk,c,.022,'ice' if name=='stormglass_pendant' else 'silk')
        if name=='bone_charm':
            for j in (-1,0,1):
                q=c+X*j*.024-Z*.023
                w.wire('silk',trunk,[q,q-Z*.023,q-Z*(.086-.021*abs(j))+X*.012],[.009,.013,.001],9)
                w.wire('blue',trunk,[q-Z*.012,q-Z*.021],.014)
        else:
            seal(w,trunk,c-Z*.068,.043,'ice')
            for s in (-1,1):
                w.wire('bright',trunk,[c,c+X*s*.052-Z*.063,c-Z*.137],.004)

    c=Vector((.485,0,1.58))
    b='relic'
    w.slot('gear_spirit_lantern')
    for s in (-1,1):
        for z,r,h in [(.09,.081,.017),(.11,.065,.016),(.132,.039,.028)]:
            w.band('metal' if z!=.11 else 'blue',b,c.z+s*z,r,r,h,c.x,0,n=8)
    for a in np.linspace(0,tau,8,endpoint=False):
        d=X*cos(a)+Y*sin(a)
        w.wire('metal',b,[c+Z*z+d*r for z,r in [(-.094,.069),(0,.086),(.094,.069)]],[.008,.004,.008])
    w.gem('ice',b,c,(.046,.046,.078))
    w.gem('ether',b,c-Z*.167,(.019,.019,.035))
    w.wire('metal',b,[c+Z*.165+.032*(X*cos(a)+Z*sin(a)) for a in np.linspace(0,tau,24,endpoint=False)],.006,8,True)

    w.slot('gear_blood_chalice')
    w.form('metal',b,[(c.z+z,r,r,c.x,0) for z,r in [(-.136,.081),(-.125,.081),(-.104,.035),(-.08,.014),(-.02,.014),(.002,.059),(.052,.085),(.122,.098),(.129,.089),(.108,.083)]],32)
    w.band('ash',b,c.z+.11,.099,.099,.026,c.x,0,rim='bright')
    w.gem('ember',b,c+Z*.131,(.082,.013,.082),16,axis=-Z)
    for a in np.linspace(0,tau,10,endpoint=False):
        d=X*cos(a)+Y*sin(a)
        w.wire('blue',b,[c,c+d*.092+Z*.064,c+d*.097+Z*.103],[.006,.013,.002])
        w.gem('ember',b,c+d*.096+Z*.066,(.009,.008,.016),4,axis=-d)
    for s in (-1,1):
        w.wire('metal',b,[c+X*s*.086+Z*.1,c+X*s*.147+Z*.121,c+X*s*.123+Z*.049,c+X*s*.058],[.015,.009,.009,.016])
    w.gem('ember',b,c-Z*.057,(.025,.025,.031))

    w.slot('gear_worldroot_seed')
    w.gem('moss',b,c,(.072,.072,.126),10)
    for j in range(7):
        a=tau*j/7
        pts=[]
        for t in np.linspace(0,1,24):
            d=X*cos(a+t*2)+Y*sin(a+t*2)
            pts.append(c+Z*(.348*t-.182)+d*(.008+.097*sin(pi*t)))
        w.wire('metal',b,pts,[.003+.012*sin(pi*t) for t in np.linspace(0,1,24)],6)
        d=X*cos(a+2)+Y*sin(a+2)
        w.wire('jade',b,[pts[16],pts[20]+d*.047,pts[-1]+d*.098+Z*.034],[.009,.032,.001],5)
        w.gem('ember',b,pts[10],(.012,.012,.02))
    nimbus(w,b,c,.142,12)
