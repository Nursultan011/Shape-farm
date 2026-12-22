import bpy, bmesh, math, random, json, os, sys
import numpy as np
from mathutils import Vector, Matrix, Euler
PPU=60; SS=1.5           # логических px на единицу и запас плотности
SIN=0.6; COS=0.8
S=None
def lin(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c)+(1,)
def shade(h,k):
    h=h.lstrip('#'); c=[int(h[i:i+2],16) for i in (0,2,4)]
    c=[int(max(0,min(255,(x*(1+k) if k<0 else x+(255-x)*k)))) for x in c]
    return '#%02x%02x%02x'%tuple(c)
MATS={}
def M(col,rough=.65,var=.12,scale=3.,metal=0,emit=0,alpha=1,bump=0.0,grain=None):
    key=(col,rough,var,scale,metal,emit,alpha,bump,grain)
    if key in MATS: return MATS[key]
    m=bpy.data.materials.new(col); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
    b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    b.inputs['Base Color'].default_value=lin(col)
    if var>0:
        tc=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); n=nt.nodes.new('ShaderNodeTexNoise'); r=nt.nodes.new('ShaderNodeValToRGB')
        n.inputs['Scale'].default_value=scale; n.inputs['Detail'].default_value=5
        if grain: mp.inputs['Scale'].default_value=grain
        r.color_ramp.elements[0].position=.32; r.color_ramp.elements[1].position=.68
        r.color_ramp.elements[0].color=lin(shade(col,-var)); r.color_ramp.elements[1].color=lin(shade(col,var*.8))
        nt.links.new(tc.outputs['Object'],mp.inputs[0]); nt.links.new(mp.outputs[0],n.inputs['Vector']); nt.links.new(n.outputs[0],r.inputs[0]); nt.links.new(r.outputs[0],b.inputs['Base Color'])
        if bump:
            bp=nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; nt.links.new(n.outputs[0],bp.inputs['Height']); nt.links.new(bp.outputs[0],b.inputs['Normal'])
    if emit:
        b.inputs['Emission Color'].default_value=lin(col); b.inputs['Emission Strength'].default_value=emit
    if alpha<1: b.inputs['Alpha'].default_value=alpha
    MATS[key]=m; return m
def wood(c='#b8743c'): return M(c,.7,.2,2.5,bump=.15,grain=(1,1,6))
def woodx(c='#b8743c'): return M(c,.7,.2,2.5,bump=.15,grain=(6,6,1))
def obj(name,me,mat):
    o=bpy.data.objects.new(name,me); S.collection.objects.link(o)
    if mat: me.materials.append(mat)
    if PARENT[-1] is not None: o.parent=PARENT[-1]
    return o
PARENT=[None]
class group:
    def __init__(s,loc=(0,0,0),rot=0,scale=1,euler=None): s.a=(loc,rot,scale,euler)
    def __enter__(s):
        e=bpy.data.objects.new('g',None); S.collection.objects.link(e); l,r,k,eu=s.a
        e.location=l; e.rotation_euler=eu or (0,0,r); e.scale=(k,k,k) if not isinstance(k,tuple) else k
        e.parent=PARENT[-1]; PARENT.append(e); return e
    def __exit__(s,*a): PARENT.pop()
def fin(o,bevel,seg=3,smooth=True):
    if bevel:
        b=o.modifiers.new('b','BEVEL'); b.width=bevel; b.segments=seg; b.limit_method='ANGLE'; b.angle_limit=.6
    if smooth:
        for p in o.data.polygons: p.use_smooth=True
        w=o.modifiers.new('w','WEIGHTED_NORMAL'); w.keep_sharp=True
    return o
def poly(verts,faces,mat,bevel=.03,smooth=True,loc=(0,0,0),rot=(0,0,0)):
    me=bpy.data.meshes.new('p'); me.from_pydata(verts,[],faces); me.update()
    bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
    o=obj('p',me,mat); o.location=loc; o.rotation_euler=rot; return fin(o,bevel,smooth=smooth)
def box(c,s,mat,bevel=.04,rot=(0,0,0)):
    x,y,z=[v/2 for v in s]
    v=[(a*x,b*y,d*z) for a in(-1,1) for b in(-1,1) for d in(-1,1)]
    return poly(v,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],mat,min(bevel,min(s)*.45),loc=c,rot=rot)
def cyl(c,r,h,mat,r2=None,n=28,rot=(0,0,0),bevel=.03):
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=h)
    me=bpy.data.meshes.new('c'); bm.to_mesh(me); bm.free(); o=obj('c',me,mat); o.location=(c[0],c[1],c[2]+(h/2 if rot==(0,0,0) else 0)); o.rotation_euler=rot
    return fin(o,bevel)
def ball(c,r,mat,sub=3,rot=(0,0,0)):
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1); me=bpy.data.meshes.new('b'); bm.to_mesh(me); bm.free()
    o=obj('b',me,mat); o.location=c; o.scale=r if isinstance(r,tuple) else (r,r,r); o.rotation_euler=rot
    for p in me.polygons: p.use_smooth=True
    return o
def rod(a,b,r,mat,r2=None,n=14):
    a,b=Vector(a),Vector(b); d=b-a
    o=cyl((0,0,0),r,d.length,mat,r2,n,rot=(0.0001,0,0),bevel=0); o.location=(a+b)/2; o.rotation_mode='QUATERNION'; o.rotation_quaternion=d.to_track_quat('Z','Y'); return o
def ring(c,R,r,mat,rot=(0,0,0),arc=1.0,n=48):
    vs=[];fs=[];m=12; N=int(n*arc); closed=arc>=1
    for i in range(N+(0 if closed else 1)):
        a=2*math.pi*i/n
        for j in range(m):
            b=2*math.pi*j/m; vs.append(((R+r*math.cos(b))*math.cos(a),(R+r*math.cos(b))*math.sin(a),r*math.sin(b)))
    L=len(vs)//m
    for i in range(N):
        k=(i+1)%L
        for j in range(m): fs.append((i*m+j,k*m+j,k*m+(j+1)%m,i*m+(j+1)%m))
    return poly(vs,fs,mat,0,loc=c,rot=rot)
# ---- листва: сотни маленьких листьев с разбросом цвета
def attr_mat(rough=.55,trans=0.0):
    key=('attr',rough)
    if key in MATS: return MATS[key]
    m=bpy.data.materials.new('leaf'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; a=nt.nodes.new('ShaderNodeVertexColor'); a.layer_name='Col'
    nt.links.new(a.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=rough; MATS[key]=m; return m
def leaves(blobs,cols,n=900,size=.16,rng=None,up=.35):
    """blobs: [(center,(rx,ry,rz))]"""
    rng=rng or random.Random(1); vs=[];fs=[];cs=[]
    vol=[b[1][0]*b[1][1] for b in blobs]; tot=sum(vol)
    zmin=min(b[0][2]-b[1][2] for b in blobs); zmax=max(b[0][2]+b[1][2] for b in blobs)
    for (c,r),v in zip(blobs,vol):
        for _ in range(int(n*v/tot)):
            d=Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(0,1))).normalized()
            p=Vector(c)+Vector((d.x*r[0],d.y*r[1],d.z*r[2]))*rng.uniform(.9,1.06)
            nn=(d+Vector((rng.gauss(0,.35),rng.gauss(0,.35),rng.gauss(0,.35)+up))).normalized()
            t=nn.cross(Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(0,1)))).normalized(); q=nn.cross(t)
            s=size*rng.uniform(.7,1.3); i=len(vs)
            vs+= [p-t*s, p-q*s*.55-nn*s*.1, p+t*s*1.15-nn*s*.25, p+q*s*.55-nn*s*.1]; fs.append((i,i+1,i+2,i+3))
            h=(p.z-zmin)/(zmax-zmin+1e-6); col=cols[min(len(cols)-1,max(0,int((h*.75+rng.random()*.4)*len(cols))))]
            cs+=[lin(shade(col,rng.uniform(-.08,.08)))]*4
    me=bpy.data.meshes.new('l'); me.from_pydata([tuple(v) for v in vs],[],fs)
    a=me.color_attributes.new('Col','FLOAT_COLOR','CORNER')
    for k,l in enumerate(me.loops): a.data[k].color=cs[l.vertex_index]
    o=obj('l',me,attr_mat()); return o
def foliage(blobs,cols,n=900,size=.16,rng=None):
    for c,r in blobs: ball(c,tuple(x*.9 for x in r),M(cols[0],.8,.1),2)
    return leaves(blobs,cols,n,size,rng)
GREEN=['#2f7d1f','#459a28','#63b733','#86cf42','#a8e05a']
# ---- детали построек
def gable(w,d,z,h,mat,over=.35,th=.16,rows=6,side=None,axis='x',c=(0,0)):
    """двускатная крыша: конёк вдоль axis; ряды черепицы ступеньками"""
    base=mat; 
    with group((c[0],c[1],0),0 if axis=='x' else math.pi/2):
        L=(w if axis=='x' else d)+over*2; half=(d if axis=='x' else w)/2; ang=math.atan2(h,half); sl=(half+over)/math.cos(ang)
        for s in (-1,1):
            for i in range(rows):
                t0=i/rows; seg=sl/rows; mid=(i+.5)*seg
                y=s*mid*math.cos(ang); zz=z+h-mid*math.sin(ang)+th/2+.03*(i%2)*0
                box((0,y,zz),(L-(.04 if i%2 else 0),seg*1.16,th*.75),mat,.035,rot=(-s*(ang-.07),0,0))
        cyl((0,0,z+h+th*.9),.12,L+.06,side or mat,rot=(0,math.pi/2,0),n=12)
def gable_wall(w,d,z,h,mat,axis='x',c=(0,0)):
    a,b=(w/2,d/2) if axis=='x' else (d/2,w/2)
    v=[(-a,-b,z),(-a,b,z),(-a,0,z+h),(a,-b,z),(a,b,z),(a,0,z+h)]
    poly(v,[(0,1,2),(3,5,4),(0,3,4,1),(0,2,5,3),(1,4,5,2)],mat,.02,loc=(c[0],c[1],0),rot=(0,0,0 if axis=='x' else math.pi/2))
def planks(w,d,z,h,mat,n=.42,c=(0,0),r=.035,sides='-y+x'):
    """вертикальная обшивка на видимых стенах"""
    k=int(w/n); 
    if '-y' in sides:
        for i in range(k+1): box((c[0]-w/2+w*i/k,c[1]-d/2-.012,z+h/2),(.05,.05,h),mat,.01)
    k=int(d/n)
    if '+x' in sides:
        for i in range(k+1): box((c[0]+w/2+.012,c[1]-d/2+d*i/k,z+h/2),(.05,.05,h),mat,.01)
def window(p,face,w=.7,h=.8,frame='#fff6e2',glass='#9fdcf7',shut=None,box_=None):
    with group(p,0 if face=='-y' else math.pi/2):
        box((0,-.02,0),(w+.2,.12,h+.2),M(frame,.5,.05),.03); box((0,-.07,0),(w,.08,h),M(glass,.12,.1,1.2,emit=.12),.01)
        box((0,-.12,0),(.07,.06,h),M(frame,.5,.05),.01); box((0,-.12,0),(w,.06,.07),M(frame,.5,.05),.01)
        box((0,-.12,-h/2-.12),(w+.34,.26,.1),M(frame,.5,.05),.03)
        if shut:
            for s in(-1,1): box((s*(w/2+.29),-.06,0),(.34,.09,h+.12),wood(shut),.03)
        if box_:
            box((0,-.27,-h/2-.22),(w+.1,.26,.22),wood('#a5612f'),.03)
            rr=random.Random(int(p[0]*99+p[2]*7)); leaves([((0,-.3,-h/2-.02),(w/2+.05,.18,.14))],GREEN[1:4],90,.09,rr)
            for i in range(7): ball((rr.uniform(-w/2,w/2),-.36+rr.uniform(-.08,.08),-h/2+rr.uniform(0,.13)),.075,M(rr.choice(box_),.5,.05),2)
def door(p,face,w=1.,h=1.7,col='#9a5a2a',frame='#fff6e2',xx=False):
    with group(p,0 if face=='-y' else math.pi/2):
        box((0,-.02,h/2),(w+.24,.12,h+.14),M(frame,.5,.05),.03); box((0,-.08,h/2),(w,.1,h),wood(col),.02)
        k=max(3,int(w/.25))
        for i in range(1,k): box((-w/2+w*i/k,-.135,h/2),(.025,.03,h*.96),M(shade(col,-.4)),.005)
        if xx:
            for a in(-1,1): box((0,-.15,h/2),(.12,.05,math.hypot(w,h)*.93),M(frame,.5,.05),.02,rot=(0,a*math.atan2(w,h),0))
            for zz in(.07,h-.07): box((0,-.15,zz),(w,.06,.13),M(frame,.5,.05),.02)
            for s in(-1,1): box((s*(w/2-.06),-.15,h/2),(.13,.06,h),M(frame,.5,.05),.02)
        else: ball((w*.32,-.17,h*.48),.06,M('#ffd23f',.2,0,metal=.6),2)
def stones(x0,y0,x1,y1,z,rng,cols=('#b9b2a6','#a59d92','#cfc8ba'),s=.3):
    n=max(1,int(math.hypot(x1-x0,y1-y0)/(s*1.15)))
    for i in range(n+1):
        t=i/n; ball((x0+(x1-x0)*t,y0+(y1-y0)*t,z),(s*rng.uniform(.55,.7),s*rng.uniform(.5,.62),s*rng.uniform(.45,.6)),M(rng.choice(cols),.85,.12,4,bump=.2),2,rot=(0,0,rng.random()*3))
def chimney(x,y,z,h):
    box((x,y,z+h/2),(.55,.55,h),M('#b9654a',.8,.25,7,bump=.3),.04); box((x,y,z+h),(.72,.72,.18),M('#d9d2c4',.8),.04)
def flower(p,col,rng,h=.35):
    rod(p,(p[0],p[1],p[2]+h),.025,M('#4f9e2f'),n=6)
    for i in range(6):
        a=i*math.pi/3+rng.random(); ball((p[0]+math.cos(a)*.085,p[1]+math.sin(a)*.085,p[2]+h),(.075,.075,.035),M(col,.5,.05),1)
    ball((p[0],p[1],p[2]+h+.03),.05,M('#ffd23f',.5,0),1)
def flowerbed(cx,cy,rx,ry,rng,n=14,cols=('#ff5c9a','#ffffff','#ffc928','#a65bff','#ff6a4d')):
    leaves([((cx,cy,.05),(rx,ry,.2))],GREEN[1:4],int(260*rx*ry+60),.13,rng)
    for i in range(n):
        a=rng.random()*6.28; r=math.sqrt(rng.random())*.9; flower((cx+math.cos(a)*rx*r,cy+math.sin(a)*ry*r,.08),rng.choice(cols),rng,rng.uniform(.18,.36))
def grass(cx,cy,r,n,rng):
    leaves([((cx,cy,.02),(r,r,.1))],GREEN[1:4],n,.12,rng,up=.0)
def eyes(p,face,r,gap):
    f=Vector(face).normalized(); s=f.cross(Vector((0,0,1))).normalized()
    for k in(-1,1):
        q=Vector(p)+s*gap*k; ball(q,r,M('#ffffff',.2,0),2); ball(q+f*r*.55+Vector((0,0,-r*.05)),r*.66,M('#2a1a12',.1,0),2); ball(q+f*r*1.05+Vector((0,0,r*.35)),r*.2,M('#ffffff',.2,0,emit=.6),1)
def fence(a,b,mat=None,h=.8,step=1.):
    mat=mat or wood('#c98a4e'); a,b=Vector((*a,0)),Vector((*b,0)); L=(b-a).length; n=max(1,round(L/step)); d=(b-a)
    for i in range(n+1):
        p=a+d*i/n; box((p.x,p.y,h/2),(.17,.17,h),mat,.04)
    for z in(h*.42,h*.8):
        for i in range(n):
            p=a+d*(i+.5)/n; box((p.x,p.y,z),(L/n,.07,.15),woodx('#d99a5c'),.03,rot=(0,(-1)**i*.02,math.atan2(d.y,d.x)))
# ---- рендер
def setup():
    global S
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear(); PARENT[:]=[None]
    S=bpy.context.scene; S.render.engine='CYCLES'; c=S.cycles; c.samples=int(os.environ.get('SPP','24')); c.use_denoising=True; c.max_bounces=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.03
    S.render.film_transparent=True; S.view_settings.view_transform='Standard'; S.render.image_settings.color_mode='RGBA'; S.render.use_persistent_data=False
    w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(.78,.88,1,1); bg.inputs[1].default_value=.8
    l=bpy.data.lights.new('s','SUN'); l.energy=3.9; l.angle=.18; l.color=(1,.94,.82); o=bpy.data.objects.new('s',l); S.collection.objects.link(o); o.rotation_euler=Vector((-.62,-.95,1.95)).to_track_quat('Z','Y').to_euler()
def render(name,build,size=8,up=2.,catch=True,face=False):
    """size — сторона кадра в единицах, up — подъём центра кадра (единицы экрана)"""
    setup(); build(); size*=1.35
    if catch:
        me=bpy.data.meshes.new('g'); me.from_pydata([(-40,-40,0),(40,-40,0),(40,40,0),(-40,40,0)],[],[(0,1,2,3)]); g=bpy.data.objects.new('g',me); S.collection.objects.link(g); g.is_shadow_catcher=True
        me.materials.append(M('#b9c08a',.9,0))
    cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=size; co=bpy.data.objects.new('c',cam); S.collection.objects.link(co); S.camera=co
    d=Vector((0,-1,0)) if face else Vector((COS/math.sqrt(2),-COS/math.sqrt(2),SIN))
    q=d.to_track_quat('Z','Y'); co.rotation_euler=q.to_euler(); cu=q@Vector((0,1,0)); co.location=d*60+cu*up; cam.clip_end=200
    px=int(size*PPU*SS); S.render.resolution_x=S.render.resolution_y=px; S.render.resolution_percentage=100
    bpy.context.view_layer.update(); R=q.to_matrix(); xa=R@Vector((1,0,0)); sun=Vector((-.62,-.95,1.95)); us=[];vs=[]
    for o in S.objects:
        if o.type!='MESH' or o.is_shadow_catcher: continue
        for c in o.bound_box:
            p=o.matrix_world@Vector(c)
            for z in ((p,p-sun*(max(p.z,0)/sun.z)) if catch else (p,)): us.append(z.dot(xa)); vs.append(z.dot(cu))
    k=.35; f01=lambda t:min(1,max(0,t))
    S.render.use_border=True; S.render.use_crop_to_border=False
    S.render.border_min_x=f01((min(us)-k)/size+.5); S.render.border_max_x=f01((max(us)+k)/size+.5); S.render.border_min_y=f01((min(vs)-up-k)/size+.5); S.render.border_max_y=f01((max(vs)-up+k)/size+.5)
    f=f'/tmp/r_{os.getpid()}.png'; S.render.filepath=f
    so=os.dup(1); dn=os.open('/dev/null',1); os.dup2(dn,1); bpy.ops.render.render(write_still=True); os.dup2(so,1); os.close(so); os.close(dn)
    from PIL import Image
    im=Image.open(f).convert('RGBA'); a=np.array(im); al=a[...,3]
    # тень мягче и теплее, чем чистый чёрный
    dark=(a[...,:3].max(axis=2)<8); a[dark,0]=38; a[dark,1]=48; a[dark,2]=20; a[...,3]=np.where(dark,(al*.72).astype(np.uint8),al)
    ys,xs=np.where(a[...,3]>9); x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
    Image.fromarray(a[y0:y1,x0:x1]).save(f'out/{name}.png')
    cx,cy=px/2,px/2+up*PPU*SS
    json.dump({'ax':(cx-x0)/SS,'ay':(cy-y0)/SS,'w':(x1-x0)/SS,'h':(y1-y0)/SS},open(f'out/{name}.json','w'))
    if x0==0 or y0==0 or x1==px or y1==px: print('CLIP',name)
