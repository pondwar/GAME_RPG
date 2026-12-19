extends SceneTree
# Teste de regras raciais (Godot): roda com --headless --script res://teste_regras_raciais.gd
const RR := preload("res://regras_raciais.gd")
func _init() -> void:
	var falhas := 0
	var casos := [
		["anao velocidade 2/3", absf(RR.fator_velocidade("anao") - 2.0 / 3.0) < 0.001],
		["halfling velocidade 2/3", absf(RR.fator_velocidade("halfling") - 2.0 / 3.0) < 0.001],
		["humano velocidade 1", absf(RR.fator_velocidade("humano") - 1.0) < 0.001],
		["gnomo pequeno", RR.pequeno("gnomo")],
		["halfling pequeno", RR.pequeno("halfling")],
		["anao nao pequeno", not RR.pequeno("anao")],
		["halfling CA +1", RR.bonus_ca("halfling") == 1],
		["humano CA +0", RR.bonus_ca("humano") == 0],
		["raca invalida vira humano", RR.valida("orc_inexistente") == "humano"],
		["nome do anao", RR.nome("anao") == "Anão"],
		["elfo visao cone x2", RR.visao_cone("elfo") == 2.0],
		["meio-elfo visao cone x2", RR.visao_cone("meio_elfo") == 2.0],
		["humano visao cone x1", RR.visao_cone("humano") == 1.0],
		["anao visao no escuro", RR.visao_escuro("anao")],
		["elfo sem visao no escuro", not RR.visao_escuro("elfo")],
		["anao +1 contra orc", RR.bonus_contra_tipo("anao", "orc") == 1],
		["anao +1 contra goblinoide", RR.bonus_contra_tipo("anao", "goblinoide") == 1],
		["gnomo +1 contra kobold", RR.bonus_contra_tipo("gnomo", "kobold") == 1],
		["humano +0 contra orc", RR.bonus_contra_tipo("humano", "orc") == 0],
		["elfo +0 contra orc", RR.bonus_contra_tipo("elfo", "orc") == 0],
	]
	for c in casos:
		var ok: bool = c[1]
		print(("OK   " if ok else "FALHA ") + str(c[0]))
		if not ok:
			falhas += 1
	print("RESULTADO: %d falha(s) de %d" % [falhas, casos.size()])
	quit(1 if falhas > 0 else 0)
