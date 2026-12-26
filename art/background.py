import bpy, random, math, sys
random.seed(int(sys.argv[-2])); out=sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene
def mat(name,color,rough=.45,metal=.6,emit=0):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*color,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if emit: b.inputs['Emission Color'].default_value=(*color,1); b.inputs['Emission Strength'].default_value=emit
    return m
slab=[mat('s%d'%i,c,r) for i,(c,r) in enumerate([((.05,.018,.008),.35),((.09,.03,.01),.5),((.03,.012,.006),.3)])]
glow=[mat('g0',(1,.22,.03),emit=5),mat('g1',(1,.32,.06),emit=9),mat('g2',(1,.1,.015),emit=3)]
def box(x,y,z,sx,sy,sz,m):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z)); o=bpy.context.object; o.scale=(sx,sy,sz); o.data.materials.append(m)
    mod=o.modifiers.new('b','BEVEL'); mod.width=.03; mod.segments=2
# floor, walls and ceiling of a corridor made of plates, with light in some gaps
for side in ('floor','left','right','top'):
    for i in range(6):
        y=-2.
        while y<44:
            L=random.uniform(2,7); w=random.uniform(1.4,2.0); u=(i-2.5)*2; h=random.uniform(0,.55)
            m=random.choice(slab)
            if side=='floor': box(u,y+L/2,-3+h/2,w,L-.18,.4+h,m)
            elif side=='top': box(u,y+L/2,5.4-h/2,w,L-.18,.4+h,m)
            else:
                s=-1 if side=='left' else 1
                box(s*(6.6-h/2),y+L/2,(i-2)*1.6,.4+h,L-.18,w*.8,m)
            if random.random()<(.30 if side!='top' else .12):
                g=random.choice(glow); a=random.uniform(.5,1)*L
                if side=='floor': box(u+w/2+.05,y+L/2,-2.86,.07,a,.1,g)
                elif side=='top': box(u+w/2,y+L/2,5.2,.06,a,.08,g)
                else: box(s*6.35,y+L/2,(i-2)*1.6+w*.42,.08,a,.07,g)
            y+=L
box(0,45,0,20,.4,16,slab[2])
for _ in range(9):
    x=random.choice([-1,1])*random.uniform(2.5,6); box(x,random.uniform(7,24),random.uniform(-2.4,-1.6),random.uniform(.8,2),random.uniform(1,3),random.uniform(.6,1.6),random.choice(slab))
def light(loc,e,size,c):
    d=bpy.data.lights.new('a','AREA'); d.energy=e; d.size=size; d.color=c; o=bpy.data.objects.new('a',d); o.location=loc; S.collection.objects.link(o); return o
light((0,16,5),110,6,(1,.2,.04)); light((9,36,1),500,9,(1,.14,.02)).rotation_euler=(math.radians(-90),0,0)
light((-5,3,4.8),45,4,(1,.35,.1))
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.02,.005,.002,1)
c=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',c); S.collection.objects.link(o); S.camera=o
o.location=(-1.2,-6.5,.6); o.rotation_euler=(math.radians(83),math.radians(-9),math.radians(-13)); c.lens=20
c.dof.use_dof=True; c.dof.focus_distance=5; c.dof.aperture_fstop=.2
S.render.engine='CYCLES'; S.cycles.device='CPU'; S.cycles.samples=40; S.cycles.use_denoising=True
S.render.resolution_x=1920; S.render.resolution_y=1080; S.render.resolution_percentage=100
S.view_settings.view_transform='Standard'
S.render.threads_mode='FIXED'; S.render.threads=6
S.render.image_settings.file_format='PNG'; S.render.filepath=out; bpy.ops.render.render(write_still=True)
