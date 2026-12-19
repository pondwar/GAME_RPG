import bpy, sys
args = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=args[0])
for o in bpy.data.objects:
    print("OBJ", o.type, o.name, "pai", o.parent.name if o.parent else None, "escala", tuple(round(v, 4) for v in o.scale), "rot", tuple(round(v, 3) for v in o.rotation_euler))
    if o.type == 'ARMATURE':
        m = o.matrix_world
        for nome in ('Hips', 'Head', 'LeftFoot'):
            b = [b for b in o.data.bones if b.name.endswith(nome)][0]
            print("   osso", nome, "no mundo:", tuple(round(v, 4) for v in (m @ b.head_local)))
    if o.type == 'MESH':
        zs = [(o.matrix_world @ v.co).z for v in o.data.vertices]
        ys = [(o.matrix_world @ v.co).y for v in o.data.vertices]
        print("   malha mundo: z de", round(min(zs), 4), "a", round(max(zs), 4), " y de", round(min(ys), 4), "a", round(max(ys), 4))
