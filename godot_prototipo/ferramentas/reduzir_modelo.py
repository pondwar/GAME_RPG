# Reduz a malha de um personagem do Mixamo (FBX) no Blender, mantendo esqueleto e pesos.
# Uso: blender -b --python ferramentas/reduzir_modelo.py -- ENTRADA.fbx SAIDA.fbx TRIANGULOS_ALVO
#   ex: blender -b --python ferramentas/reduzir_modelo.py -- assets/humano/humano_m.fbx assets/humano/humano_m_10k.fbx 10000
import bpy
import sys

args = sys.argv[sys.argv.index("--") + 1:]
ENTRADA, SAIDA, ALVO = args[0], args[1], int(args[2])
APLICAR_ROTACAO = (args[3] == '1') if len(args) > 3 else False     # NAO aplicar: aplicada, o osso Quadril guarda 90 graus e os clipes do Mixamo deitam o boneco
BAKE_ESPACO = (args[4] == '1') if len(args) > 4 else True          # bake_space_transform do exportador FBX

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=ENTRADA)


def contar(objetos):
    total = 0
    for o in objetos:
        if o.type == 'MESH':
            for p in o.data.polygons:
                total += len(p.vertices) - 2
    return total


# O Mixamo entrega em centimetros: o Armature e o "world" vem com escala 0.01 e o personagem fica 100 vezes menor
# que o do Hi3D. Voltar essas escalas a 1 deixa o modelo no mesmo tamanho do resto do jogo (ESCALA em main.gd).
for o in bpy.data.objects:
    if o.type in ('ARMATURE', 'EMPTY') and abs(o.scale[0] - 1.0) > 1e-6:
        print("NORMALIZANDO ESCALA de", o.name, tuple(o.scale))
        o.scale = (1.0, 1.0, 1.0)

# aplica as escalas dentro do Blender (o Armature sai com escala 100x e deforma a malha no Godot)
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.data.objects:
    if o.type in ('ARMATURE', 'MESH'):
        o.select_set(True)
bpy.context.view_layer.objects.active = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
bpy.ops.object.transform_apply(location=False, rotation=APLICAR_ROTACAO, scale=True)

malhas = [o for o in bpy.data.objects if o.type == 'MESH']
antes = contar(malhas)
print("TRIANGULOS ANTES:", antes)
ratio = min(1.0, ALVO / max(1, antes))
for m in malhas:
    bpy.ops.object.select_all(action='DESELECT')
    m.select_set(True)
    bpy.context.view_layer.objects.active = m
    mod = m.modifiers.new("Reduzir", 'DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.ratio = ratio
    while m.modifiers[0].name != mod.name:      # reduz a malha antes de o esqueleto deformar
        bpy.ops.object.modifier_move_up(modifier=mod.name)
    bpy.ops.object.modifier_apply(modifier=mod.name)
print("TRIANGULOS DEPOIS:", contar(malhas))

bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.fbx(
    filepath=SAIDA, use_selection=False, object_types={'ARMATURE', 'MESH'}, add_leaf_bones=False,
    bake_anim=False, path_mode='COPY', embed_textures=False, global_scale=1.0,
    apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', bake_space_transform=BAKE_ESPACO,
)
print("SALVO:", SAIDA)
