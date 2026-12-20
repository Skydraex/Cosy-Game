"""Art-director review render (Blender 4.2 Cycles CPU).
python rv.py out.png [--res 960x640] [--samples 24] [--dist 1.0] [--yaw 35] [--pitch 14] [--novc] [--scale-ref] files...
Lays files out in a row, warm sun + sky, multiplies COLOR_0 into base colour (as Lookdev does in Godot),
adds a 1.85 m reference human silhouette (capsule) with head-unit ticks when --scale-ref.
--dist: 1.0 = framed; >1 = pulled back (gameplay distance check)."""
import sys, os, math
import bpy
from mathutils import Vector
a = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else sys.argv[1:]
out = a[0]; res=(960,640); samples=24; dist=1.0; yaw=35; pitch=14; vc=True; ref=False; files=[]
i=1
while i < len(a):
    k=a[i]
    if k=="--res": res=tuple(int(x) for x in a[i+1].split("x")); i+=2
    elif k=="--samples": samples=int(a[i+1]); i+=2
    elif k=="--dist": dist=float(a[i+1]); i+=2
    elif k=="--yaw": yaw=float(a[i+1]); i+=2
    elif k=="--pitch": pitch=float(a[i+1]); i+=2
    elif k=="--novc": vc=False; i+=1
    elif k=="--scale-ref": ref=True; i+=1
    else: files.append(k); i+=1
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
x=0.0; MN=Vector((1e9,)*3); MX=-MN
for f in files:
    before=set(bpy.data.objects)
    try: bpy.ops.import_scene.gltf(filepath=f)
    except Exception as e: print("IMPORT FAIL",f,e); continue
    new=[o for o in bpy.data.objects if o not in before]
    mn=Vector((1e9,)*3); mx=-mn
    bpy.context.view_layer.update()
    for o in new:
        if o.type=="MESH":
            for c in o.bound_box:
                w=o.matrix_world@Vector(c); mn=Vector(map(min,mn,w)); mx=Vector(map(max,mx,w))
    if mn.x>1e8: continue
    dx=0.0 if os.environ.get('RV_STACK') else x-mn.x
    for o in new:
        if o.parent is None: o.location.x+=dx
    x+=(mx.x-mn.x)+0.6
    MN=Vector(map(min,MN,mn+Vector((dx,0,0)))); MX=Vector(map(max,MX,mx+Vector((dx,0,0))))
if ref:
    bpy.ops.mesh.primitive_cylinder_add(radius=0.22,depth=1.85,location=(MN.x-0.8,MN.y+ (MX.y-MN.y)/2,0.925))
    r=bpy.context.object; m=bpy.data.materials.new("ref"); m.use_nodes=True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(0.15,0.15,0.2,1); r.data.materials.append(m)
    MN.x-=1.2
# vertex colours
if vc:
    for m in bpy.data.materials:
        if not m.use_nodes: continue
        nt=m.node_tree; b=nt.nodes.get("Principled BSDF")
        if not b: continue
        if any(n.type=="VERTEX_COLOR" for n in nt.nodes): continue
        users=[o for o in bpy.data.objects if o.type=="MESH" and m.name in [s.material.name for s in o.material_slots if s.material]]
        if not users or not any(len(o.data.color_attributes) for o in users): continue
        cname=next(o.data.color_attributes[0].name for o in users if len(o.data.color_attributes))
        vcn=nt.nodes.new("ShaderNodeVertexColor"); vcn.layer_name=cname
        mul=nt.nodes.new("ShaderNodeMix"); mul.data_type="RGBA"; mul.blend_type="MULTIPLY"; mul.inputs[0].default_value=1.0
        bc=b.inputs["Base Color"]
        if bc.is_linked:
            src=bc.links[0].from_socket; nt.links.new(src,mul.inputs[6])
        else: mul.inputs[6].default_value=bc.default_value
        nt.links.new(vcn.outputs[0],mul.inputs[7]); nt.links.new(mul.outputs[2],bc)
# ground
bpy.ops.mesh.primitive_plane_add(size=600); g=bpy.context.object
gm=bpy.data.materials.new("ground"); gm.use_nodes=True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(0.16,0.32,0.07,1)
gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value=0.9
g.data.materials.append(gm)
# light
w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True
sky=w.node_tree.nodes.new("ShaderNodeTexSky"); sky.sky_type="NISHITA"; sky.sun_elevation=math.radians(38); sky.sun_rotation=math.radians(210)
sky.sun_intensity=0.0
bg=w.node_tree.nodes["Background"]; w.node_tree.links.new(sky.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=0.35
bpy.ops.object.light_add(type="SUN"); s=bpy.context.object; s.data.energy=4.0; s.data.angle=math.radians(3)
s.data.color=(1.0,0.9,0.75); s.rotation_euler=(math.radians(50),0,math.radians(-35))
# camera
c=(MN+MX)/2
import os
if os.environ.get("RV_FOCUS"): c=Vector(tuple(float(t) for t in os.environ["RV_FOCUS"].split(",")))
size=float(os.environ["RV_SIZE"]) if os.environ.get("RV_SIZE") else None
if size is None: size=max(MX.x-MN.x,(MX.z-MN.z)*res[0]/res[1]*0.9, MX.y-MN.y)
bpy.ops.object.camera_add(); cam=bpy.context.object; sc.camera=cam; cam.data.lens=40
d=size*1.25*dist+(0.3 if os.environ.get("RV_SIZE") else 2)
yr=math.radians(yaw); pr=math.radians(pitch)
# models face -Z in Godot -> +Y in Blender is back; front is -Y
cam.location=c+Vector((math.sin(yr)*math.cos(pr)*d,math.cos(yr)*math.cos(pr)*d,math.sin(pr)*d))
cam.rotation_euler=(c-cam.location).to_track_quat("-Z","Y").to_euler()
sc.render.engine="CYCLES"; sc.cycles.device="CPU"; sc.cycles.samples=samples; sc.cycles.use_denoising=False
sc.cycles.max_bounces=4
sc.render.resolution_x,sc.render.resolution_y=res; sc.render.filepath=out
sc.view_settings.view_transform="AgX"; sc.view_settings.look="AgX - Punchy" if "AgX - Punchy" in [l for l in []] else "None"
bpy.ops.render.render(write_still=True)
print("WROTE",out)
