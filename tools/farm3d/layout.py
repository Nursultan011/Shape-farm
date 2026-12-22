"""Раскладка фермы: дороги, участки, лес. Пишет scripts/ui/farm_layout.gd, маску земли и атлас спрайтов."""
import json,math,random,sys,os,glob,re
import numpy as np, cv2
from PIL import Image
G=os.path.abspath(os.path.join(os.path.dirname(__file__),'../../godot'))+'/'; ART=G+'art/farm/'; os.makedirs(ART+'buildings',exist_ok=True)
W,H=2600,4420
A,B=42.426,25.456
def P(c,gx,gy): return (c[0]+(gx-gy)*A, c[1]+(gx+gy)*B)
ZC=[(620,800),(1990,760),(600,2180),(2000,2140),(620,2990),(1990,2950),(610,3800),(2000,3760)]
YARD=(1300,1480)
# ---------- шаги зон: [спрайт, gx, gy] ; animals: [спрайт, x0,y0,x1,y1]
def pen(x0,y0,x1,y1,k='fence',gate=None):
    o=[]
    for x in np.arange(x0+1,x1,2): o+= [[k+'_x',x,y0],[k+'_x',x,y1]]
    for y in np.arange(y0+1,y1,2): o+= [[k+'_y',x0,y],[k+'_y',x1,y]]
    return [i for n,i in enumerate(o) if n!=gate]
PL1=(3.5,6.5); PL2=(-1.6,6.5); PEN=(4.6,-3,8.6,1)
Z=[
 {'tree':['tree_oak','tree_apple'],'steps':[
   [], [['crop_wheat',*PL1],['haystack',3.6,1.6]], pen(*PEN)+[['shelter',6.2,-1.9],['trough',7.6,.3]], [['barrels',-3.6,1.4],['house_1',-5.9,-.8]], [['crop_corn',*PL2],['flowers',7.2,6.4],['truck',7.2,3.4],['bush_flower',-7.6,1.4]]],
  'animals':{2:[['cow',5.2,-.9,8,.5],['cow',5.4,-.6,7.8,.2]]}},
 {'tree':['tree_cherry','bush_berry'],'steps':[
   [], [['crop_strawberry',*PL1],['trough',3.2,1.6]], pen(*PEN,'picket')+[['bush_berry',5.3,-2.2],['bush_berry',7.9,-2.3]], [['crates',-3.2,1.5],['house_0',-5.9,-.8]], [['crop_cabbage',*PL2],['flowers',7.2,6.4],['cart',-7.4,1.9],['bush_flower',7.6,3.]]],
  'animals':{1:[['hen',2.4,1.6,4,2.2],['hen_brown',-2.6,1.7,-1,2.2]],2:[['hen',5.2,-1.6,8,.4],['hen_brown',5.2,-1.4,7.8,.2],['hen',5.6,-1.,8,.5],['rooster',5.4,-.5,7,.5]]}},
 {'tree':['tree_oak','tree_lemon'],'steps':[
   [], [['crop_sunflower',*PL1],['crates',3.,1.8]], pen(*PEN)+[['haystack',7.4,-2.1],['trough',5.6,.3]], [['barrels',-3.4,1.6],['house_4',-5.9,-.8]], [['crop_wheat',*PL2],['flowers',7.2,6.4],['cart',7.3,3.2],['bush_flower',-7.6,1.4]]],
  'animals':{2:[['sheep',5.2,-1.2,8,.4],['sheep',5.4,-.8,7.8,.3],['sheep',5.6,-1.,7.4,.5]]}},
 {'tree':['tree_autumn','bush_green'],'steps':[
   [], [['crop_pumpkin',*PL1],['barrels',3.7,1.6]], [['stall',6.4,-.6],['crates',8.2,.9],['crop_cabbage',6.6,-4.3]], [['cart',-4.,1.8],['house_2',-6.1,-.8]], [['crop_carrot',*PL2],['flowers',7.2,6.4],['haystack',7.6,3.1],['bush_flower',-7.8,1.4]]],
  'animals':{3:[['pig',-6.5,1.9,-4.8,2.3]]}},
 {'tree':['tree_pine','tree_blue'],'steps':[
   [], [['crop_lavender',*PL1],['bush_blue',4.2,1.2]], pen(*PEN,'picket')+[['bush_flower',5.4,-2.1],['flowers',7.2,-1.6]], [['barrels',-4.6,1.5],['house_3',-6.2,-1.]], [['crop_sunflower',*PL2],['flowers',7.2,6.4],['bench',7.2,2.9],['bush_blue',-7.8,1.4]]],
  'animals':{2:[['sheep',5.4,-.6,8,.5],['hen',5.4,-.2,7.8,.5]]}},
 {'tree':['tree_cherry','tree_oak'],'steps':[
   [], [['crop_mushroom',*PL1],['crates',3.4,1.7]], pen(*PEN)+[['shelter',6.2,-1.9],['trough',7.6,.3]], [['haystack',-4.4,1.4],['house_5',-6.2,-1.]], [['crop_lavender',*PL2],['flowers',7.2,6.4],['cart',7.3,3.2],['bush_flower',-7.8,1.4]]],
  'animals':{2:[['cow',5.2,-.9,8,.5],['cow',5.4,-.6,7.8,.2]]}},
 {'tree':['tree_pine_snow','tree_pine'],'steps':[
   [], [['crop_winter',*PL1],['snowman',3.6,1.6]], pen(*PEN)+[['tree_pine_snow',5.6,-2.2],['snowman',7.6,-1.9]], [['barrels',-3.6,1.6],['house_0',-5.9,-.8]], [['crop_winter',*PL2],['bench',7.2,3.],['lantern',5.,3.],['snowman',-7.2,1.4]]],
  'animals':{2:[['sheep',5.4,-.6,8,.5],['dog',5.4,-.2,7.8,.5]]}},
 {'tree':['tree_cherry','tree_autumn'],'steps':[
   [], [['flowers',2.,5.6],['flowers',4.6,6.6],['bench',3.2,1.8]], pen(*PEN,'picket')+[['bush_flower',5.4,-2.1],['bush_berry',8.,-2.2]], [['cart',-3.8,1.6],['house_5',-6.1,-1.]], [['crop_lavender',*PL2],['flowers',7.4,6.2],['lantern',5.2,2.8],['lantern',-3.4,2.8]]],
  'animals':{2:[['pig',5.2,-1.,8,.4],['hen',5.4,-.4,7.6,.4],['hen_brown',5.4,.0,7.8,.5]]}},
]
RUIN=[['planks',-.4,.2],['weeds',1.6,-.6],['weeds',-2.,1.],['rock_a',2.2,1.4],['stump',-1.6,-1.8],['weeds',.6,2.],['weeds',3.4,6.],['rock_b',-1.8,6.2],['weeds',6.4,-1.2],['stump',7.4,.4],['weeds',-5.6,-.6],['sign',1.6,2.5]]
# ---------- дороги
def curve(pts,n=24):
    pts=[np.array(p,float) for p in pts]; o=[]
    q=[2*pts[0]-pts[1]]+pts+[2*pts[-1]-pts[-2]]
    for i in range(1,len(q)-2):
        for t in np.linspace(0,1,n,endpoint=False):
            a,b,c,d=q[i-1:i+3]; o.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    o.append(pts[-1]); return np.array(o)
roads=[([(1290,-40),(1330,420),(1270,900),(1310,1300),(1290,1720),(1330,2200),(1270,2700),(1330,3200),(1270,3700),(1310,4460)],62)]
for i,c in enumerate(ZC):
    s0,s1=P(c,-8.5,3.5),P(c,8.6,3.5)
    if i%2==0: roads.append(([P(c,-6.5,3.5),P(c,1,3.5),s1,(1130,c[1]+385),(1290,c[1]+400)],50))
    else: roads.append(([(1300,c[1]-190),(1430,c[1]-170),P(c,-7.5,3.5),P(c,1,3.5),P(c,7.5,3.5)],50))
    roads.append(([P(c,0,1.5),P(c,.1,3.5)],52))
S=4; rng=np.random.default_rng(3)
mask=np.zeros((H//S,W//S),np.float32)
for p,w in roads:
    pts=(curve(p)/S*16).astype(np.int32); cv2.polylines(mask,[pts.reshape(-1,1,2)],False,1.,int(w*2/S),cv2.LINE_AA,4)
cv2.ellipse(mask,(YARD[0]//S,YARD[1]//S),(330//S,175//S),0,0,360,1.,-1,cv2.LINE_AA)
road=cv2.GaussianBlur(mask,(0,0),3.2)
# утоптанная земля под постройками
yd=np.zeros_like(road)
for c in ZC:
    q=np.array([P(c,-3.2,-2.6),P(c,3.6,-2.6),P(c,3.6,3.),P(c,-3.2,3.)])/S; cv2.fillPoly(yd,[q.astype(np.int32)],1.)
yd=cv2.GaussianBlur(yd,(0,0),7)
def noise(sig,seed):
    r=np.random.default_rng(seed).random((H//S,W//S)).astype(np.float32); n=cv2.GaussianBlur(r,(0,0),sig); return (n-n.min())/(n.max()-n.min())
var=noise(38,1)*.65+noise(12,2)*.35
# снег в зоне 7
yy,xx=np.mgrid[0:H//S,0:W//S].astype(np.float32); c=ZC[6]; d=np.sqrt(((xx*S-c[0]-10)/640)**2+((yy*S-c[1]-60)/420)**2)+ (noise(9,5)-.5)*.35
snow=np.clip((1.02-d)*5,0,1)
m=np.dstack([np.clip(road+(noise(3,7)-.5)*.0,0,1),np.clip(yd*.42,0,1),var,snow])
Image.fromarray((m[...,:3]*255).astype(np.uint8)).save(ART+'ground_mask.png'); Image.fromarray((snow*255).astype(np.uint8)).resize((W//16,H//16)).save(ART+'ground_snow.png')
# бесшовные текстуры травы и земли
def tile(n,seed,base,strokes,blade):
    r=random.Random(seed); im=np.full((n,n,3),base,np.float32)
    for k in range(60):
        x,y,rad=r.randrange(n),r.randrange(n),r.randint(30,90); g=np.zeros((n*3,n*3),np.float32); cv2.circle(g,(x+n,y+n),rad,1.,-1); g=cv2.GaussianBlur(g,(0,0),rad*.45); g=sum(g[i*n:(i+1)*n,j*n:(j+1)*n] for i in range(3) for j in range(3)); im+=g[...,None]*np.array([r.uniform(-9,9)]*3)
    im=np.clip(im,0,255)
    big=np.zeros((n*3,n*3,3),np.float32); al=np.zeros((n*3,n*3),np.float32)
    lay=np.tile(im,(3,3,1)).astype(np.uint8)
    for k in range(strokes):
        x,y=r.randrange(n),r.randrange(n); col=[max(0,min(255,b+d)) for b,d in zip(base,[r.uniform(-20,24)]*3)]
        for i in(0,1,2):
            for j in(0,1,2):
                if not(-40<x+j*n-n<n+40 and -40<y+i*n-n<n+40): continue
                blade(lay,x+j*n,y+i*n,col,random.Random(k))
    return lay[n:2*n,n:2*n]
def gb(im,x,y,c,r):
    a=r.uniform(-2.2,-.95); L=r.uniform(6,15); cv2.line(im,(x,y),(int(x+math.cos(a)*L),int(y+math.sin(a)*L)),c,r.choice([1,1,2]),cv2.LINE_AA)
def db(im,x,y,c,r):
    if r.random()<.25: cv2.ellipse(im,(x,y),(r.randint(2,6),r.randint(1,3)),r.uniform(-25,25),0,360,c,-1,cv2.LINE_AA)
    else: cv2.circle(im,(x,y),1,c,-1,cv2.LINE_AA)
Image.fromarray(tile(512,1,(134,200,62),5200,gb)).save(ART+'grass.png'); Image.fromarray(tile(512,2,(214,168,104),2600,db)).save(ART+'dirt.png')
# ---------- занятость для леса
occ=(cv2.dilate((mask>.2).astype(np.uint8),np.ones((13,13)))>0)
def block(q): cv2.fillPoly(o8,[(np.array(q)/S).astype(np.int32)],1)
o8=occ.astype(np.uint8)
for c in ZC:
    q=[P(c,-8,-3.6),P(c,8.8,-4.),P(c,9.2,7.8),P(c,2,9.2),P(c,-4.4,9.0),P(c,-8.4,4)]
    for dy in (0,70,150): block([(x,y+dy) for x,y in q])     # запас снизу: кроны не закрывают грядки
cv2.ellipse(o8,(YARD[0]//S,YARD[1]//S),(1230//S,400//S),0,0,360,1,-1)
R=random.Random(11); trees=[]; small=[]
FREE=[((2070,1520),400,235),((420,1470),190,120)]+[((x,y),60,40) for x,y in [(1010,1380),(1590,1390),(1020,1610),(1580,1610),(1165,1330),(1440,1610),(1190,1270),(1425,1280),(1170,1680),(1440,1690),(800,1330),(1620,1270),(1690,1220),(660,1610),(960,1780),(1720,1660),(330,1620)]]
FREE+=[((P(ZC[i],q[1],q[2])),*( (205,125) if q[0].startswith('crop') else (150,95) if q[0].startswith(('house','shelter','stall','truck')) else (75,50))) for i,z in enumerate(Z) for st in z['steps'] for q in st]+[((c[0],c[1]+20),250,170) for c in ZC]
blocked=lambda x,y:any(((x-c[0])/a)**2+((y-c[1])/b)**2<1 for c,a,b in FREE)
near=lambda x,y:min(range(8),key=lambda i:(x-ZC[i][0])**2+(y-ZC[i][1])**2*1.4)
def free(x,y,l,d): return all((x-a)**2+((y-b)*1.5)**2>d*d for _,a,b in l)
for k in range(9000):
    x,y=R.uniform(-30,W+30),R.uniform(40,H+70); edge=min(x,W-x,y*.8,(H-y))
    if 0<=int(y/S)<H//S and 0<=int(x/S)<W//S and o8[int(y/S),int(x/S)]: continue
    dd=92 if edge<150 else 175
    if not free(x,y,trees,dd): continue
    z=near(x,y); t=R.choice(Z[z]['tree']+(['tree_oak','tree_pine'] if z!=6 else ['tree_pine_snow'])) if y>1250 or R.random()<.7 else 'tree_oak'
    trees.append([t,round(x),round(y)])
for k in range(6000):
    x,y=R.uniform(0,W),R.uniform(60,H)
    if mask[min(H//S-1,int(y/S)),min(W//S-1,int(x/S))]>.12 or not free(x,y,small,84) or blocked(x,y): continue
    ed=occ[min(H//S-1,int(y/S)),min(W//S-1,int(x/S))]
    if not ed and R.random()<.45: continue
    inz=any(cv2.pointPolygonTest(np.array([P(c,-3.4,-2.8),P(c,9,-3.4),P(c,9,8.4),P(c,-3.9,8.4),P(c,-7.6,2.),P(c,-7.6,-2.2),P(c,-3.4,-2.2)],np.float32),(x,y),False)>0 for c in ZC)
    if inz and not ed: continue
    if snow[int(min(H//S-1,y/S)),int(min(W//S-1,x/S))]>.3: continue
    small.append([R.choice(['tufts','tufts','daisies'] if ed else ['tufts','tufts','daisies','daisies','bush_green','bush_flower','tufts','daisies']+(['rock_b'] if R.random()<.3 else [])),round(x),round(y)])
wild=[]
for i,c in enumerate(ZC):
    l=[]; 
    for k in range(600):
        gx,gy=R.uniform(-6.5,8.6),R.uniform(-2.5,8)
        x,y=P(c,gx,gy)
        if abs(gy-3.5)<1. and False: continue
        if free(x,y,l,120): l.append([R.choice(Z[i]['tree']+['weeds','rock_a','bush_green','weeds']),round(x),round(y)])
    wild.append(l)
# ---------- атлас
names=sorted(set([t[0] for t in trees+small]+[s[0] for z in Z for st in z['steps'] for s in st]+[a[0] for z in Z for l in z['animals'].values() for a in l]+[r[0] for r in RUIN]+[t[0] for w in wild for t in w]+['flowers','picket_x','picket_y','bench','tree_apple','scarecrow','crop_carrot','sheep','lantern','pig','well','cow','dog','doghouse','pond','duck','tractor','balloon','rainbow','statue','stall','truck','haystack']))
miss=[n for n in names if not os.path.exists(f'out/{n}.png')]
if miss: print('нет спрайтов',miss)
names=[n for n in names if n not in miss]
ims={n:Image.open(f'out/{n}.png') for n in names}; info={n:json.load(open(f'out/{n}.json')) for n in names}
PG=2048; pages=[]; reg={}
order=sorted(names,key=lambda n:-ims[n].height); x=y=rowh=0; cur=Image.new('RGBA',(PG,PG)); pages.append(cur)
for n in order:
    im=ims[n]; w,h=im.size
    if x+w+4>PG: x=0; y+=rowh+4; rowh=0
    if y+h+4>PG: cur=Image.new('RGBA',(PG,PG)); pages.append(cur); x=y=rowh=0
    cur.paste(im,(x+2,y+2)); reg[n]=[len(pages)-1,x+2,y+2,w,h,round(info[n]['ax'],1),round(info[n]['ay'],1)]; x+=w+4; rowh=max(rowh,h)
for i,p in enumerate(pages): 
    b=p.getbbox(); p=p.crop((0,0,PG,min(PG,(b[3]+7)//4*4))); p.save(ART+f'atlas_{i}.png'); print('atlas',i,p.size)
bld={}
for f in glob.glob('out/b_*.json')+glob.glob('out/sails*.json')+glob.glob('out/blades*.json'):
    n=os.path.basename(f)[:-5]; j=json.load(open(f)); Image.open(f'out/{n}.png').save(ART+f'buildings/{n}.png'); bld[n]=[round(j['ax'],1),round(j['ay'],1)]
def g(v): return json.dumps(v,ensure_ascii=False,separators=(', ',': '))
r1=lambda v:round(float(v),2)
steps=[[[[s[0],*map(round,P(ZC[i],s[1],s[2]))] for s in st] for st in z['steps']] for i,z in enumerate(Z)]
anim=[{str(k):[[a[0],r1(a[1]),r1(a[2]),r1(a[3]),r1(a[4])] for a in l] for k,l in z['animals'].items()} for z in Z]
ruin=[[[s[0],*map(round,P(c,s[1],s[2]))] for s in RUIN] for c in ZC]
out=f'''class_name FarmLayout
extends RefCounted
## Раскладка изометрической фермы. ФАЙЛ СГЕНЕРИРОВАН скриптом tools/farm3d/layout.py — правь его, не этот файл.
## Координаты — логические пиксели мира (точка «земли» предмета).

const SIZE := Vector2({W}, {H})
const SPRITE_SCALE := {1.5}      ## пикселей текстуры на логический пиксель
const ATLAS_PAGES := {len(pages)}
## спрайт: [страница атласа, x, y, ширина, высота, опорная точка x, y]
const SPRITES := {{
'''+''.join(f'\t"{n}": {g(reg[n])},\n' for n in sorted(reg))+f'''}}
## постройки: опорная точка картинки art/farm/buildings/<имя>.png
const BUILDINGS := {g(bld)}
const ZONES := [{', '.join(f'Vector2({a}, {b})' for a,b in ZC)}]
## [зона][ступень] -> предметы, которые появляются на этой ступени
const STEPS := [
'''+''.join('\t'+g(z)+',\n' for z in steps)+''']
## [зона]{ступень: [[зверь, gx0, gy0, gx1, gy1]]} — прогулка в клетках от центра зоны
const ANIMALS := [
'''+''.join('\t'+g(z)+',\n' for z in anim)+''']
## Запущенный участок (открыт, но ещё не построен) и заросли закрытого
const RUINS := [
'''+''.join('\t'+g(z)+',\n' for z in ruin)+''']
const WILD := [
'''+''.join('\t'+g(z)+',\n' for z in wild)+f''']
const TREES := {g(trees)}
const SMALL := {g(small)}
'''
open(G+'scripts/ui/farm_layout.gd','w').write(out)
print(len(trees),len(small),len(reg),len(bld))
