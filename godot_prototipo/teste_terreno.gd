extends SceneTree

# Teste de conferencia: imprime o terreno em 64 pontos do mapa, para comparar com o JS (scratchpad/teste_terreno_js.mjs).

func _init() -> void:
	var m := MundoTerreno.new()
	for j in 8:
		for i in 8:
			var x := 1000.0 + i * (MundoTerreno.LARGURA_PX / 8.0)
			var y := 5000.0 + j * (MundoTerreno.ALTURA_PX / 8.0)
			var f := m.campos(m.wrap_x(x) / MundoTerreno.LARGURA_PX, m.clamp_y(y) / MundoTerreno.ALTURA_PX)
			var b := m.bioma(f)
			print("P %d %d %s %.6f %.6f %.6f %.6f" % [i, j, b, f["e"], f["m"], f["t"], f["c"]])
	quit()
