import bpy, sys
from mathutils import Vector
def meas(f):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if f.endswith('.glb') or f.endswith('.gltf'):
        bpy.ops.import_scene.gltf(filepath=f)
    dg = bpy.context.evaluated_depsgraph_get()
    mn = Vector((1e9,)*3); mx=-mn
    for o in bpy.data.objects:
        if o.type!='MESH': continue
        if any(k in o.name for k in ("Shield","Sword","Icosphere","Axe","Staff","Wand","Crossbow","Dagger","Book","Mug","Cape")): continue
        e=o.evaluated_get(dg); me=e.to_mesh()
        for v in me.vertices:
            w=o.matrix_world@v.co; mn=Vector(map(min,mn,w)); mx=Vector(map(max,mx,w))
        e.to_mesh_clear()
    print("MEAS", f.split('/')[-1], "min", tuple(round(x,3) for x in mn), "max", tuple(round(x,3) for x in mx), "size", tuple(round(x,3) for x in (mx-mn)))
for f in sys.argv[1:]: meas(f)
