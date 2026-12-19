extends SceneTree

# Teste de conferencia do mapa em pedacos: constroi os pedacos em volta do spawn e procura terra perto dele.

func _init() -> void:
	var mundo: Node3D = load("res://mundo.gd").new()
	root.add_child(mundo)
	mundo._ready()   # no teste (fora da cena) o _ready nao roda sozinho
	for i in 12:
		mundo.atualizar(Vector3.ZERO)
	print("PEDACOS ", mundo._chunks.size(), " fila ", mundo._fila.size())
	for chave in mundo._chunks.keys():
		var no: MeshInstance3D = mundo._chunks[chave]
		print("PEDACO ", chave, " pos ", no.position, " superficies ", no.mesh.get_surface_count(), " vertices ", no.mesh.get_faces().size())
	print("INFO0 ", mundo.info(Vector3(3977.0, 0.0, -17.7)))
	# procura terra perto do spawn (raio em metros)
	var t: MundoTerreno = mundo.terreno
	var achou := false
	for r in range(0, 400, 10):
		for a in 16:
			var ang := a * TAU / 16.0
			var x := cos(ang) * r
			var z := sin(ang) * r
			var x_px := t.wrap_x(x * 40.0)
			var y_px := t.clamp_y((z + 17511.0) * 40.0)
			var f := t.campos(x_px / MundoTerreno.LARGURA_PX, y_px / MundoTerreno.ALTURA_PX)
			var b := t.bioma(f)
			if not t.agua(b):
				print("TERRA a ", r, " m: x=%.1f z=%.1f bioma=%s" % [x, z, b])
				achou = true
				break
		if achou:
			break
	quit()
