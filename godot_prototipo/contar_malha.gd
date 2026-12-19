extends SceneTree

# Conta partes (malhas), triângulos e materiais do personagem. Só para diagnóstico.
# Uso: Godot --headless --path godot_prototipo --script res://contar_malha.gd

func _init() -> void:
	var cena: Node = load("res://assets/mulher.fbx").instantiate()
	var malhas: Array = []
	_achar_malhas(cena, malhas)
	var triangulos := 0
	var superficies := 0
	var materiais := {}
	for m in malhas:
		var mi := m as MeshInstance3D
		var mesh := mi.mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			superficies += 1
			var arrays := mesh.surface_get_arrays(s)
			var indices = arrays[Mesh.ARRAY_INDEX]
			var vertices = arrays[Mesh.ARRAY_VERTEX]
			if indices != null:
				triangulos += indices.size() / 3
			else:
				triangulos += vertices.size() / 3
			var mat := mesh.surface_get_material(s)
			materiais[str(mat)] = true
	print("PARTES (MeshInstance3D): ", malhas.size())
	print("SUPERFICIES (cada uma é uma chamada de desenho): ", superficies)
	print("TRIANGULOS: ", triangulos)
	print("MATERIAIS DISTINTOS: ", materiais.size())
	cena.free()
	quit()

func _achar_malhas(no: Node, saida: Array) -> void:
	if no is MeshInstance3D:
		saida.append(no)
	for filho in no.get_children():
		_achar_malhas(filho, saida)
