from models import *
R=random.Random
def tree(cols,fruit=None,s=1.,seed=1,kind=0):
    rng=R(seed); t=wood('#8a5530')
    rod((0,0,0),(0.04,0,1.5*s),.2*s,t,.12*s); 
    for a in(.4,2.3,4.4): rod((0,0,.9*s),(math.cos(a)*.6*s,math.sin(a)*.6*s,1.6*s),.09*s,t,.05*s); rod((0,0,.15*s),(math.cos(a)*.38*s,math.sin(a)*.38*s,0),.09*s,t,.03)
    B=[((0,0,2.35*s),(1.05*s,1.05*s,.9*s)),((-.6*s,-.35*s,1.95*s),(.7*s,.7*s,.6*s)),((.65*s,-.3*s,1.95*s),(.7*s,.7*s,.6*s)),((0,.6*s,2.*s),(.7*s,.7*s,.6*s)),((0,-.6*s,1.8*s),(.6*s,.6*s,.5*s)),((.1*s,0,2.95*s),(.65*s,.65*s,.5*s))]
    foliage(B,cols,1500,.17*s,rng)
    if fruit:
        for i in range(26):
            c,r=rng.choice(B); a=rng.uniform(-2.2,.7); e=rng.uniform(-.5,.7); d=(math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)); ball(tuple(c[k]+d[k]*r[k]*1.08 for k in range(3)),.125*s,M(fruit,.3,.08),2)
def T(n,cols,fruit=None,s=1.,seed=1): ITEMS[n]=((lambda:tree(cols,fruit,s,seed)),6,1.9,{})
T('tree_oak',GREEN,None,1.15,2); T('tree_apple',['#2f7a22','#4a9c2a','#69b636','#8fd04a'],'#f0392b',1.,3); T('tree_orange',['#2c7a30','#3f9a38','#5fb844','#8fd45a'],'#ff9a1f',.95,4); T('tree_lemon',['#3a8a2a','#5aa832','#84c840','#b4e060'],'#ffe03a',.95,5)
T('tree_autumn',['#b8501f','#dc7a24','#f29c34','#ffc65a'],None,1.05,6); T('tree_cherry',['#c9608f','#e88ab4','#f7b0d0','#ffd6e8'],None,1.05,7); T('tree_blue',['#1f6a5a','#2f8a6a','#4aa87a','#7ac89a'],'#4a6af0',.95,8)
def pine(snow=False,s=1.,seed=1):
    rng=R(seed); rod((0,0,0),(0,0,.8*s),.18*s,wood('#7a4a2a'))
    cols=['#1f6040','#2c7c4c','#43995a','#68b870']; vs=[];B=[]
    for i in range(5):
        r=(1.15-.21*i)*s; z=(.65+.55*i)*s; cyl((0,0,z),r*.92,.8*s,M(cols[0],.8,.1),.08,20)
        n=int(170*r); 
        for j in range(9):
            a=j*.7+i*.4; B.append(((math.cos(a)*r*.62,math.sin(a)*r*.62,z+.2*s),(r*.42,r*.42,.24*s)))
    leaves(B,cols if not snow else cols[1:]+['#ffffff','#ffffff'],1700,.15*s,rng,up=.1 if not snow else .5); ball((0,0,3.45*s),(.12,.12,.35),M(cols[2] if not snow else '#ffffff'))
ITEMS['tree_pine']=((lambda:pine(False,1.1)),6,1.9,{}); ITEMS['tree_pine_snow']=((lambda:pine(True,1.1)),6,1.9,{})
def bush(cols,dots=None,s=1.,seed=1):
    rng=R(seed); B=[((0,0,.42*s),(.62*s,.58*s,.5*s)),((-.5*s,-.1,.3*s),(.42*s,.42*s,.36*s)),((.48*s,-.12,.3*s),(.44*s,.42*s,.36*s))]; foliage(B,cols,520,.13*s,rng)
    if dots:
        for i in range(20): c,r=rng.choice(B); a=rng.uniform(-2.4,.8); e=rng.uniform(-.1,1.); d=(math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)); ball(tuple(c[k]+d[k]*r[k]*1.06 for k in range(3)),.085*s,M(rng.choice(dots),.4,.05),2)
for n,c,d,sd in[('bush_green',GREEN,None,1),('bush_flower',GREEN,['#ff7ab8','#ffffff'],2),('bush_berry',['#2f7a2a','#459a34','#66b444','#92d05c'],['#e8324a'],3),('bush_blue',['#2a7050','#3a8f5a','#58ac6a','#86cc8a'],['#4a5fe8','#6a4fe0'],4)]: ITEMS[n]=((lambda c=c,d=d,sd=sd:bush(c,d,1.1,sd)),4,.4,{})
def rock(s,seed,n=3):
    rng=R(seed)
    for i in range(n):
        o=ball((rng.uniform(-.5,.5)*s*(i>0),rng.uniform(-.4,.4)*s*(i>0),.22*s),(.55*s/(1+i*.45),.45*s/(1+i*.45),.42*s/(1+i*.4)),M('#aaa39a',.9,.22,2,bump=.3),2,rot=(rng.random(),rng.random(),rng.random()*3))
        for p in o.data.polygons: p.use_smooth=False
        for v in o.data.vertices: v.co*=rng.uniform(.88,1.12)
        b=o.modifiers.new('b','BEVEL'); b.width=.08; b.segments=2
ITEMS['rock_a']=((lambda:rock(1.3,1)),4,.4,{}); ITEMS['rock_b']=((lambda:rock(.8,5,2)),4,.4,{})
@item('stump',4,.4)
def _(): 
    cyl((0,0,0),.42,.5,wood('#8a5530'),.36); cyl((0,0,.49),.34,.04,M('#e0b27a',.8,.2,8)); [ring((0,0,.53),r,.012,M('#b07a44')) for r in(.1,.2,.28)]
    [rod((0,0,.12),(math.cos(a)*.7,math.sin(a)*.7,0),.13,wood('#8a5530'),.04) for a in(.3,1.9,3.6,5.1)]; grass(.3,-.4,.35,40,R(1))
@item('weeds',5,.4)
def _():
    rng=R(3); vs=[]
    for c in[(0,0),(.7,-.3),(-.7,.2),(.1,-.8),(-.3,.7)]: foliage([((c[0],c[1],.18),(.42,.4,.3))],['#5a7a24','#7a9a30','#9ab83c','#b8cc58'],170,.15,rng)
    for i in range(9): flower((rng.uniform(-1,1),rng.uniform(-.9,.8),.2),rng.choice(['#ffe14d','#fff']) if 0 else '#ffe14d',rng,.35)
@item('planks',5,.4)
def _():
    rng=R(4)
    for i in range(7): box((rng.uniform(-.5,.5),rng.uniform(-.5,.5),.08+i*.1),(1.7,.24,.09),woodx(rng.choice(['#a5714a','#8f6a4c','#b8895c'])),.02,rot=(rng.uniform(-.1,.1),rng.uniform(-.12,.12),rng.random()*3))
    box((.9,-.3,.3),(.6,.6,.6),wood('#a5714a'),.03); grass(-.6,-.6,.5,60,rng)
@item('sign',4,.8)
def _(): 
    for x in(-.5,.5): box((x,0,.6),(.13,.13,1.2),wood('#8a5a34'),.03)
    box((0,-.09,.95),(1.5,.1,.75),woodx('#e0a860'),.05); box((0,-.15,.95),(1.3,.03,.55),M('#fff1d0',.7),.02); grass(0,-.1,.6,60,R(1))
# ---- звери: смотрят вдоль -y+x, вправо-вниз (направление +x)
def quad(body,leg,L=.62,W=.36,H=.5,zl=.42,hoof='#5a4030',lx=.4):
    for x in(-1,1):
        for y in(-1,1): rod((x*lx,y*W*.55,0),(x*lx,y*W*.55,zl+.1),.1,leg,.12); cyl((x*lx,y*W*.55,0),.115,.1,M(hoof))
@item('cow',4,.9)
def _():
    w=M('#fffaf2',.6,.04); k=M('#4a3a40',.6,.1); p=M('#ffb0b8',.5,.05)
    with group((0,0,0),-.0,1.15):
        quad(w,w,.62,.42,.5,.5,lx=.46)
        ball((0,0,.88),(.78,.46,.46),w)
        for c,r in[((-.35,-.33,1.),(.3,.18,.24)),((.25,-.38,.82),(.2,.12,.18)),((-.2,.2,1.22),(.3,.25,.15)),((.35,.1,1.24),(.2,.22,.12))]: ball(c,r,k)
        ball((-.15,0,.5),(.22,.2,.13),p); ball((.82,-.02,1.28),(.31,.31,.33),w); ball((1.04,-.02,1.13),(.24,.29,.2),p); [ball((1.25,-.02+s*.11,1.16),(.03,.045,.05),M('#8a4a50')) for s in(-1,1)]
        eyes((1.05,-.02,1.4),(1,-.25,0),.09,.14); ball((.8,.26,1.42),(.18,.12,.12),k)
        for s in(-1,1): ball((.72,-.02+s*.38,1.38),(.07,.2,.1),k if s>0 else w,rot=(s*.3,0,0)); rod((.75,-.02+s*.16,1.52),(.78,-.02+s*.27,1.76),.055,M('#e8d2a8'),.02)
        ring((.62,0,1.02),.27,.045,M('#c9367a'),rot=(0,1.1,0)); ball((.84,0,.78),.1,M('#ffd23f',.25,0,metal=.6)); rod((-.76,0,1.),(-.95,0,.6),.03,w); ball((-.96,0,.55),(.07,.07,.12),k)
@item('sheep',3.4,.7)
def _():
    d=M('#5a4a5a',.6,.05); wl=M('#fffaf0',.95,.06,6,bump=.4); rng=R(2); quad(d,d,.5,.34,.4,.34,lx=.3); ball((0,0,.66),(.56,.4,.38),wl)
    for i in range(60):
        v=Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(.2,1))).normalized(); ball((v.x*.54,v.y*.4,.66+v.z*.36),.14,wl,2)
    ball((.62,0,.86),(.23,.19,.22),d); eyes((.77,0,.93),(1,0,0),.06,.09); [ball((.55,s*.25,.88),(.07,.15,.06),d,rot=(s*-.4,0,0)) for s in(-1,1)]; [ball((.52+rng.uniform(-.08,.08),rng.uniform(-.12,.12),1.06),.12,wl,2) for _ in range(6)]
@item('pig',3.4,.6)
def _():
    p=M('#ff9fb2',.5,.06); d=M('#f27f98',.5,.05); quad(p,p,.5,.36,.4,.28,'#c9607a',.32); ball((0,0,.56),(.62,.43,.4),p); ball((.55,0,.72),(.32,.32,.3),p); cyl((.86,0,.68),.15,.14,d,rot=(0,math.pi/2,0)); [ball((.94,s*.055,.69),(.02,.03,.045),M('#a8405a')) for s in(-1,1)]
    eyes((.77,0,.83),(1,0,0),.06,.13); [poly([(-.1,-.03,0),(.1,-.03,0),(.05,-.03,.24),(-.1,.05,0),(.1,.05,0),(.05,.05,.24)],[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(0,2,5,3)],d,.03,loc=(.5,s*.2,.95),rot=(s*-.3,.3,0)) for s in(-1,1)]; ring((-.66,0,.68),.09,.03,p,rot=(1.57,0,0),arc=.85)
@item('dog',3.2,.6)
def _():
    c=M('#e09a4a',.7,.08); w=M('#fff3dc',.7,.04); b=M('#8a5530',.7,.06); quad(c,c,.4,.24,.3,.32,'#fff3dc',.26); ball((0,0,.52),(.44,.26,.26),c); ball((.2,0,.48),(.26,.22,.24),w); ball((.42,0,.86),(.29,.28,.28),c); ball((.63,0,.77),(.17,.17,.13),w); ball((.78,0,.83),.06,M('#2a1a12',.2)); eyes((.64,0,.95),(1,0,0),.065,.11); [ball((.36,s*.29,.83),(.1,.07,.22),b,rot=(s*.2,0,0)) for s in(-1,1)]; ring((.28,0,.67),.2,.04,M('#e23b3b'),rot=(0,.5,0)); rod((-.42,0,.6),(-.65,0,.88),.06,c,.035); ball((.72,0,.66),(.06,.06,.04),M('#ff6f8e'))
ITEMS['hen']=((lambda:hen((0,0,0),0,1.15)),2.6,.4,{}); ITEMS['hen_brown']=((lambda:hen((0,0,0),0,1.15,False,'#d98a4a')),2.6,.4,{}); ITEMS['rooster']=((lambda:hen((0,0,0),0,1.4,True,'#f2a04a')),3,.5,{})
@item('duck',2.4,.3,catch=False)
def _():
    y=M('#ffd93b',.6,.06); ball((0,0,.16),(.38,.25,.2),y); ball((-.34,0,.26),(.14,.12,.1),y); ball((.27,0,.45),.19,y); ball((.47,0,.42),(.12,.09,.04),M('#ff8a1f')); eyes((.4,0,.51),(1,0,0),.045,.09); [ball((-.04,s*.23,.2),(.22,.06,.13),M('#f2b81f',.6)) for s in(-1,1)]
# ---- грядки 3.6×2.8: ряды вдоль x
def plot(fn,seed,dx=.52,rows=5,W=3.6,D=2.9,soil='#7a4a28'):
    rng=R(seed); box((0,0,.03),(W+.25,D+.25,.12),M(soil,.95,.3,4,bump=.5),.05)
    for j in range(rows):
        y=-D/2+D*(j+.5)/rows; ball((0,y,.06),(W/2,.21,.14),M(shade(soil,.07),.95,.35,7,bump=.6))
        for i in range(int(W/dx)): fn((-W/2+dx*(i+.5)+rng.uniform(-.05,.05),y+rng.uniform(-.04,.04),.14),rng)
def blade(p,a,L,h,col,w=.05,droop=.5):
    v=[];f=[]; c,s=math.cos(a),math.sin(a)
    for k in range(6):
        t=k/5; r=L*t; z=h*math.sin(t*2.2)/1.0-droop*t*t*L*.4; ww=w*(1-t)**.6+.004; v+=[(p[0]+c*r-s*ww,p[1]+s*r+c*ww,p[2]+z),(p[0]+c*r,p[1]+s*r,p[2]+z-.02),(p[0]+c*r+s*ww,p[1]+s*r-c*ww,p[2]+z)]
    for k in range(5): f+=[(k*3,k*3+1,k*3+4,k*3+3),(k*3+1,k*3+2,k*3+5,k*3+4)]
    poly(v,f,M(col,.5,.06),0)
def corn(p,rng):
    h=rng.uniform(1.15,1.4); rod(p,(p[0],p[1],p[2]+h),.045,M('#5fa832'),.03,8)
    for i in range(7): blade((p[0],p[1],p[2]+.1+h*.8*i/7),i*2.4+rng.random(),.5,.24,rng.choice(['#4f9e2a','#6cba38','#85cc48']),.06)
    a=rng.uniform(-1.6,-.2)
    for s in(0,1): q=(p[0]+math.cos(a+s*1.5)*.11,p[1]+math.sin(a+s*1.5)*.11-.02,p[2]+h*(.55+.2*s)); ball(q,(.085,.085,.21),M('#ffd23a',.45,.18,26,bump=.5),2); ball((q[0],q[1]+.02,q[2]-.12),(.1,.1,.15),M('#8ac84a'),2)
    for i in range(4): blade((p[0],p[1],p[2]+h),i*1.6,.16,.22,'#e8c860',.018)
def wheat(p,rng):
    for i in range(4):
        x,y=p[0]+rng.uniform(-.15,.15),p[1]+rng.uniform(-.12,.12); h=rng.uniform(.75,1.); t=(x+rng.uniform(-.08,.12),y-.05,p[2]+h); rod((x,y,p[2]),t,.016,M('#d9a83a'),n=5)
        for k in range(4): ball((t[0],t[1],t[2]+k*.075-.05),(.062-.008*k,.062-.008*k,.06),M('#f7c93f' if k%2 else '#ffdc66',.6,.05),1)
def cabbage(p,rng):
    ball((p[0],p[1],p[2]+.17),.17,M('#b8e07a',.6,.12,5),2)
    for r,z,n,c in((.3,.1,7,'#5fae3a'),(.22,.2,6,'#86cc58')):
        for i in range(n): a=i*6.28/n+rng.random()*.3; ball((p[0]+math.cos(a)*r*.75,p[1]+math.sin(a)*r*.75,p[2]+z),(.15,.13,.05),M(c,.55,.1,6),2,rot=(math.sin(a)*.7,-math.cos(a)*.7,0))
def carrot(p,rng):
    cyl((p[0],p[1],p[2]-.06),.085,.16,M('#ff8a1f',.5,.08),.1)
    for i in range(9): blade((p[0],p[1],p[2]+.08),i*.7+rng.random(),.24,.32,rng.choice(['#3f9e34','#5fbe44','#7ad054']),.035)
def pumpkin(p,rng,s=1.):
    foliage([((p[0]+.05,p[1]+.1,p[2]+.06),(.3,.22,.14))],GREEN[1:4],50,.12,rng) if s==1 else None
    for i in range(8): a=i*math.pi/4; ball((p[0]+math.cos(a)*.12*s,p[1]-.05+math.sin(a)*.12*s,p[2]+.19*s),(.13*s,.13*s,.19*s),M('#ff8a1f' if i%2 else '#ff9c34',.4,.08),2)
    rod((p[0],p[1]-.05,p[2]+.33*s),(p[0]+.05*s,p[1]-.05,p[2]+.5*s),.035*s,M('#4f8a2f'))
def straw(p,rng):
    foliage([((p[0],p[1],p[2]+.12),(.24,.22,.16))],GREEN[1:4],60,.1,rng)
    for i in range(5): a=rng.uniform(-2.3,.7); ball((p[0]+math.cos(a)*.24,p[1]+math.sin(a)*.22,p[2]+.1+rng.random()*.1),(.065,.065,.085),M('#f0304a',.3,.1,20),2)
def sunfl(p,rng):
    h=rng.uniform(1.0,1.3); rod(p,(p[0],p[1],p[2]+h),.04,M('#5fa832'),n=8); [ball((p[0]+math.cos(a)*.17,p[1]+math.sin(a)*.17,p[2]+h*z),(.16,.09,.03),M('#5fb03a'),2,rot=(0,-.3,a)) for a,z in((0.3,.35),(2.8,.5),(-1.2,.6))]
    with group((p[0]+.05,p[1]-.05,p[2]+h),euler=(math.pi/2*.72,0,math.pi/4)):
        for i in range(14): a=i*math.pi/7; ball((math.cos(a)*.22,math.sin(a)*.22,0),(.11,.055,.025),M('#ffc21f' if i%2 else '#ffd84a',.5,.03),1,rot=(0,0,a))
        ball((0,0,.02),(.15,.15,.07),M('#7a4420',.8,.25,30,bump=.4),2)
def mush(p,rng,s=1.):
    k=rng.uniform(.8,1.2)*s; cyl(p,.075*k,.24*k,M('#fff3dc'),.065*k); c=rng.choice(['#a65bff','#8a5bff','#c07aff']); ball((p[0],p[1],p[2]+.25*k),(.21*k,.21*k,.16*k),M(c,.4,.08),2); [ball((p[0]+math.cos(a)*.14*k,p[1]+math.sin(a)*.14*k,p[2]+.35*k),(.035*k,)*3,M('#fff6c8'),1) for a in(-.8,-2,.6)]
def lav(p,rng):
    for i in range(6): x,y=p[0]+rng.uniform(-.15,.15),p[1]+rng.uniform(-.1,.1); h=rng.uniform(.4,.6); rod((x,y,p[2]),(x,y,p[2]+h),.014,M('#5fa050'),n=5); [ball((x,y,p[2]+h-.12+k*.06),.045-.005*k,M(rng.choice(['#9a6af0','#b48aff'])),1) for k in range(4)]
def winter(p,rng):
    foliage([((p[0],p[1],p[2]+.1),(.25,.23,.18))],['#4a9a8a','#7ac0b4','#d8f0f4','#ffffff'],80,.12,rng); ball((p[0],p[1]-.05,p[2]+.18),.12,M('#dff4ff',.4,.05),2)
for n,f,dx,rw,so in[('corn',corn,.45,5,0),('wheat',wheat,.27,7,0),('cabbage',cabbage,.72,4,0),('carrot',carrot,.45,5,0),('pumpkin',pumpkin,.72,4,0),('strawberry',straw,.6,5,0),('sunflower',sunfl,.5,5,0),('mushroom',mush,.45,5,0),('lavender',lav,.4,6,0),('winter',winter,.72,4,0)]:
    ITEMS['crop_'+n]=((lambda f=f,dx=dx,rw=rw:plot(f,7,dx,rw)),7,.6,{})
# ---- вещи
@item('haystack',5,.7)
def _():
    rng=R(1)
    def bale(c,r=0): 
        with group(c,r): box((0,0,.27),(1.1,.62,.54),M('#f0c23f',.95,.28,9,bump=.7,grain=(1,5,5)),.08); [box((x,0,.27),(.05,.65,.57),M('#b8562a'),.02) for x in(-.28,.28)]
    bale((-.55,0,0)); bale((.6,.05,0)); bale((-.5,.68,0),.05); bale((.62,.7,0)); bale((0,.3,.54),.12); [blade((rng.uniform(-1.1,1.1),rng.uniform(-.6,-.35),0),rng.random()*6,.2,.08,'#f2cc55',.015) for _ in range(30)]
def crate(p,s=.62,r=0,fill=None):
    w=wood('#c98d4e'); 
    with group(p,r):
        box((0,0,s/2),(s*.92,s*.92,s*.9),M('#8a5a30',.8,.2),.01)
        for f in range(2):
            with group((0,0,0),f*math.pi/2):
                for k in range(3): box((0,-s/2,s*(.18+.32*k)),(s,.05,s*.26),woodx('#c98d4e'),.015)
                for x in(-1,1): box((x*s*.44,-s/2-.03,s/2),(.1*s/.62,.05,s),w,.015)
        if fill: 
            rng=R(2); [ball((rng.uniform(-.2,.2)*s/.62,rng.uniform(-.2,.2)*s/.62,s*.95+rng.random()*.06),.11,M(fill,.4,.1),2) for _ in range(12)]
        else: 
            for k in range(4): box((0,-s*.36+k*s*.24,s*.97),(s,s*.22,.05),woodx('#d99d5e'),.015)
@item('crates',4,.6)
def _(): crate((0,0,0),.8); crate((.95,-.1,0),.7,.25); crate((.35,-.0,.8),.6,.4); crate((.2,-.95,0),.6,.1,'#e8352b')
def barrel(p,fill='#4cb8ff',h=.95):
    with group(p): 
        cyl((0,0,0),.33,h/2,wood('#a5642f'),.42,20); cyl((0,0,h/2),.42,h/2,wood('#a5642f'),.34,20); [ring((0,0,z),r,.03,M('#6b7080',.4,.05,metal=.7)) for z,r in((.17,.375),(.78,.375))]; cyl((0,0,h-.01),.29,.03,M(fill,.1,.05))
@item('barrels',4,.6)
def _(): barrel((0,0,0)); barrel((.85,.15,0),'#7a4a28'); barrel((.35,-.7,0),'#e8352b')
@item('stall',7,1.5)
def _():
    rng=R(1); w=wood('#b8743c')
    for x in(-1.3,1.3):
        for y,h in((-.8,2.1),(.7,2.7)): rod((x,y,0),(x,y,h),.07,w)
    for i in range(8): box((-1.4+i*.4,-.2,2.52),(.39,2.2,.08),M('#ffffff' if i%2 else '#ff8a3a',.7,.04),.02,rot=(.37,0,0)); ball((-1.4+i*.4,-1.24,2.03),(.195,.05,.16),M('#ffffff' if i%2 else '#ff8a3a',.7,.04),2)
    box((0,-.35,.5),(2.7,1.,1.),w,.04); planks(2.7,1.,0,1.,M('#7a4a28'),.34,(0,-.35)); 
    for i,c in enumerate(['#e8352b','#ffb21f','#6cba38','#a65bff']):
        with group((-.98+i*.66,-.45,1.02),euler=(.25,0,0)): box((0,0,.08),(.6,.85,.18),woodx('#d99d5e'),.02); [ball((rng.uniform(-.2,.2),rng.uniform(-.32,.32),.2+rng.random()*.05),.1,M(c,.35,.1),2) for _ in range(16)]
    pumpkin((1.75,-.8,0),rng,1.6); pumpkin((1.65,-.15,0),rng,1.2); crate((-1.8,-.6,0),.6,.2,'#ffd23f')
@item('truck',8,.9)
def _():
    b=M('#f2b01f',.3,.04); d=M('#3a3a44',.8,.05); ch=M('#e8ecf2',.2,0,metal=.8); g=M('#bfeaff',.08,.05,emit=.1)
    box((0,0,.62),(3.7,1.5,.22),d,.05); box((1.35,0,.95),(1.15,1.42,.62),b,.2); box((.25,0,1.0),(1.3,1.55,.85),b,.16); box((.22,0,1.66),(1.05,1.36,.72),b,.2); box((.22,0,1.7),(.75,1.4,.46),g,.08); box((.4,0,1.7),(.76,1.18,.46),g,.06)
    for y in(-1,1): box((-1.15,y*.74,1.),(1.6,.1,.62),b,.04)
    box((-1.93,0,1.),(.1,1.5,.62),b,.04); box((-1.15,0,.76),(1.6,1.45,.08),wood('#a5642f'),.01)
    for i,c in enumerate(['#e8352b','#ff8a1f','#6cba38']):
        rng=R(i); [ball((-1.65+i*.5+rng.uniform(-.2,.2),rng.uniform(-.55,.55),.98+rng.random()*.28),.16,M(c,.4,.1),2) for _ in range(16)]
    for x in(-1.2,1.3):
        for y in(-1,1): 
            cyl((x,y*.74,.4),.4,.28,M('#2f2f38',.85,.05),rot=(math.pi/2,0,0),n=32); cyl((x,y*.86,.4),.2,.1,ch,rot=(math.pi/2,0,0)); 
            ring((x,y*.76,.42),.46,.09,b,rot=(math.pi/2,0,0),arc=.5)
    box((1.98,0,.6),(.12,1.5,.18),ch,.05); box((1.93,0,.95),(.06,.8,.36),ch,.04); [ball((1.93,y*.56,.98),(.07,.14,.14),M('#fff3b0',.2,0,emit=.8),2) for y in(-1,1)]
@item('tractor',7,1.1)
def _():
    b=M('#e2574a',.3,.04); d=M('#2f2f38',.85,.06); y=M('#fff1d6',.4,.03)
    box((.75,0,1.),(1.7,.8,.66),b,.14); box((1.62,0,.98),(.06,.66,.5),M('#3a3a44'),.03); [ball((1.62,s*.25,1.18),(.06,.1,.1),M('#fff3b0',.2,0,emit=.8),2) for s in(-1,1)]; box((-.45,0,.85),(1.3,1.0,.5),b,.1)
    for x in(-.98,.05):
        for s in(-1,1): rod((x,s*.52,1.),(x,s*.5,2.25),.05,b)
    box((-.46,0,2.32),(1.45,1.35,.13),y,.06); box((-.72,0,1.25),(.45,.55,.14),d,.05); box((-.95,0,1.5),(.12,.55,.5),d,.05); rod((.0,0,1.1),(-.2,0,1.45),.03,d); ring((-.22,0,1.47),.17,.03,d,rot=(0,-.5,0)); rod((1.1,.25,1.3),(1.1,.25,2.),.06,M('#8d93a5',.4,0,metal=.6))
    for x,r,w in((-.75,.72,.4),(1.25,.4,.28)):
        for s in(-1,1):
            c=(x,s*.72,r); cyl(c,r,w,d,rot=(math.pi/2,0,0),n=36,bevel=.07); cyl((x,s*(.72+w/2),r),r*.55,.06,y,rot=(math.pi/2,0,0)); cyl((x,s*(.75+w/2),r),r*.18,.08,b,rot=(math.pi/2,0,0))
            for k in range(14): a=k*math.pi/7; box((x+math.cos(a)*r,s*.72,r+math.sin(a)*r),(.09,w*.9,.09),d,.02,rot=(0,-a,0))
@item('cart',5,.7)
def _():
    w=wood('#b8743c'); box((0,0,.72),(1.7,1.,.1),w,.03); [box((0,s*.5,.92),(1.75,.08,.34),woodx('#c98d4e'),.02) for s in(-1,1)]; [box((s*.86,0,.92),(.08,1.,.34),woodx('#c98d4e'),.02) for s in(-1,1)]; [rod((.8,s*.4,.7),(2.,s*.3,.35),.045,w) for s in(-1,1)]
    for s in(-1,1): 
        ring((-.1,s*.62,.5),.44,.06,w,rot=(math.pi/2,0,0)); [rod((-.1,s*.62,.5),(-.1+math.cos(a)*.42,s*.62,.5+math.sin(a)*.42),.03,w) for a in np.arange(8)*math.pi/4]; ball((-.1,s*.66,.5),.09,M('#6b7080',.4,0,metal=.7))
    rng=R(1); leaves([((0,0,.95),(.8,.45,.2))],GREEN[1:4],150,.13,rng); [flower((rng.uniform(-.75,.75),rng.uniform(-.42,.42),.95),rng.choice(['#ff5c9a','#ffffff','#ffc928','#a65bff']),rng,.25) for _ in range(26)]
@item('flowers',5,.3)
def _(): 
    rng=R(1); [ball((math.cos(a)*1.05,math.sin(a)*.8,.06),(.17,.15,.13),M(rng.choice(['#b9b2a6','#a59d92','#cfc8ba']),.85,.12,4,bump=.2),2) for a in np.arange(20)*math.pi/10]; flowerbed(0,0,.92,.68,rng,34)
@item('bench',4,.6)
def _():
    m=M('#4a5068',.4,.05,metal=.4); [rod((x,y,0),(x,y,.5 if y<0 else 1.15),.045,m) for x in(-.75,.75) for y in(-.25,.25)]; [box((0,-.28+k*.17,.52),(1.8,.14,.07),woodx('#e08a3f'),.03) for k in range(4)]; [box((0,.26,.75+k*.2),(1.8,.07,.15),woodx('#e08a3f'),.03) for k in range(2)]
@item('scarecrow',5,1.2)
def _():
    w=wood('#8a5a34'); rod((0,0,0),(0,0,1.9),.06,w); rod((-.85,0,1.5),(.85,0,1.5),.05,w); h=M('#f2cc55',.9,.2,8)
    with group((0,0,0),.6):
        ball((0,0,1.22),(.33,.24,.42),M('#3f7fd0',.8,.1)); [rod((s*.2,0,1.5),(s*.8,0,1.48),.14,M('#3f7fd0',.8,.1),.12) for s in(-1,1)]; box((.05,-.24,1.1),(.2,.03,.2),M('#ffc93a'),.01,rot=(0,.2,0))
        ball((0,0,1.95),(.27,.26,.27),M('#f0d6a0',.9,.1,8)); cyl((0,0,2.1),.5,.05,M('#c98a3a',.9,.2),.48); cyl((0,0,2.13),.28,.35,M('#c98a3a',.9,.2),.14); ring((0,0,2.17),.27,.035,M('#d0402f')); [ball((s*.1,-.24,1.99),.04,M('#2a1a12')) for s in(-1,1)]; ball((0,-.27,1.9),(.04,.07,.04),M('#ff8a1f'))
        for s in(-1,1): [blade((s*.88,0,1.48),(0 if s>0 else math.pi)+k*.35-.6,.22,.03,'#f2cc55',.025) for k in range(5)]
        [blade((math.cos(a)*.15,math.sin(a)*.15,.85),a,.2,-.1,'#f2cc55',.03) for a in np.arange(9)*.7]
@item('lantern',4,1.1)
def _():
    m=M('#4a3f6a',.4,.05,metal=.3); cyl((0,0,0),.18,.16,m,.12); rod((0,0,0),(0,0,1.9),.05,m); rod((0,0,1.85),(.42,0,1.95),.035,m); box((.42,0,1.68),(.24,.24,.32),M('#ffe48a',.2,0,emit=1.6),.04); cyl((.42,0,1.84),.21,.16,m,.04,4,bevel=.01); box((.42,0,1.5),(.27,.27,.05),m,.01); flowerbed(0,0,.4,.35,R(2),9)
@item('well',5,1.2)
def _():
    rng=R(2)
    for z in range(3): 
        for i in range(12): a=i*math.pi/6+z*.26; ball((math.cos(a)*.72,math.sin(a)*.72,.17+z*.26),(.22,.17,.15),M(rng.choice(['#b9b2a6','#a59d92','#cfc8ba']),.85,.12,4,bump=.2),2,rot=(0,0,a+1.57))
    cyl((0,0,0),.62,.62,M('#3f8fd0',.1,.1)); ring((0,0,.85),.72,.1,M('#cfc8ba',.8,.1,4)); [rod((s*.8,0,0),(s*.8,0,2.1),.07,wood('#8a5a34')) for s in(-1,1)]; rod((-.95,0,1.65),(1.,0,1.65),.07,wood('#a5642f')); rod((0,0,1.65),(0,0,1.15),.02,M('#e8d3a6')); cyl((0,0,.95),.13,.25,wood('#c98d4e'),.17); gable(1.8,1.3,2.05,.65,M('#d9573f',.6,.18,3,bump=.1),.15,.12,4,None,'x')
@item('statue',5,1.4)
def _():
    s=M('#dcd5ca',.75,.12,3,bump=.1); cyl((0,0,0),.95,.22,s,n=8); cyl((0,0,.22),.7,.2,s,n=8); cyl((0,0,.4),.52,.9,s,.42,8); cyl((0,0,1.3),.6,.14,s,n=8); star((0,0,2.15),.78,M('#ffc21f',.18,.06,metal=.55),.26); flowerbed(-.75,-.75,.45,.3,R(1),8); flowerbed(.8,-.8,.45,.3,R(2),8)
@item('doghouse',4,.6)
def _():
    box((0,0,.45),(1.1,1.2,.9),wood('#d9a45c'),.03); gable_wall(1.1,1.2,.9,.5,wood('#d9a45c'),'y'); gable(1.1,1.2,.9,.5,M('#4d82cf',.6,.15,3),.15,.1,3,None,'y'); box((0,-.61,.35),(.5,.04,.6),M('#3a2012'),.1); ball((0,-.61,.65),(.25,.03,.2),M('#3a2012'),2); cyl((.75,-.6,0),.2,.12,M('#e23b3b'),.24)
@item('balloon',7,2.6,catch=False)
def _():
    cols=['#ff5c6e','#ffd23f','#ff9f3a','#fff6e2']; n=16; m=14
    for i in range(n):
        v=[];f=[]
        for k in range(m+1):
            t=k/m; th=t*math.pi*.86; r=1.7*math.sin(th)*(1+.02); z=3.9+1.8*math.cos(th) if True else 0
            for j in(0,.5,1): a=(i+j)*2*math.pi/n; rr=r*(1.05 if j==.5 else 1); v.append((math.cos(a)*rr,math.sin(a)*rr,z))
        for k in range(m): f+=[(k*3,k*3+1,k*3+4,k*3+3),(k*3+1,k*3+2,k*3+5,k*3+4)]
        poly(v,f,M(cols[i%4],.45,.03),0)
    box((0,0,.45),(.85,.85,.65),woodx('#b8743c'),.06); [ring((0,0,z),.6,.05,wood('#8a5a34'),n=4) for z in()]; box((0,0,.79),(.96,.96,.1),wood('#8a5a34'),.04)
    [rod((x*.38,y*.38,.8),(x*.55,y*.55,2.35),.018,M('#8a5a34'),n=6) for x in(-1,1) for y in(-1,1)]; ball((0,0,1.35),(.1,.1,.18),M('#ffb21f',.3,0,emit=2)); [ball((x*.45,-.46,.35),(.12,.08,.17),M('#e8d3a6',.9),2) for x in(-.6,.6)]
@item('rainbow',14,2.4)
def _():
    for i,c in enumerate(['#ff4d5e','#ff9f2a','#ffe03a','#5fd34a','#45b4ff','#a65bff']): ring((0,0,0),4.6-i*.3,.17,M(c,.4,.0,emit=.25),rot=(math.pi/2,0,math.pi/4),arc=.5,n=96)
    w=M('#ffffff',.9,.02,emit=.25); rng=R(1)
    for s in(-1,1): [ball((s*3.85*.707+rng.uniform(-.7,.7),s*3.85*.707+rng.uniform(-.7,.7),rng.uniform(.25,.6)),rng.uniform(.4,.65),w) for _ in range(9)]
@item('pond',11,0)
def _():
    rng=R(5); N=40; pr=[2.55+.35*math.sin(3*a+1)+.25*math.sin(2*a) for a in np.arange(N)*2*math.pi/N]
    def lay(k,z,mat): poly([(math.cos(i*2*math.pi/N)*pr[i]*k*1.15,math.sin(i*2*math.pi/N)*pr[i]*k*.85,z) for i in range(N)],[tuple(range(N))],mat,0)
    lay(1.12,.012,M('#d8b878',.95,.2,3)); lay(1.0,.03,M('#2f9fe0',.06,.22,.8,emit=.08)); lay(.72,.035,M('#4fc0f4',.05,.2,1.2,emit=.1))
    for i in range(0,N): 
        if rng.random()<.62: ball((math.cos(i*2*math.pi/N)*pr[i]*1.2,math.sin(i*2*math.pi/N)*pr[i]*.9,.08),(rng.uniform(.16,.3),rng.uniform(.14,.24),.16),M(rng.choice(['#b9b2a6','#a59d92','#cfc8ba']),.85,.12,4,bump=.2),2,rot=(0,0,rng.random()*3))
    for p in[(1.2,-1.1),(1.7,-.6),(-1.5,.7)]: cyl((*p,.04),.32,.03,M('#4fa83a',.5,.1),n=20); 
    [ball((1.2+math.cos(a)*.1,-1.1+math.sin(a)*.1,.15),(.09,.06,.09),M('#ff9ecb'),2) for a in np.arange(6)]
    for b in[(-2.4,-1.),(2.1,1.6),(-1.9,1.6)]:
        for i in range(9): x,y=b[0]+rng.uniform(-.3,.3),b[1]+rng.uniform(-.25,.25); h=rng.uniform(.7,1.2); rod((x,y,0),(x+.05,y,h),.02,M('#5fa040'),n=5); ball((x+.05,y,h),(.05,.05,.15),M('#8a5530'),1) if i%2 else None
@item('snowman',4,.9)
def _():
    w=M('#ffffff',.8,.03); ball((0,0,.42),.48,w); ball((0,0,1.05),.35,w); ball((0,0,1.52),.26,w); eyes((.13,-.17,1.6),(1,-1,0),.04,.09); rod((.17,-.17,1.5),(.42,-.42,1.47),.05,M('#ff8a1f'),.01); ring((0,0,1.32),.24,.07,M('#e23b3b')); cyl((0,0,1.7),.34,.04,M('#3f5fa0')); cyl((0,0,1.72),.22,.3,M('#3f5fa0')); [ball((.24+.02*k,-.24-.02*k,1.15-k*.16),.035,M('#3a2a2a'),1) for k in range(2)]; [rod((s*.3,s*.3,1.1),(s*.65,s*.65,1.4),.025,wood('#7a4a2a')) for s in(-1,1)]
def fseg(ax,wire=False):
    m=wood('#c98a4e')
    a,b=((-1,0),(1,0)) if ax=='x' else ((0,-1),(0,1)); fence(a,b,m,.85,1.)
ITEMS['fence_x']=((lambda:fseg('x')),4,.4,{}); ITEMS['fence_y']=((lambda:fseg('y')),4,.4,{})
def wfence(ax):
    m=M('#ffffff',.5,.05); a,b=((-1,0),(1,0)) if ax=='x' else ((0,-1),(0,1)); d=Vector((b[0]-a[0],b[1]-a[1],0))
    for z in(.28,.6): box((0,0,z),(2,.06,.12) if ax=='x' else (.06,2,.12),m,.02)
    for i in range(6): p=(a[0]+d.x*(i+.5)/6,a[1]+d.y*(i+.5)/6); s=(.2,.07) if ax=='x' else (.07,.2); box((p[0],p[1],.42),(s[0],s[1],.84),m,.04); 
ITEMS['picket_x']=((lambda:wfence('x')),4,.4,{}); ITEMS['picket_y']=((lambda:wfence('y')),4,.4,{})
@item('trough',4,.4)
def _(): box((0,0,.3),(1.5,.6,.36),wood('#a5642f'),.04); box((0,0,.47),(1.3,.42,.05),M('#4cb8ff',.08,.1),.01); [box((x,0,.12),(.12,.7,.24),wood('#8a5a34'),.02) for x in(-.55,.55)]
@item('shelter',7,1.3)
def _():
    w=wood('#b8743c'); [rod((x,y,0),(x,y,1.7),.08,w) for x in(-1.2,1.2) for y in(-.8,.8)]; box((0,.8,.8),(2.4,.08,1.4),wood('#c98a4e'),.02); planks(2.4,1.6,.1,1.4,M('#8a5a34'),.3,(0,1.6),sides='-y'); box((-1.2,0,.8),(.08,1.6,1.4),wood('#b0703a'),.02); gable(2.6,1.9,1.7,.8,M('#cf4a35',.6,.18,3,bump=.1),.25,.14,5,None,'x'); gable_wall(2.6,1.7,1.7,.75,w,'x'); ball((0,.2,.1),(.9,.5,.2),M('#f2cc55',.95,.3,9,bump=.6))
@item('tufts',3,.1)
def _(): grass(0,0,.35,46,R(1))
@item('daisies',3,.2)
def _(): rng=R(2); grass(0,0,.45,46,rng); [flower((rng.uniform(-.45,.45),rng.uniform(-.4,.4),.02),rng.choice(['#ffffff','#ffffff','#ffe14d','#ff9ecb']),rng,.24) for _ in range(9)]
