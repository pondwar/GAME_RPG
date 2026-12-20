extends SceneTree

# Gera UM arquivo só com as animações (sem as cópias de textura que cada FBX traz).
# Uso: Godot --headless --path godot_prototipo --script res://gerar_clipes.gd
# Lê os FBX de res://_fontes/ e grava res://assets/clipes_humano.res.

const H := "res://_fontes/humano/"
const FONTES := {
	# do pacote do Mixamo para o humano masculino (_fontes/humano)
	"idle": H + "idle.fbx",
	"andar": H + "andar.fbx",
	"correr": H + "correr.fbx",
	"pular": H + "pular.fbx",
	"virar_180": H + "virar_180.fbx",
	"virar_esq": H + "virar_esq.fbx",
	"virar_dir": H + "virar_dir.fbx",
	"virar_esq_90": H + "virar_esq_90.fbx",
	"virar_dir_90": H + "virar_dir_90.fbx",
	"andar_lado_esq": H + "andar_lado_esq.fbx",
	"andar_lado_dir": H + "andar_lado_dir.fbx",
	"correr_lado_esq": H + "correr_lado_esq.fbx",
	"correr_lado_dir": H + "correr_lado_dir.fbx",
	"iniciar_andar": H + "iniciar_andar.fbx",
	"parar_andar": H + "parar_andar.fbx",
	"correr_parar": H + "correr_parar.fbx",
	"cair": H + "cair.fbx",
	"aterrissar": H + "aterrissar.fbx",
	"cansado": H + "cansado.fbx",              # Sad Walk: andar cansado, sem fôlego
	# golpes: ainda são os da primeira rodada (mesmo esqueleto do Mixamo); trocar quando houver golpes novos
	"golpe_h": "res://_fontes/golpe_h.fbx",
	"golpe_b": "res://_fontes/golpe_b.fbx",
}
const EM_LACO := ["idle", "andar", "correr", "andar_lado_esq", "andar_lado_dir", "correr_lado_esq", "correr_lado_dir", "cair", "cansado"]

func _init() -> void:
	var biblioteca := AnimationLibrary.new()
	for nome in FONTES:
		var cena: Node = load(FONTES[nome]).instantiate()
		var ap := _achar(cena, AnimationPlayer) as AnimationPlayer
		var clipe: Animation = ap.get_animation(ap.get_animation_list()[0]).duplicate()
		for i in range(clipe.get_track_count() - 1, -1, -1):
			if clipe.track_get_type(i) == Animation.TYPE_POSITION_3D:
				clipe.remove_track(i)   # o deslocamento vem do código, não da animação
		clipe.loop_mode = Animation.LOOP_LINEAR if nome in EM_LACO else Animation.LOOP_NONE
		biblioteca.add_animation(nome, clipe)
		cena.free()
	var erro := ResourceSaver.save(biblioteca, "res://assets/clipes_humano.res")
	print("Clipes salvos (erro=%d): %s" % [erro, str(biblioteca.get_animation_list())])
	quit()

func _achar(no: Node, tipo) -> Node:
	if is_instance_of(no, tipo):
		return no
	for filho in no.get_children():
		var achado := _achar(filho, tipo)
		if achado:
			return achado
	return null
