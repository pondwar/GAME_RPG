# regras_raciais.gd - Regras de raca do Suritto no Godot (so o que muda o que se ve e o andar).
# As rolagens (ataque, pericia, salvamento) sao decididas pelo servidor: GAME_RPG/server/src/regras_raciais.js.
# Este arquivo precisa bater com aquele (mesmos nomes de raca, mesma velocidade e mesmo tamanho).
#
# Uso: const RegrasRaciais = preload("res://regras_raciais.gd") e depois RegrasRaciais.fator_velocidade("anao").

const RACAS := {
	"humano": {"nome": "Humano", "tamanho": "Medio", "velocidade": 30},
	"elfo": {"nome": "Elfo", "tamanho": "Medio", "velocidade": 30},
	"anao": {"nome": "Anão", "tamanho": "Medio", "velocidade": 20},
	"halfling": {"nome": "Halfling", "tamanho": "Pequeno", "velocidade": 20},
	"draconato": {"nome": "Draconato", "tamanho": "Medio", "velocidade": 30},
	"gnomo": {"nome": "Gnomo", "tamanho": "Pequeno", "velocidade": 20},
	"meio_elfo": {"nome": "Meio-elfo", "tamanho": "Medio", "velocidade": 30},
	"meio_orc": {"nome": "Meio-orc", "tamanho": "Medio", "velocidade": 30},
	"tiferino": {"nome": "Tiferino", "tamanho": "Medio", "velocidade": 30},
}

static func valida(raca: String) -> String:
	return raca if RACAS.has(raca) else "humano"

static func nome(raca: String) -> String:
	return RACAS[valida(raca)]["nome"]

# 30 pes = andar normal; 20 pes (anao, halfling, gnomo) = 2/3 (D&D 3.5 SRD)
static func fator_velocidade(raca: String) -> float:
	return float(RACAS[valida(raca)]["velocidade"]) / 30.0

# visao na penumbra (elfo, meio-elfo, gnomo): enxerga o dobro de longe no cone de visao
static func visao_cone(raca: String) -> float:
	return 2.0 if valida(raca) in ["elfo", "meio_elfo", "gnomo"] else 1.0

# visao no escuro (anao, meio-orc, tiferino): ve a volta toda de perto, em preto e branco
static func visao_escuro(raca: String) -> bool:
	return valida(raca) in ["anao", "meio_orc", "tiferino"]

# bonus de ataque contra o tipo do alvo (3.5 SRD): anao +1 contra orc e goblinoide; gnomo +1 contra kobold e goblinoide
static func bonus_contra_tipo(raca: String, tipo: String) -> int:
	var r := valida(raca)
	if r == "anao" and tipo in ["orc", "goblinoide"]:
		return 1
	if r == "gnomo" and tipo in ["kobold", "goblinoide"]:
		return 1
	return 0

static func pequeno(raca: String) -> bool:
	return RACAS[valida(raca)]["tamanho"] == "Pequeno"

# bonus de CA por tamanho (Pequeno +1) - D&D 3.5 SRD
static func bonus_ca(raca: String) -> int:
	return 1 if pequeno(raca) else 0

# ---------------------------------------------------------------------------------------------
# Tela de criação de personagem (espelha js/ruleset.js e js/character_creation.js, com as decisões atuais:
# todo mundo nasce aldeão com 10 em tudo; bônus de raça +2/−2 com saldo zero; D&D 3.5 SRD como base)
# ---------------------------------------------------------------------------------------------

const ORDEM := ["humano", "elfo", "anao", "halfling", "draconato", "gnomo", "meio_elfo", "meio_orc", "tiferino"]

const ATRIBUTOS := [
	["forca", "FOR", "Força", "Golpes corpo a corpo, carregar peso, Atletismo"],
	["destreza", "DES", "Destreza", "Defesa, ataques à distância, Furtividade, caça"],
	["constituicao", "CON", "Constituição", "Pontos de vida, resistência, fôlego"],
	["inteligencia", "INT", "Inteligência", "Magia arcana do Mago, conhecimento, ofícios"],
	["sabedoria", "SAB", "Sabedoria", "Percepção, sobrevivência, magia divina e natural"],
	["carisma", "CAR", "Carisma", "Persuasão, liderança, magia do Bardo, Feiticeiro e Bruxo"],
]

# bônus de atributo (iguais a js/ruleset.js depois da migração 012: todas somam zero)
const BONUS := {
	"humano": {}, "meio_elfo": {},
	"elfo": {"destreza": 2, "constituicao": -2},
	"anao": {"constituicao": 2, "carisma": -2},
	"halfling": {"destreza": 2, "forca": -2},
	"draconato": {"forca": 2, "destreza": -2},
	"gnomo": {"constituicao": 2, "forca": -2},
	"meio_orc": {"forca": 2, "carisma": -2},
	"tiferino": {"carisma": 2, "forca": -2},
}

# altura do corpo em relação ao humano (js/ruleset.js LOOKS.scale)
const ESCALA_CORPO := {
	"humano": 1.0, "elfo": 0.97, "anao": 0.76, "halfling": 0.54, "draconato": 1.12,
	"gnomo": 0.6, "meio_elfo": 0.985, "meio_orc": 1.03, "tiferino": 0.985,
}

const DESCRICAO := {
	"humano": "Os mais numerosos e ambiciosos dos povos. Adaptáveis, constroem as vilas e cidades de Suritto.",
	"elfo": "Povo antigo e gracioso das florestas, de vida longa e sentidos apurados.",
	"anao": "Robustos mestres da pedra e do metal, teimosos e leais até o fim.",
	"halfling": "Pequenos, alegres e sortudos. Passam despercebidos onde ninguém mais passa.",
	"draconato": "Descendentes de dragões, orgulhosos e imponentes, com escamas e sopro elemental.",
	"gnomo": "Curiosos inventores, de energia inesgotável.",
	"meio_elfo": "Entre dois mundos, herdam a graça élfica e a ambição humana.",
	"meio_orc": "Fortes e intimidadores, carregam a fúria dos orcs e a disciplina dos humanos.",
	"tiferino": "Marcados por um pacto antigo com os planos inferiores: chifres, cauda e olhos brilhantes.",
}

# Traços: [texto, ativo]. ativo = já funciona no jogo hoje (servidor ou Godot); false = ainda em desenvolvimento.
const TRACOS := {
	"humano": [["1 talento extra e 4 perícias com +1 (você escolhe ao lado)", true]],
	"elfo": [
		["Visão na penumbra: cone de visão à noite com o dobro do alcance", true],
		["+2 em Percepção", true],
		["Imune a sono mágico; +2 contra encantamento", true],
		["Treino com espada longa, rapieira e arcos", false]],
	"anao": [
		["Visão no escuro: enxerga a volta toda perto, à noite", true],
		["Anda 2/3 da velocidade (20 pés), mas não perde ritmo com armadura pesada", true],
		["+2 contra veneno e magia", true],
		["+1 de ataque contra orcs e goblinoides", true],
		["+2 em Mineração, Metalurgia e Investigação (pedra e metal)", true],
		["Robustez: +1 de vida", true]],
	"halfling": [
		["Pequeno: +1 de defesa e +1 de ataque; anda 2/3 da velocidade", true],
		["Sortudo: rerrola um 1 natural", true],
		["+1 em todo teste de resistência; +2 contra medo", true],
		["+1 de ataque com arremesso e funda", true],
		["+2 em Furtividade, Atletismo e Percepção", true]],
	"draconato": [
		["Resistência a fogo (reduz o dano de fogo)", true],
		["Sopro de dragão (tecla Q): cone de fogo, 2d6, Reflexos pela metade, recarga de 8 s", true]],
	"gnomo": [
		["Pequeno: +1 de defesa e +1 de ataque; anda 2/3 da velocidade", true],
		["Visão na penumbra: cone de visão à noite com o dobro do alcance", true],
		["+2 contra ilusões", true],
		["+1 de ataque contra kobolds e goblinoides", true],
		["+2 em Percepção e Herbologia & Alquimia", true]],
	"meio_elfo": [
		["Visão na penumbra: cone de visão à noite com o dobro do alcance", true],
		["Imune a sono mágico; +2 contra encantamento", true],
		["+1 em Percepção; +2 em Diplomacia", true]],
	"meio_orc": [
		["Visão no escuro: enxerga a volta toda perto, à noite", true],
		["Ataques selvagens: crítico com um dado de dano a mais", false]],
	"tiferino": [
		["Visão no escuro: enxerga a volta toda perto, à noite", true],
		["Resistência infernal (reduz o dano de fogo)", true],
		["Repreensão infernal (tecla E): raio de fogo de 8 m, 2d6, Reflexos pela metade, recarga de 6 s", true]],
}

# Sopro de dragão (espelha SOPRO em regras_raciais.js): cone de 4 m, 60 graus, recarga de 8 s
const SOPRO_ALCANCE := 4.0
const SOPRO_MEIO_ANGULO := 0.5236
const SOPRO_RECARGA := 8.0

# Repreensão infernal (espelha MAGIA_INFERNAL em regras_raciais.js): raio reto de 8 m, recarga de 6 s
const MAGIA_ALCANCE := 8.0
const MAGIA_LARGURA := 0.8
const MAGIA_RECARGA := 6.0

# Humano: 1 talento extra e 4 perícias extras no 1º nível (espelha TALENTOS e PERICIAS_ESCOLHA em regras_raciais.js)
const PERICIAS_EXTRAS := 4
const TALENTOS := [
	["foco_arma", "Foco em Arma", "+1 de ataque"],
	["fortitude_maior", "Fortitude Maior", "+2 em resistência de Fortitude (veneno, doença)"],
	["reflexos_rapidos", "Reflexos Rápidos", "+2 em resistência de Reflexos (sopros, explosões)"],
	["vontade_ferro", "Vontade de Ferro", "+2 em resistência de Vontade (medo, encantos)"],
]
const PERICIAS := [
	["sobrevivencia", "Sobrevivência"], ["atletismo", "Atletismo"], ["furtividade", "Furtividade"],
	["percepcao", "Percepção"], ["oficio", "Ofício"], ["ladinagem", "Ladinagem"], ["diplomacia", "Diplomacia"],
	["enganacao", "Enganação"], ["investigacao", "Investigação"], ["intuicao", "Intuição"],
	["cavalgar", "Cavalgar"], ["arcanismo", "Arcanismo"], ["jogatina", "Jogatina"], ["atuacao", "Atuação"],
]

static func tem_magia(raca: String) -> bool:
	return valida(raca) == "tiferino"

static func tem_sopro(raca: String) -> bool:
	return valida(raca) == "draconato"

static func escala_corpo(raca: String) -> float:
	return float(ESCALA_CORPO[valida(raca)])

static func mod(v: int) -> int:
	return floori((v - 10) / 2.0)

# atributos de quem acabou de nascer: 10 em tudo (o aldeão do D&D) mais o bônus da raça
static func atributos_finais(raca: String) -> Dictionary:
	var f := {}
	var b: Dictionary = BONUS[valida(raca)]
	for a in ATRIBUTOS:
		f[a[0]] = 10 + int(b.get(a[0], 0))
	return f

# ficha do aldeão (js/ruleset.js sheet com a classe Aldeão: dado de vida 8, chave Força/Destreza, sem magia)
static func ficha(raca: String) -> Dictionary:
	var at := atributos_finais(raca)
	var anao := 1 if valida(raca) == "anao" else 0
	var forca := mod(int(at["forca"]))
	var des := mod(int(at["destreza"]))
	return {
		"pv": maxi(1, 8 + mod(int(at["constituicao"])) + anao) * 8,
		"pm": 20,
		"defesa": 10 + des + bonus_ca(raca),
		"ataque": 2 + maxi(forca, des),
		"iniciativa": des,
	}
