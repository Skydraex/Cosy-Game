import bpy, sys
from mathutils import Vector
for f in sys.argv[sys.argv.index("--")+1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f)
    arm=[o for o in bpy.data.objects if o.type=="ARMATURE"][0]
    vs=[o.matrix_world@v.co for o in bpy.data.objects if o.type=="MESH" and o.name!="Icosphere" for v in o.data.vertices]
    print("MESHES",[o.name for o in bpy.data.objects if o.type=="MESH"])
    top=max(v.z for v in vs); bot=min(v.z for v in vs)
    N=arm.data.bones["Neck"]; nz=(arm.matrix_world@N.tail_local).z
    front=[v for v in vs if abs(v.x)<0.02 and v.z>nz-0.1]
    fy=min(v.y for v in front)
    chin=min(v.z for v in front if v.y<fy+0.05 and v.z>nz-0.12)
    leg=(arm.matrix_world@arm.data.bones["LeftUpperLeg"].head_local).z
    print("MEASURE %s h=%.2f head=%.3f heads=%.2f crotch=%.2f(%.2f)"%(f.split("/")[-1],top-bot,top-chin,(top-bot)/(top-chin),leg,leg/(top-bot)))
