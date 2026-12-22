from lib import *
ITEMS={}
def item(name,size=8,up=2.,**k):
    def d(f): ITEMS[name]=(f,size,up,k); return f
    return d
STY={ # крыша, стены, отделка для трёх видов
 'barn':[('#3f9f8b','#d8402f','#fff6e2'),('#8a4a2c','#e9a53a','#fff6e2'),('#4b6fc4','#f2ead8','#7a4a2a')],
 'coop':[('#cf4a35','#d99550','#fff1d6'),('#4a8fd0','#e8c07a','#fff1d6'),('#6aa845','#c77f4a','#fff1d6')],
 'mill':[('#b8492f','#efe2c6','#8a5a34'),('#4579b8','#d9d3cb','#6b4a34'),('#7a53b0','#f3dfc0','#8a5a34')],
 'greenhouse':[('#ffffff','#a9d9e8','#b9654a'),('#4faf6a','#c4ead0','#8f9aa8'),('#e8a23a','#d6ecf2','#a86a44')],
 'apiary':[('#c9773a','#ffc93a','#fff1d6'),('#4a9ad0','#f4e3b8','#ffffff'),('#d95a7a','#ffd98a','#fff6e2')],
 'dairy':[('#4d82cf','#fbf4e6','#4d82cf'),('#d9573f','#fbe9c8','#d9573f'),('#4fa06a','#f4f1e4','#4fa06a')],
 'windmill':[('#ffffff','#e8edf4','#3f8fe0'),('#ffd23f','#fff4d8','#e8643a'),('#8fd8c8','#eaf7f4','#4a7fae')],
 'fountain':[('#d9d2c6','#4cb8ff','#ffd23f'),('#e9c3cf','#6fd0f0','#ffffff'),('#a9b6d0','#4ce0d0','#ffb347')]}
def barn(v,st):
    roof,wall,trim=STY['barn'][st]; W,D,H=(4.6,4.,2.3) if v==1 else (5.2,4.4,2.6); rng=random.Random(3); wm=wood(wall); tr=M(trim,.55,.06); rf=M(roof,.55,.16,2,bump=.1)
    box((0,0,.12),(W+.3,D+.3,.26),M('#b9b2a6',.9,.2,4,bump=.3),.06); box((0,0,.2+H/2),(W,D,H),wm,.03); planks(W,D,.2,H,M(shade(wall,-.28)),.38)
    # мансардная крыша: конёк вдоль y, фронтон смотрит на -y
    prof=[(-W/2-.35,H+.05),(-W/2+.55,H+1.25),(0,H+2.0),(W/2-.55,H+1.25),(W/2+.35,H+.05)]
    v2=[]; Dd=D/2-.03
    for y in(-Dd,Dd): v2+=[(-W/2,y,H+.15),(-W/2+.55,y,H+1.2),(0,y,H+1.92),(W/2-.55,y,H+1.2),(W/2,y,H+.15)]
    poly(v2,[(4,3,2,1,0),(5,6,7,8,9)]+[(i,i+1,i+6,i+5) for i in range(4)]+[(0,5,9,4)],wm,.01)
    for i in range(int(W/.38)+1):
        x=-W/2+W*i/int(W/.38); hh=np.interp(x,[-W/2,-W/2+.55,0,W/2-.55,W/2],[H+.15,H+1.2,H+1.92,H+1.2,H+.15])
        if hh-H-.15>.05: box((x,-Dd-.01,(H+.15+hh)/2),(.045,.04,hh-H-.15),M(shade(wall,-.28)),.01)
    L=D+.8
    for a,b in zip(prof[:-1],prof[1:]):
        dx,dz=b[0]-a[0],b[1]-a[1]; ln=math.hypot(dx,dz); ang=math.atan2(dz,dx); n=3 if ln>1.5 else 3
        for k in range(n):
            t=(k+.5)/n; box((a[0]+dx*t,0,a[1]+dz*t+.1+.0),(ln/n*1.18,L-(k%2)*.06,.13),rf,.03,rot=(0,-(ang-(.07 if a[0]<0 else -.07)),0))
        box((a[0]+dx/2,-L/2-.02,a[1]+dz/2+.06),(ln+.1,.13,.26),tr,.03,rot=(0,-ang,0))
        box((a[0]+dx/2,L/2,a[1]+dz/2+.06),(ln+.1,.1,.2),tr,.03,rot=(0,-ang,0))
    cyl((0,0,H+2.14),.13,L+.1,M(shade(roof,-.15),.5),rot=(math.pi/2,0,0))
    for x in(-W/2,W/2): box((x,-D/2,.2+H/2),(.24,.24,H),tr,.03)
    box((W/2,D/2,.2+H/2),(.24,.24,H),tr,.03); box((0,-D/2-.03,H+.2),(W+.1,.12,.2),tr,.03); box((W/2+.03,0,H+.05),(.12,D,.2),tr,.03)
    # ворота: приоткрыты, внутри сено
    dw,dh=2.0,2.0; box((0,-D/2-.03,.25+dh/2),(dw+.3,.1,dh+.2),tr,.03); box((0,-D/2-.06,.25+dh/2),(dw,.1,dh),M('#4a2a18',.9),.01)
    for i in range(3): box((-.55+i*.55,-D/2-.14,.42),(.5,.3,.36),M('#f2c94c',.9,.25,8,bump=.4),.07)
    for s in(-1,1):
        with group((s*dw/2,-D/2-.1,.25),s*(-.95)):
            door((-s*.5,0,0),'-y',.96,dh,wall,trim,True)
    window((0,-D/2-.02,H+.95),'-y',.8,.7,trim,'#5a3018'); box((0,-D/2-.12,H+.75),(.7,.2,.3),M('#f2c94c',.9,.25,8,bump=.4),.07)
    window((W/2+.02,-.9,1.5),'+x',.75,.75,trim); window((W/2+.02,1.,1.5),'+x',.75,.75,trim)
    if v==2:
        box((0,.6,H+2.45),(1.,1.,.8),wm,.03); 
        for sx in(-1,1): box((sx*.33,.6,H+3.02),(.85,1.3,.12),rf,.03,rot=(0,sx*.62,0))
        rod((0,.6,H+3.2),(0,.6,H+3.9),.04,M('#6b6b78',.4,0,metal=.7)); ball((0,.6,H+3.95),.12,M('#ffd23f',.25,0,metal=.6)); box((.1,.6,H+3.62),(.8,.05,.09),M('#ffd23f',.25,0,metal=.6)); poly([(.45,-.03,-.15),(.8,-.03,0),(.45,-.03,.15),(.45,.03,-.15),(.8,.03,0),(.45,.03,.15)],[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(0,2,5,3)],M('#ffd23f',.25,0,metal=.6),0,loc=(0,.6,H+3.62))
        for x in(-W/2+.55,W/2-.55): 
            ball((x,-D/2-.28,1.95),.17,M('#ffe9a0',.3,0,emit=1.2)); box((x,-D/2-.2,2.2),(.1,.35,.08),M('#3a3a44'),.02)
        for x in(-1.7,1.75): flowerbed(x,-D/2-.45,.5,.25,rng,8)
def cottage(roof,wall,trim='#fff6e2',shut='#4d82cf',W=2.7,D=2.4,H=1.55,porch=True,kind=0):
    rng=random.Random(5); wm=M(wall,.75,.08,3,bump=.06); rf=M(roof,.6,.18,3,bump=.1)
    box((0,0,.14),(W+.24,D+.24,.28),M('#b9b2a6',.9,.25,5,bump=.35),.06); stones(-W/2-.1,-D/2-.12,W/2+.1,-D/2-.12,.16,rng); stones(W/2+.12,-D/2,W/2+.12,D/2,.16,rng)
    box((0,0,.2+H/2),(W,D,H),wm,.03); gable_wall(W,D,.2+H,1.35,wm,'x'); gable(W,D,.2+H,1.35,rf,.32,.17,6,M(shade(roof,-.2)),'x')
    for y in(-1,1): box((W/2+.33,y*D/4*1.13,.2+H+.62),(.1,math.hypot(D/2+.3,1.5),.17),M(trim,.5,.05),.03,rot=(-y*math.atan2(1.35,D/2)*-1 if False else y*-math.atan2(1.35,D/2),0,0))
    for x in(-1,1): box((x*W/2,-D/2,.2+H/2),(.18,.18,H),M(trim,.5,.05),.03)
    box((W/2,D/2,.2+H/2),(.18,.18,H),M(trim,.5,.05),.03)
    door((-.62,-D/2,.22),'-y',.72,1.25,shut,trim); window((.6,-D/2,1.05),'-y',.62,.62,trim,shut=shut,box_=['#ff5c9a','#ffffff','#ffc928'])
    window((W/2,.0,1.1),'+x',.62,.62,trim,shut=shut,box_=['#ff6a4d','#ffffff']); window((W/2,0,2.15),'+x',.42,.42,trim)
    if porch:
        box((-.62,-D/2-.45,.14),(1.2,.7,.2),wood('#c98a4e'),.03)
        for x in(-1.12,-.12): rod((x,-D/2-.7,.2),(x,-D/2-.7,1.62),.055,M(trim,.5,.05))
        box((-.62,-D/2-.42,1.75),(1.4,.95,.12),rf,.03,rot=(.3,0,0))
    chimney(-W/4,.45,.2+H+.6,1.25)
    if kind==1:   # слуховое окно
        box((.55,-.75,2.15),(.8,.8,.7),wm,.02); window((.55,-1.15,2.2),'-y',.42,.42,trim)
        for s in(-1,1): box((.55+s*.27,-.8,2.68),(.66,1.1,.1),rf,.02,rot=(0,s*.6,0))
def hen(p,rot,s=1,rooster=False,col='#ffffff'):
    with group(p,rot,s):
        b=M(col,.7,.06,5); red=M('#e23b2e',.5,.05); y=M('#ffb21f',.5,.05)
        ball((0,0,.42),(.36,.28,.29),b); ball((.27,0,.72),(.17,.16,.2),b); ball((.2,0,.55),(.2,.19,.2),b)
        for i in range(5): ball((-.36-.07*math.sin(i*.6),(i-2)*.05,.58+.055*i),(.17,.045,.08),b if not rooster else M(['#2f6f5a','#3a8f6a','#c94a2a','#2f5f8a','#3a8f6a'][i]),2,rot=(0,.5+.22*i,0))
        for k in(-1,1): ball((-.02,k*.25,.45),(.23,.07,.17),M(shade(col,-.08),.7),2)
        for i in range(3): ball((.2+.08*i,0,.93-.02*abs(i-1)),.07,red,2)
        ball((.4,0,.6),(.05,.05,.08),red,2); poly([(0,-.05,-.04),(0,.05,-.04),(0,0,.05),(.16,0,-.02)],[(0,1,2),(0,3,1),(1,3,2),(2,3,0)],y,0,loc=(.42,0,.72)); eyes((.38,0,.79),(1,0,0),.045,.09)
        for k in(-1,1): rod((0,k*.1,0),(0,k*.1,.2),.025,y); box((.05,k*.1,.02),(.16,.09,.03),y,.01)
def coop(v,st):
    roof,wall,trim=STY['coop'][st]; rng=random.Random(4); wm=wood(wall); rf=M(roof,.6,.18,3,bump=.1); W,D=(2.6,2.2) if v==1 else (3.1,2.5)
    for x in(-1,1):
        for y in(-1,1): box((x*(W/2-.15),y*(D/2-.15),.4),(.2,.2,.85),wood('#8a5a34'),.03)
    box((0,0,.8),(W+.25,D+.25,.16),woodx('#a56a3a'),.03); box((0,0,1.5),(W,D,1.3),wm,.03)
    for i in range(6):
        for f in(0,1): box((0,-D/2-.02,.98+i*.22),(W,.05,.035),M(shade(wall,-.35)),.005) if f==0 else box((W/2+.02,0,.98+i*.22),(.05,D,.035),M(shade(wall,-.35)),.005)
    gable_wall(W,D,2.13,1.0,wm,'x'); gable(W,D,2.13,1.0,rf,.3,.15,5,M(shade(roof,-.2)),'x')
    for x in(-1,1): box((x*W/2,-D/2,1.5),(.16,.16,1.3),M(trim,.5,.05),.03)
    box((-.6,-D/2-.02,1.35),(.85,.1,.95),M(trim,.5,.05),.03); box((-.6,-D/2-.06,1.33),(.65,.08,.8),M('#3a2012',.9),.02); window((.65,-D/2,1.55),'-y',.55,.5,trim); window((W/2,0,1.55),'+x',.7,.5,trim); window((W/2,0,2.6),'+x',.3,.3,trim)
    r=box((-.6,-D/2-.85,.48),(.6,1.7,.08),woodx('#c98a4e'),.02,rot=(.5,0,0))
    for i in range(6): box((-.6,-D/2-.25-i*.25,.79-i*.137),(.6,.06,.07),wood('#8a5a34'),.01,rot=(.5,0,0))
    if v==2:
        box((.0,.1,3.35),(.9,.8,.75),wm,.03); gable(.9,.8,3.7,.5,rf,.2,.1,3,None,'x'); box((.0,-.33,3.35),(.36,.05,.4),M('#3a2012'),.02); hen((1.05,-.2,3.02),-.5,.85,True,'#e8944a')
def sails(st,r=2.4):
    trim=STY['mill'][st][2]; w=wood(trim); cl=M('#fffaf0',.8,.06)
    for i in range(4):
        with group((0,0,0),euler=(0,i*math.pi/2+.0,0)):
            box((0,0,r/2),(.13,.12,r),w,.03); 
            for k in range(6): box((.32,0,.55+k*(r-.65)/5),(.66,.06,.06),w,.01)
            box((.64,0,r/2+.25),(.06,.06,r-.6),w,.01); box((.33,.05,r/2+.25),(.56,.04,r-.68),cl,.01)
    cyl((0,-.05,0),.24,.3,M('#ffd23f',.35,.05,metal=.4),rot=(math.pi/2,0,0))
def mill(v,st):
    roof,wall,trim=STY['mill'][st]; rng=random.Random(6); H=4.0 if v==1 else 4.6; R=1.6 if v==1 else 1.75; wm=M(wall,.8,.1,3,bump=.1)
    cyl((0,0,0),R+.12,.9,M('#a9a196',.9,.25,5,bump=.4),R+.02,40)
    for k in range(3): 
        for a in range(18):
            t=a*2*math.pi/18+k*.17
            if math.cos(t-(-math.pi/4))>-.35: ball((math.cos(t)*(R+.04),math.sin(t)*(R+.04),.18+k*.27),(.24,.2,.15),M(rng.choice(['#b9b2a6','#a59d92','#cfc8ba','#958d84']),.85,.12,4,bump=.2),2,rot=(0,0,t+1.57))
    cyl((0,0,.85),R,H-.85,wm,R*.72,40)
    cyl((0,0,H-.1),R*.72+.2,.2,wood(trim),n=40); cyl((0,0,H+.05),R*.78,1.45,M(roof,.6,.18,3,bump=.12),.05,40)
    for k in range(4): ring((0,0,H+.1+k*.32),R*.78*(1-k*.22),.05,M(shade(roof,-.2)))
    ball((0,0,H+1.55),.13,M('#ffd23f',.25,0,metal=.6))
    door((0,-R-.05,.05),'-y',.9,1.45,shade(roof,-.05),'#fff6e2'); window((.0,-R*.86,2.35),'-y',.5,.6,'#fff6e2',box_=['#ff5c9a','#ffffff'] if v==2 else None); window((R*.9,0,1.9),'+x',.5,.6,'#fff6e2')
    rod((0,-R*.6,H-.05),(0,-R-.28,H-.05),.12,wood('#6b4a34'))
    for i,(x,y) in enumerate([(-1.9,-1.1),(-1.55,-1.7),(-2.2,-1.6)][:2 if v==1 else 3]): sack((x,y,0),rng)
    if v==2:
        cyl((0,0,2.75),R*1.06,.1,wood('#a56a3a'),n=40); ring((0,0,3.2),R*1.04,.04,wood('#c98a4e'))
        for a in range(16): t=a*math.pi/8; rod((math.cos(t)*R*1.04,math.sin(t)*R*1.04,2.8),(math.cos(t)*R*1.04,math.sin(t)*R*1.04,3.2),.03,wood('#c98a4e'),n=6)
        flowerbed(1.4,-1.6,.5,.35,rng,9)
def sack(p,rng,col='#e8d3a6'):
    with group(p,rng.random()*3): ball((0,0,.33),(.33,.27,.36),M(col,.9,.12,6,bump=.2)); cyl((0,0,.62),.1,.14,M(col,.9),.16); ring((0,0,.66),.1,.025,M('#a5612f'))
def greenhouse(v,st):
    fr,gl,base=STY['greenhouse'][st]; W,D,H=(4.,2.9,1.5) if v==1 else (4.8,3.2,1.65); rng=random.Random(8); f=M(fr,.4,.04); g=M(gl,.08,.05,1,alpha=.28)
    box((0,0,.25),(W+.1,D+.1,.5),M(base,.85,.25,8,bump=.35),.04); box((0,0,.51),(W-.3,D-.3,.06),M('#6b4226',.95,.3,6),.01)
    crops=['#ff4d3d','#ffb21f','#e23b2e']
    for i in range(7 if v==1 else 9):
        for j in range(3):
            x=-W/2+.55+i*(W-1.1)/(6 if v==1 else 8); y=-D/2+.6+j*(D-1.2)/2; leaves([((x,y,.95),(.26,.24,.42))],GREEN[1:],80,.13,rng); 
            for _ in range(3): ball((x+rng.uniform(-.22,.22),y-.18,.8+rng.random()*.5),.09,M(rng.choice(crops),.35,.05),2)
    n=5 if v==1 else 6
    for i in range(n+1):
        x=-W/2+W*i/n
        for y in(-D/2,D/2): rod((x,y,.45),(x,y,H+.4),.055,f,n=8)
        pr=[(x,-D/2,H+.4),(x,-D/2*.62,H+1.15),(x,0,H+1.5),(x,D/2*.62,H+1.15),(x,D/2,H+.4)]
        for a,b in zip(pr[:-1],pr[1:]): rod(a,b,.055,f,n=8)
    for y,z in[(-D/2,.5),(-D/2,H+.4),(-D/2,1.25),(-D/2*.62,H+1.15),(0,H+1.5),(D/2*.62,H+1.15),(D/2,H+.4)]: rod((-W/2,y,z),(W/2,y,z),.06,f,n=8)
    for y in np.linspace(-D/2,D/2,5): rod((W/2,y,.5),(W/2,y,float(np.interp(abs(y),[0,D/2*.62,D/2],[H+1.5,H+1.15,H+.4]))),.045,f,n=8)
    rod((W/2,-D/2,H+.4),(W/2,D/2,H+.4),.05,f)
    box((0,-D/2,(H+.9)/2),(W,.02,H-.1),g,0); box((W/2,0,(H+.9)/2),(.02,D,H-.1),g,0)
    for s in(-1,1):
        for a,b in[((D/2,H+.4),(D/2*.62,H+1.15)),((D/2*.62,H+1.15),(0,H+1.5))]:
            dy,dz=b[0]-a[0],b[1]-a[1]; box((0,s*(a[0]+b[0])/2,(a[1]+b[1])/2),(W,math.hypot(dy,dz),.02),g,0,rot=(s*math.atan2(dz,dy),0,0))
    door((-W/2+.9 if v==1 else 0,-D/2-.05,.05),'-y',.85,1.6,shade(base,.1),fr)
    for i,x in enumerate([.6,1.3]): pot((x+.2,-D/2-.45,0),rng)
    if v==2: 
        for x in(-1.9,-1.25): pot((x,-D/2-.45,0),rng)
        flowerbed(W/2+.4,0,.3,1.2,rng,14)
def pot(p,rng,big=False):
    cyl(p,.17,.32,M('#c9693f',.8,.15),.24); foliage([((p[0],p[1],.52),(.25,.25,.22))],GREEN[1:4],90,.1,rng); 
    c=rng.choice(['#ff5c9a','#ffffff','#ffc928','#a65bff'])
    for _ in range(6): ball((p[0]+rng.uniform(-.2,.2),p[1]+rng.uniform(-.22,.05),.55+rng.random()*.2),.07,M(c,.5,.05),2)
def hive(p,rng,roof,body,trim,h=3,rot=0):
    with group(p,rot):
        for x in(-1,1):
            for y in(-1,1): rod((x*.36,y*.32,0),(x*.36,y*.32,.3),.05,wood('#8a5a34'))
        for i in range(h): box((0,0,.46+i*.36),(.95,.85,.34),M(body if i%2==0 else shade(body,.35),.6,.08),.04)
        z=.3+h*.36; gable(.95,.85,z,.35,M(roof,.6,.15,3),.16,.1,3,None,'x'); gable_wall(.95,.85,z-.02,.33,M(body),'x')
        box((0,-.46,.42),(.5,.12,.05),wood('#8a5a34'),.01); box((0,-.44,.5),(.34,.03,.08),M('#3a2012'),.02)
def apiary(v,st):
    roof,body,trim=STY['apiary'][st]; rng=random.Random(9)
    hive((-1.3,-.6,0),rng,roof,body,trim,3); hive((0.1,-.9,0),rng,roof,shade(body,.25),trim,2); hive((1.4,-.7,0),rng,roof,body,trim,3)
    # медовый домик-улей
    ys=[.62,.78,.8,.7,.52,.28]; zz=.2; s=1.35 if v==1 else 1.65
    with group((0,1.25,0),0,s):
        cyl((0,0,0),.95,.18,M('#b9b2a6',.9,.25,5,bump=.3),n=36); z=.18
        for i,r in enumerate([.78,.88,.88,.8,.66,.46,.24]): ring((0,0,z+.16),r-.12,.2,M('#f2b53a' if i%2 else '#ffc95a',.75,.18,8,bump=.4)); cyl((0,0,z),r-.1,.33,M('#f2b53a',.8)); z+=.3
        ball((0,0,z+.1),.16,M(roof,.5)); door((0,-.92,.1),'-y',.55,.85,shade(roof,-.1),trim); 
        window((.86,0,.95),'+x',.32,.36,trim)
    if v==2: 
        hive((-2.6,.2,0),rng,roof,shade(body,.25),trim,2); hive((2.6,.1,0),rng,roof,shade(body,.2),trim,2); flowerbed(-2.,-1.7,.7,.4,rng,14); flowerbed(1.,-2.,.8,.35,rng,14)
    with group((-.7,-1.75,0)): cyl((0,0,0),.26,.42,M('#ffb21f',.15,.1),.26); cyl((0,0,.42),.28,.1,M('#fff6e2'),.28)
def milkcan(p,s=1):
    m=M('#dfe5ee',.25,.06,metal=.75)
    with group(p,0,s): cyl((0,0,0),.24,.5,m); cyl((0,0,.5),.24,.16,m,.13); cyl((0,0,.66),.13,.12,m); cyl((0,0,.78),.17,.06,m)
def dairy(v,st):
    roof,wall,trim=STY['dairy'][st]; rng=random.Random(10); W,D,H=(3.6,3.,1.8) if v==1 else (4.2,3.3,2.); wm=M(wall,.7,.06,3,bump=.05); rf=M(roof,.55,.16,3,bump=.1)
    box((0,0,.15),(W+.24,D+.24,.3),M('#b9b2a6',.9,.25,5,bump=.35),.06); stones(-W/2,-D/2-.12,W/2,-D/2-.12,.18,rng); stones(W/2+.12,-D/2,W/2+.12,D/2,.18,rng)
    box((0,0,.2+H/2),(W,D,H),wm,.03); gable_wall(W,D,.2+H,1.5,wm,'x'); gable(W,D,.2+H,1.5,rf,.35,.18,7,M(shade(roof,-.2)),'x')
    for x in(-1,1): box((x*W/2,-D/2,.2+H/2),(.2,.2,H),M(trim,.5,.05),.03)
    door((-.85,-D/2,.22),'-y',.95,1.45,trim,'#ffffff'); window((.75,-D/2,1.2),'-y',.9,.7,trim if st==9 else '#ffffff'); window((W/2,0,1.25),'+x',.9,.7,'#ffffff')
    # полосатый навес
    for i in range(6): box((.2+i*.22,-D/2-.42,1.93-.0),(.215,.95,.07),M('#ffffff' if i%2 else roof,.7,.03),.01,rot=(.5,0,0))
    # вывеска-сыр
    with group((W/2+.12,0,2.55),math.pi/2): poly([(-.45,-.1,-.22),(.45,-.1,-.22),(.45,-.1,.28),(-.45,.1,-.22),(.45,.1,-.22),(.45,.1,.28)],[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)],M('#ffc93a',.45,.05),.03); [ball((x,-.1,z),(.07,.05,.07),M('#e09a1a')) for x,z in[(.1,-.08),(.32,.05),(.3,-.13)]]
    milkcan((-1.75,-D/2-.45,0)); milkcan((-2.15,-D/2-.25,0),.85)
    if v==2:
        cyl((-W/2-.55,.4,0),.62,2.9,M('#dfe5ee',.3,.08,metal=.55)); ball((-W/2-.55,.4,2.9),(.62,.62,.38),M(roof,.45)); [ring((-W/2-.55,.4,z),.63,.035,M('#aab4c4',.3,0,metal=.6)) for z in(.8,1.7,2.5)]
        milkcan((.3,-D/2-.6,0)); chimney(.9,.6,.2+H+.6,1.4); flowerbed(W/2+.42,-.6,.28,.8,rng,10)
def turbine_blades(st,r=2.2):
    c=STY['windmill'][st]
    for i in range(3 if True else 4):
        with group((0,0,0),euler=(0,i*2*math.pi/3,0)):
            poly([(-.08,0,.1),(.22,0,.5),(.14,0,r*.8),(0,0,r),(-.08,0,r*.7),(-.08,.07,.1),(.22,.07,.5),(.14,.07,r*.8),(0,.07,r),(-.08,.07,r*.7)],[(0,1,2,3,4),(9,8,7,6,5),(0,5,6,1),(1,6,7,2),(2,7,8,3),(3,8,9,4),(4,9,5,0)],M(c[0],.4,.04),.02); box((.03,-.01,r*.82),(.2,.1,.22),M(c[2],.5,0),.02)
    ball((0,-.06,0),(.27,.3,.27),M(c[2],.35,.03))
def windmill(v,st):
    c=STY['windmill'][st]; rng=random.Random(12); H=4.6 if v==1 else 5.2
    cyl((0,0,0),1.35,.22,M('#b9b2a6',.9,.25,5,bump=.3),1.3,40); cyl((0,0,.2),.55,H-.2,M(c[1],.45,.04),.26,32)
    for z,r in((1.2,.485),(1.55,.46)): cyl((0,0,z),r+.015,.2,M(c[2],.5,.03),r,32)
    box((0,-.1,H+.1),(.55,1.25,.55),M(c[1],.4,.04),.16); door((0,-.56,.2),'-y',.5,.95,c[2],'#ffffff')
    # будка с аккумуляторами
    box((1.25,.8,.6),(1.1,.9,1.),M(c[1],.5,.05),.06); box((1.25,.8,1.17),(1.3,1.1,.14),M(c[2],.5,.05),.05); poly([(-.05,0,.25),(.12,0,.03),(.02,0,.03),(.07,0,-.25),(-.12,0,.0),(-.01,0,0)],[(0,1,2,3,4,5)],M('#ffd23f',.4,0,emit=.6),0,loc=(1.25,.33,.62))
    for i in range(2 if v==1 else 4):
        with group((-1.9+(i%2)*1.35,-1.2-(i//2)*1.0,0)):
            rod((0,0,0),(0,0,.6),.05,M('#8d93a5',.4,0,metal=.6)); 
            with group((0,0,.72),euler=(.55,0,0)):
                box((0,0,0),(1.2,.8,.07),M('#e6ebf2',.4),.02); box((0,-.0,.03),(1.12,.72,.05),M('#1f4f9f',.12,.15,2,metal=.3),.01)
                for k in range(1,4): box((-.56+k*.28,0,.06),(.02,.72,.02),M('#9fc3ee'),0)
                box((0,0,.06),(1.12,.02,.02),M('#9fc3ee'),0)
    if v==2: flowerbed(1.3,-1.3,.6,.4,rng,12)
def fountain(v,st):
    s,w,a=STY['fountain'][st]; rng=random.Random(13); sm=M(s,.7,.12,3,bump=.1); wm=M(w,.05,.15,2.5,emit=.15); R=1.9 if v==1 else 2.2
    cyl((0,0,0),R+.35,.14,M(shade(s,-.1),.8,.15,4),R+.3,48); ring((0,0,.42),R,.2,sm,n=64); cyl((0,0,.1),R+.1,.32,sm,R,48); cyl((0,0,.3),R-.12,.12,wm,n=48,bevel=0)
    cyl((0,0,.3),.42,1.05,sm,.26); cyl((0,0,1.3),.3,.32,sm,1.05,40); ring((0,0,1.62),1.0,.09,sm); cyl((0,0,1.52),.95,.07,wm,n=40,bevel=0)
    cyl((0,0,1.5),.22,.75,sm,.15); cyl((0,0,2.2),.15,.22,sm,.55,32); ring((0,0,2.42),.52,.06,sm); cyl((0,0,2.36),.48,.05,wm,bevel=0)
    wd=M('#dff6ff',.05,.05,alpha=.75,emit=.3)
    def arc(x0,z0,x1,z1,n,r):
        for i in range(n):
            t=i*2*math.pi/n+.2; pts=[]
            for k in range(8):
                u=k/7; q=x0+(x1-x0)*u; z=z0+(z1-z0)*u*u+math.sin(u*math.pi)*.18*(1-u); pts.append((math.cos(t)*q,math.sin(t)*q,z))
            for p,q in zip(pts[:-1],pts[1:]): rod(p,q,r,wd,n=6)
            ball(pts[-1],(r*3.4,r*3.4,r*1.4),wd,1)
    arc(.95,1.65,1.45,.45,10,.035); arc(.48,2.44,.78,1.62,8,.03)
    if v==2:
        cyl((0,0,2.4),.1,.5,sm); star((0,0,3.35),.55,M(a,.25,.03,metal=.45)); 
        for i in range(8): t=i*math.pi/4; ball((math.cos(t)*R,math.sin(t)*R,.68),.15,M(a,.3,.03,metal=.4))
        for t in(-.2,-.8,-1.4,-1.9): pass
    else:
        for i in range(3): ball((0,0,2.5+i*.17),(.14-.03*i,)*3,wd,2)
def star(p,r,mat,th=.18):
    v=[]
    for y in(-th,th):
        for i in range(10): a=math.pi/2+i*math.pi/5; q=r if i%2==0 else r*.48; v.append((math.cos(a)*q,y*.55,math.sin(a)*q))
    v+=[(0,-th*1.2,0),(0,th*1.2,0)]; f=[]
    for i in range(10): j=(i+1)%10; f+=[(i,j,20),(10+j,10+i,21),(i,10+i,10+j,j)]
    with group(p,math.pi/4): poly(v,f,mat,.03)
BLD={'barn':barn,'coop':coop,'mill':mill,'greenhouse':greenhouse,'apiary':apiary,'dairy':dairy,'windmill':windmill,'fountain':fountain}
for n,f in BLD.items():
    for v in(1,2):
        for s in range(3): ITEMS[f'b_{n}_{v}_{s}']=((lambda f=f,v=v,s=s:f(v,s)),11.5 if n in('windmill','mill','barn') else 10,3.,{})
for s in range(3):
    ITEMS[f'sails_{s}']=((lambda s=s:sails(s)),5.6,0,{'catch':False,'face':True}); ITEMS[f'blades_{s}']=((lambda s=s:turbine_blades(s)),5.2,0,{'catch':False,'face':True})
for i,a in enumerate([('#4d6fb8','#f7efe0','#fff6e2','#4d82cf'),('#cf4a35','#ffe9c4','#fff6e2','#4fa06a'),('#5aa04a','#f4d9c0','#fff6e2','#c94a4a'),('#8a5bb8','#eef0fa','#fff6e2','#e8a23a'),('#d98a2f','#fff4e0','#fff6e2','#2f8f9f'),('#3f9f9a','#fbe3e6','#fff6e2','#a5612f')]):
    ITEMS[f'house_{i}']=((lambda a=a,i=i:cottage(*a,kind=i%2)),8,2.4,{})
