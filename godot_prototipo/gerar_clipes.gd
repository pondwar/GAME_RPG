extends SceneTree

# Gera UM arquivo só com as animações (sem as cópias de textura que cada FBX traz).
# Uso: Godot --headless --path godot_prototipo --script res://gerar_clipes.gd
# Lê os FBX de res://_fontes/ e grava res://assets/clipes.res.

const FONTES := {
	"idle": "res://_fontes/idle.fbx",
	"andar": "res://_fontes/andar.fbx",
	"correr": "res://_fontes/correr.fbx",
	"golpe_h": "res://_fontes/golpe_h.fbx",
	"golpe_b": "res://_fontes/golpe_b.fbx",
	"pular": "res://_fontes/pular.fbx",
}

func _init() -> void:
	var biblioteca := AnimationLibrary.new()
	for nome in FONTES:
		var cena: Node = load(FONTES[nome]).instantiate()
		var ap := _achar(cena, AnimationPlayer) as AnimationPlayer
		var clipe: Animation = ap.get_animation(ap.get_animation_list()[0]).duplicate()
		for i in range(clipe.get_track_count() - 1, -1, -1):
			if clipe.track_get_type(i) == Animation.TYPE_POSITION_3D:
				clipe.remove_track(i)   # o deslocamento vem do código, não da animação
		clipe.loop_mode = Animation.LOOP_LINEAR if nome in ["idle", "andar", "correr"] else Animation.LOOP_NONE
		biblioteca.add_animation(nome, clipe)
		cena.free()
	var erro := ResourceSaver.save(biblioteca, "res://assets/clipes.res")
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
