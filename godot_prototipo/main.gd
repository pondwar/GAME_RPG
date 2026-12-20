extends Node3D

# Protótipo espelhando o movimento do jogo atual (js/game.js, js/boneco3d.js).
# Conversão: 1,8 m = 120 px (altura do boneco no jogo), então 100 px/s = 1,5 m/s.
# Mouse: botão DIREITO (clique ou segurado) = andar até o cursor; botão ESQUERDO = golpe virado para o cursor (segurado repete).
# Teclado: W = andar em direção ao cursor (segurado); Shift = correr (gasta estamina); Espaço = pular.
# Modo teste: rodar com "-- teste" tira capturas sozinho.

const FALA := {"idle": "res://assets/idle.fbx", "andar": "res://assets/andar.fbx", "correr": "res://assets/correr.fbx",
	"golpe_h": "res://assets/golpe_h.fbx", "golpe_b": "res://assets/golpe_b.fbx", "pular": "res://assets/pular.fbx"}
const ESCALA := 1.94
const RegrasRaciais := preload("res://regras_raciais.gd")
# presets de qualidade: modelo (triângulos) e textura de cada um
const QUALIDADES := {
	"baixo": {"modelo": "res://assets/humano/humano_m_10k.fbx", "textura": "res://assets/humano/humano_tex_1024.png"},
	"medio": {"modelo": "res://assets/humano/humano_m_40k.fbx", "textura": "res://assets/humano/humano_tex_2048.png"},
	"alto": {"modelo": "res://assets/humano/humano_m_100k.fbx", "textura": "res://assets/humano/humano_m_0.png"},
	"ultra": {"modelo": "res://assets/humano/humano_m_max.fbx", "textura": "res://assets/humano/humano_m_0.png"},
}
const PX_POR_M := 120.0 / 1.8
const FATOR_VELOCIDADE := 1.4              # ajuste de teste: andar e correr ~40% mais rápidos que o JS
const VEL_ANDAR := 100.0 / PX_POR_M * FATOR_VELOCIDADE     # 2,1 m/s (JS: 1,5)
const VEL_CORRER := 260.0 / PX_POR_M * FATOR_VELOCIDADE    # 5,5 m/s (JS: 3,9)
const VEL_EXAUSTO := 60.0 / PX_POR_M         # 0,9 m/s
const ACEL := 13.5
const MOVIMENTO_MIN := 7.0 / PX_POR_M
const PARADA_SEGURAR := 18.0 / PX_POR_M     # botão direito segurado para a 0,27 m do cursor
const PARADA_CLIQUE := 10.0 / PX_POR_M      # clique direito para a 0,15 m do ponto
const PARADA_W := 16.0 / PX_POR_M           # W para a 0,24 m do cursor
const RAIO_PE := 13.0 / PX_POR_M
const ESTAMINA_MAX := 100.0
const REGEN_PARADO := 8.0
const REGEN_ANDANDO := 5.0
const CUSTO_CORRER := 15.0                   # por segundo
const LIMITE_FOLEGO := 25.0                  # sai do exausto com 25
const FOLEGO_ACABOU := 3.0                   # abaixo disso não corre mais: conta como exausto (antes ficava oscilando em volta de 3, o "tremilique")
const CUSTO_PULO := 8.0
const CUSTO_GOLPE := 7.0                     # espada (js/combate.js)
const TEMPO_GOLPE := 1.1                     # ritmo da espada (js/combate.js)
const FILA_GOLPE := 0.35
const DURACAO_PULO := 0.65
const ALTURA_PULO := 0.6                    # m (antes 0,33: baixo demais no 3D)
const TAMANHO_MAPA := 60.0
const ZOOM_MIN := 3.0                     # altura da tela no zoom mais perto (m)
const ZOOM_MAX := 12.0                    # altura da tela no zoom mais longe (m)
const ZOOM_PASSO := 1.12                  # cada volta da roda muda 12%
# raio de carregamento: 4x o raio visível no zoom mais longe (~1,24 x altura da tela no chão)
const CARREGAR_RAIO := 4.0 * 1.24 * ZOOM_MAX

var pivo: Node3D
var personagem: Node3D
var anim: AnimationPlayer
var esqueleto: Skeleton3D
var camera: Camera3D
var base_y := 0.0

# estado do jogador
var vel := Vector2.ZERO
var destino = null                  # ponto do clique direito (andar até lá)
var estamina := ESTAMINA_MAX
var exausto := false
var movendo := false
var correndo := false
var pulando := false
var progresso_pulo := 0.0
var proximo_golpe := 0.0
var atacando_ate := 0.0
var pedido_golpe := false
var golpe_n := 0
var ultimo_clipe := ""

# entrada (real ou simulada no teste)
var cursor := Vector3.ZERO
var r_segurado := false
var w_segurado := false
var esq_segurado := false
var shift_segurado := false

var obstaculos: Array = []
var tempo := 0.0
var teste := false
var _andar := false                    # teste de caminhada pelo mapa (-- teste andar)
const ROTA_ANDAR := [
	[1.0, "captura", "a0_elmford"],
	[1.5, "r", [true, Vector3(3977.0 + 40.0, 0, -17.7)]],
	[9.5, "r", [false, null]],
	[9.7, "captura", "a1_andou_40m"],
	[10.0, "tp", Vector3(3977.0 + 925.0, 0, -17.7)],
	[12.0, "captura", "a2_colinas_925m"],
	[12.5, "tp", Vector3(3977.0 + 3025.0, 0, -17.7)],
	[14.5, "captura", "a3_gallia_3km"],
	[15.0, "tp", Vector3(7577.0, 0, -17.7)],
	[17.0, "captura", "a4_floresta_densa_7km"],
	[17.5, "tp", Vector3(8052.0, 0, -17.7)],
	[19.5, "captura", "a5_mar_8km"],
	[20.0, "tp", Vector3(3977.0 + 23400.0, 0, -17.7)],
	[22.0, "captura", "a6_neve_23km"],
	[22.5, "tp", Vector3(3977.0 + 46325.0, 0, -17.7)],
	[24.5, "captura", "a7_norte_asiatico_46km"],
	[25.0, "tp", Vector3(166400.0, 0, -17.7)],
	[27.0, "captura", "a8_borda_leste"],
	[27.5, "tp", Vector3(166520.0, 0, -17.7)],
	[29.5, "captura", "a9_volta_do_mundo"],
	[30.0, "sair", null]]
var passos: Array = []

# rede (servidor em tempo real)
var rede: Node
var outros: Dictionary = {}          # id -> Node3D: outros jogadores (bonecos simples por enquanto)
var _tempo_envio := 0.0
var _nome := "Jogador"
var treino_raiz: Node3D = null          # boneco de treino (fatia 1): a posição e a vida vêm do servidor
var treino_corpo: MeshInstance3D
var _faixas_ocupadas := {}              # faixas (alturas) em uso pelos resultados que estão na tela
var treino_rotulo: Label3D
var _clipes: Dictionary = {}         # nome -> Animation (carregados uma vez)
var qualidade := "medio"             # chave de QUALIDADES: baixo, medio, alto ou ultra
var raca := "humano"                 # raca do personagem (regras_raciais.gd); vai para o servidor no entrar
var _painel_salvamento: Label = null
var _tela = null
var _escolha_humana := {}              # humano: talento extra e 4 perícias (vão ao servidor no entrar)
var _sopro_pronto_em := 0.0           # instante em que o sopro de dragão volta a ficar pronto
var _painel_sopro: Label = null
var _magia_pronta_em := 0.0           # repreensão infernal do tiferino
var _painel_magia: Label = null
var em_menu := false                   # tela de criação aberta: o jogo espera
var esc_raca := 1.0                    # altura do corpo da raça (regras_raciais.gd)
var noite_ligada := false              # tecla N: escurece o mapa e deixa so o cone e o circulo de visao
var _noite: ColorRect = null
var _ultima_dir := Vector2(0, 1)       # para onde o personagem olha (x, z)
# virar: clipes do Mixamo (graus de giro em Y que cada um faz, medidos no Godot) em vez do estalo
const PULO_ABRE_BRACO := 50.0           # graus que cada braço abre no pulo
const PULO_DOBRA_JOELHO := 50.0
const VIRADAS := {"virar_esq_90": 89.0, "virar_dir_90": -103.0, "virar_180": -180.0, "virar_esq": 172.0}
const VIRAR_VEL := 3.2                  # os clipes de virar duram ~1 s: tocados 3,2x mais rápidos (~0,3 s)
const VIRAR_MIN_PARADO := 60.0          # parado: vira com clipe a partir de 60 graus
const VIRAR_MIN_ANDANDO := 110.0        # andando: só inverte o rumo com clipe (menos que isso gira suave)
const GIRO_SUAVE := 9.4                 # rad/s (~540 graus/s) para as viradas pequenas
const VEL_CLIPE := {"virar_esq_90": 3.2, "virar_dir_90": 3.2, "virar_180": 3.2, "virar_esq": 3.2, "parar_andar": 2.4}
const PAUSA_ENTRE_VIRADAS := 0.5        # depois de uma virada com clipe, giros pequenos até passar esse tempo (evita tremer)
const PLANTAR_GOLPE := 1.6              # golpe parado: pés plantados por esse tempo (o clipe inteiro dura 2,4 s)
const GOLPE_ANDANDO := 1.6              # golpe andando: só o tronco golpeia, 1,6x mais rápido (~1,5 s)
var virando := false
var _vir_clipe := ""
var _vir_rot0 := 0.0
var _vir_resid := 0.0                   # o que o clipe não cobre: o pivô gira esse resto
var _vir_total := 0.0                   # giro do próprio clipe (em radianos)
var _corte := false                     # próxima troca de clipe sem mistura (logo depois da virada)
var _fase := ""                         # "parar_andar": transição curta
var _prox_virada := 0.0
var anim_sup: AnimationPlayer           # camada do tronco: golpe enquanto as pernas seguem andando
var _ataque_sup := false
# cansaço: sem fôlego, anda uns segundos no Sad Walk; tentar correr sem fôlego só dá uns 2 passos e alonga o cansaço
const CANSACO_BASE := 2.0               # s de Sad Walk quando o fôlego acaba (uns 2 passos)
const CANSACO_POR_TENTATIVA := 1.5      # s a mais a cada vez que tenta correr sem fôlego
const CANSACO_MAX := 6.5
const PASSOS_CORRIDA := 0.7             # s que ainda corre ao tentar sem fôlego (uns 2 passos)
var cansado_ate := 0.0
var _tentativas := 0
var _esforco := 0.0
var _barra_estamina: ProgressBar = null
var _rotulo_estamina: Label = null
var _fase_ate := 0.0
var _estava_movendo := false
var _mov_candidato := false
var _mov_desde := 0.0
var _leve: PackedStringArray = []    # teste de desempenho (?leve=anim,rotulo,espada): desliga partes dos remotos

func _ready() -> void:
	teste = "teste" in OS.get_cmdline_user_args()
	qualidade = _ler_qualidade()
	raca = _ler_raca()
	var args_menu := OS.get_cmdline_user_args()
	pivo = Node3D.new()
	add_child(pivo)
	base_y = 0.0                # modelo do Mixamo: a origem já está nos pés
	_carregar_clipes()
	personagem = _instanciar_boneco()
	pivo.add_child(personagem)
	anim = _achar(personagem, AnimationPlayer)
	esqueleto = _achar(personagem, Skeleton3D)
	anim_sup = AnimationPlayer.new()
	anim_sup.name = "AnimacaoTronco"
	personagem.add_child(anim_sup)               # depois da principal: o tronco vence nas juntas que os dois mexem
	anim_sup.root_node = anim.root_node
	var bib_sup := AnimationLibrary.new()
	anim_sup.add_animation_library("", bib_sup)
	for g in ["golpe_h_sup", "golpe_b_sup"]:
		bib_sup.add_animation(g, _clipes[g])
	_montar_mapa()
	_montar_luz_e_camera()
	_tocar("idle")
	_andar = teste and "andar" in OS.get_cmdline_user_args()
	if not teste or _andar or "cansaco" in OS.get_cmdline_user_args():
		_montar_interface()
	_aplicar_raca()
	if teste and "menu" in args_menu:
		# teste visual da tela de criação: escolhe a raça do argumento e tira uma captura (-- teste menu raca=anao)
		_abrir_criacao()
		passos = [[1.5, "captura", "menu_" + raca], [2.0, "confirmar", null], [3.5, "captura", "menu_depois_" + raca], [3.8, "sair", null]]
	elif not teste:
		if _raca_explicita():
			_conectar_rede()           # raça vinda da linha de comando ou da URL: pula a tela de criação
		else:
			_abrir_criacao()
	if teste and "menu" in args_menu:
		pass
	elif teste and "sopro" in args_menu:
		# teste visual do sopro de dragão: sopra para a direita (-- teste sopro raca=draconato)
		passos = [[1.0, "sopro", Vector3(3979.0, 0.0, -17.7)], [1.2, "captura", "sopro_" + raca], [2.2, "sair", null]]
	elif teste and "noite" in OS.get_cmdline_user_args():
		# teste visual da noite: tira uma captura parada com a visao da raca (-- noite raca=anao)
		_montar_noite()
		_alternar_noite()
		var on := pivo.position
		passos = [[1.0, "captura", "noite_parado_" + raca], [1.2, "r", [true, on + Vector3(30, 0, 0)]], [2.2, "captura", "noite_andando_" + raca],
			[2.4, "r", [true, on + Vector3(30, 0, 30)]], [3.6, "captura", "noite_virou_" + raca], [3.8, "r", [false, null]], [4.0, "sair", null]]
	elif teste and "cansaco" in OS.get_cmdline_user_args():
		# corre até acabar o fôlego e continua tentando correr (-- teste cansaco)
		camera.size = 5.0
		var o3 := pivo.position
		passos = [[0.5, "shift", true], [0.5, "r", [true, o3 + Vector3(3000, 0, 0)]], [20.0, "sair", null]]
		for i in 190:
			passos.append([0.5 + i * 0.1, "log", null])
		for t in [4.0, 7.6, 8.4, 12.0]:
			passos.append([t, "captura", "cansaco_%d" % int(t * 10)])
		passos.sort_custom(func(x, y): return x[0] < y[0])
	elif teste and "golpeandar" in OS.get_cmdline_user_args():
		# golpe enquanto corre: o tronco golpeia e as pernas seguem (-- teste golpeandar)
		camera.size = 5.0
		var o2 := pivo.position
		passos = [[1.0, "shift", true], [1.0, "r", [true, o2 + Vector3(30, 0, 10)]], [2.5, "esq", true], [2.6, "esq", false], [5.0, "r", [false, null]], [6.0, "sair", null]]
		for i in 45:
			passos.append([1.0 + i * 0.1, "log", null])
		for t in [2.8, 3.1, 3.4, 3.9]:
			passos.append([t, "captura", "golpeandar_%d" % int(t * 10)])
		passos.sort_custom(func(x, y): return x[0] < y[0])
	elif teste and "virar" in OS.get_cmdline_user_args():
		# teste da virada: parado vira 90 graus, anda, depois inverte o rumo andando (-- teste virar)
		camera.size = 5.0
		var o := pivo.position
		passos = [[1.0, "r", [true, o + Vector3(30, 0, 0)]], [3.2, "r", [true, o + Vector3(-30, 0, 0)]], [5.5, "r", [false, null]],
			[6.0, "r", [true, o + Vector3(-30, 0, 30)]], [7.0, "r", [false, null]], [8.0, "sair", null]]
		for i in 70:
			passos.append([1.0 + i * 0.1, "log", null])
		passos.sort_custom(func(x, y): return x[0] < y[0])
		for t in [1.15, 1.3, 1.5, 3.3, 3.5, 3.7]:
			passos.append([t, "captura", "virar_%d" % int(t * 100)])
		passos.sort_custom(func(x, y): return x[0] < y[0])
	elif teste and _arg_clipe() != "":
		# visualizador de clipe: toca o clipe e tira capturas em tempos fixos (-- teste clipe=iniciar_andar)
		camera.size = 4.0
		var nome_clipe := _arg_clipe()
		for x in OS.get_cmdline_user_args():
			if x.begins_with("giro="):
				pivo.rotation.y = deg_to_rad(float(x.substr(5)))
		var dur: float = _clipes[nome_clipe].length
		passos = [[0.5, "tocar", nome_clipe]]
		for i in 6:
			passos.append([0.5 + dur * i / 6.0 * 1.0, "captura", "clipe_%s_%d" % [nome_clipe, i]])
		passos.append([0.5 + dur + 0.3, "sair", null])
	elif _andar:
		camera.size = ZOOM_MAX
		passos = ROTA_ANDAR.duplicate(true)
	elif teste:
		passos = [
			[1.5, "captura", "1_parado"],
			[1.6, "r", [true, Vector3(4, 0, 2)]],
			[2.3, "captura", "2_direito_segurado"],
			[2.8, "r", [false, null]],
			[3.2, "w", [true, Vector3(-3, 0, -2)]],
			[3.7, "captura", "3_w_andando"],
			[3.9, "w", [false, null]],
			[4.0, "shift", true],
			[4.05, "r", [true, Vector3(8, 0, 6)]],
			[4.7, "captura", "4_correndo"],
			[4.8, "r", [false, null]],
			[4.85, "shift", false],
			[5.0, "esq", true],
			[5.15, "captura", "5_golpe"],
			[5.3, "esq", false],
			[5.8, "espaco", null],
			[5.95, "captura", "6_pulo"],
			[7.2, "sair", null]]

func _carregar_clipes() -> void:
	# carrega os clipes do Mixamo uma vez só; todos os bonecos (o seu e os outros) usam os mesmos
	# um arquivo só com todas as animações (gerado por gerar_clipes.gd), sem cópias de textura
	var biblioteca := load("res://assets/clipes_humano.res") as AnimationLibrary
	for nome in biblioteca.get_animation_list():
		_clipes[String(nome)] = biblioteca.get_animation(nome)
	for g in ["golpe_h", "golpe_b"]:
		_clipes[g + "_sup"] = _so_tronco(_clipes[g])
	_clipes["pulo"] = _criar_pulo(_clipes["idle"])

func _so_tronco(original: Animation) -> Animation:
	# cópia do golpe sem quadril, pernas e pés: o tronco e os braços golpeiam e as pernas seguem a caminhada
	var c := original.duplicate() as Animation
	for t in range(c.get_track_count() - 1, -1, -1):
		var osso := String(c.track_get_path(t)).get_slice(":", 1)
		if "Hips" in osso or "Leg" in osso or "Foot" in osso or "Toe" in osso:
			c.remove_track(t)
	return c

func _criar_pulo(base: Animation) -> Animation:
	# pulo próprio: pose parada, joelhos dobram no impulso, braços abrem e voltam junto ao corpo
	var c := Animation.new()
	c.length = DURACAO_PULO
	var abertura := {"LeftArm": Vector3(1, 0, 0), "RightArm": Vector3(1, 0, 0)}     # eixo X com sinal negativo abre os dois braços (medido)
	for t in base.get_track_count():
		if base.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var caminho := base.track_get_path(t)
		var osso := String(caminho).get_slice(":", 1).replace("mixamorig_", "")
		var q0: Quaternion = base.rotation_track_interpolate(t, 0.0)
		var n := c.add_track(Animation.TYPE_ROTATION_3D)
		c.track_set_path(n, caminho)
		var meio := q0
		if abertura.has(osso):
			meio = q0 * Quaternion(abertura[osso], deg_to_rad(-PULO_ABRE_BRACO))
		elif osso == "LeftLeg" or osso == "RightLeg":
			meio = q0 * Quaternion(Vector3(1, 0, 0), deg_to_rad(-PULO_DOBRA_JOELHO))
		elif osso == "LeftUpLeg" or osso == "RightUpLeg":
			meio = q0 * Quaternion(Vector3(1, 0, 0), deg_to_rad(PULO_DOBRA_JOELHO * 0.5))
		c.rotation_track_insert_key(n, 0.0, q0)
		c.rotation_track_insert_key(n, DURACAO_PULO * 0.35, meio)
		c.rotation_track_insert_key(n, DURACAO_PULO * 0.7, meio)
		c.rotation_track_insert_key(n, DURACAO_PULO, q0)
	return c

func _instanciar_boneco(com_espada: bool = true) -> Node3D:
	# boneco completo: modelo, clipes, espada na mão direita
	var b: Node3D = (load(QUALIDADES[qualidade].modelo) as PackedScene).instantiate()
	b.scale = Vector3.ONE * ESCALA
	b.position = Vector3(0, base_y, 0)
	_textura_se_faltar(b)
	var ap := _achar(b, AnimationPlayer) as AnimationPlayer
	if ap == null:
		# o GLB reduzido vem sem animações: cria o nó que toca os clipes do Mixamo
		ap = AnimationPlayer.new()
		ap.name = "AnimacaoMixamo"
		b.add_child(ap)
		ap.root_node = NodePath("../Armature")   # os clipes do Mixamo começam em "Skeleton3D"
	var biblioteca: AnimationLibrary = ap.get_animation_library("") if ap.has_animation_library("") else null   # sem checar, o Godot imprime erro
	if biblioteca == null:
		biblioteca = AnimationLibrary.new()
		ap.add_animation_library("", biblioteca)
	for nome in _clipes:
		biblioteca.add_animation(nome, _clipes[nome])
	if com_espada:
		_montar_espada_em(_achar(b, Skeleton3D) as Skeleton3D)
	return b

func _tocar(nome: String) -> void:
	if ultimo_clipe == nome:
		return
	ultimo_clipe = nome
	anim.play(nome, 0.0 if _corte else 0.15)
	_corte = false

# ---------- mapa de teste ----------

func _montar_mapa() -> void:
	# fatia 3: mapa de Ares, igual ao JS (mundo.gd). O terreno de teste antigo ficou em _montar_mapa_antigo.
	mundo = load("res://mundo.gd").new()
	add_child(mundo)
	pivo.position = Vector3(3977.0, 0.0, -17.7)   # centro da vila inicial (Elmford) no JS: x 159084, y 699732 px

func _montar_mapa_antigo() -> void:
	var chao := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(TAMANHO_MAPA, TAMANHO_MAPA)
	chao.mesh = plano
	var material := StandardMaterial3D.new()
	material.albedo_texture = _xadrez()
	material.uv1_scale = Vector3(TAMANHO_MAPA / 2.0, TAMANHO_MAPA / 2.0, 1)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	chao.material_override = material
	add_child(chao)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 40:
		var x := rng.randf_range(-TAMANHO_MAPA / 2.0 + 2, TAMANHO_MAPA / 2.0 - 2)
		var z := rng.randf_range(-TAMANHO_MAPA / 2.0 + 2, TAMANHO_MAPA / 2.0 - 2)
		if Vector2(x, z).length() < 3.0:
			continue
		if rng.randf() < 0.6:
			_arvore(x, z)
		else:
			_pedra(x, z)

func _xadrez() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var par := ((x / 32) + (y / 32)) % 2 == 0
			img.set_pixel(x, y, Color(0.42, 0.52, 0.34) if par else Color(0.36, 0.45, 0.29))
	return ImageTexture.create_from_image(img)

func _arvore(x: float, z: float) -> void:
	var raiz := Node3D.new()
	raiz.position = Vector3(x, 0, z)
	add_child(raiz)
	raiz.add_child(_caixa(Vector3(0.25, 1.4, 0.25), Vector3(0, 0.7, 0), Color(0.35, 0.22, 0.12)))
	var copa := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.9
	esfera.height = 1.8
	copa.mesh = esfera
	copa.position = Vector3(0, 2.1, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.4, 0.16)
	copa.material_override = mat
	raiz.add_child(copa)
	obstaculos.append({"pos": Vector2(x, z), "raio": 0.35})

func _pedra(x: float, z: float) -> void:
	var raiz := Node3D.new()
	raiz.position = Vector3(x, 0, z)
	add_child(raiz)
	raiz.add_child(_caixa(Vector3(0.8, 0.5, 0.7), Vector3(0, 0.25, 0), Color(0.5, 0.5, 0.52)))
	obstaculos.append({"pos": Vector2(x, z), "raio": 0.5})

func _empurrar_dos_obstaculos() -> void:
	var p := Vector2(pivo.position.x, pivo.position.z)
	for o in obstaculos:
		var d: Vector2 = p - o.pos
		var minimo: float = o.raio + RAIO_PE
		if d.length() < minimo and d.length() > 0.0001:
			p = o.pos + d.normalized() * minimo
	pivo.position.x = p.x
	pivo.position.z = p.y

# ---------- espada, câmera e luz ----------

func _montar_espada_em(sk: Skeleton3D) -> void:
	var mao := _achar_osso(sk, "RightHand")
	if mao == "":
		push_error("Osso da mão direita não encontrado")
		return
	var ancora := BoneAttachment3D.new()
	ancora.bone_name = mao
	sk.add_child(ancora)
	ancora.add_child(_caixa(Vector3(0.025, 0.12, 0.025), Vector3(0, 0.0, 0), Color(0.35, 0.22, 0.1)))
	ancora.add_child(_caixa(Vector3(0.16, 0.025, 0.035), Vector3(0, 0.07, 0), Color(0.35, 0.22, 0.1)))
	ancora.add_child(_caixa(Vector3(0.035, 0.5, 0.008), Vector3(0, 0.34, 0), Color(0.75, 0.78, 0.82)))

func _caixa(tamanho: Vector3, pos: Vector3, cor: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tamanho
	m.mesh = b
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	m.material_override = mat
	return m

func _montar_luz_e_camera() -> void:
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-55, -30, 0)
	add_child(luz)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.5
	add_child(camera)
	camera.current = true

func _seguir_camera() -> void:
	var alvo := pivo.position + Vector3(0, 0.9, 0)
	camera.position = alvo + Vector3(1, 1, 1).normalized() * 20.0   # isométrica, 35° como no jogo atual
	camera.look_at(alvo, Vector3.UP)

# ---------- entrada ----------

func _process(delta: float) -> void:
	if mundo != null:
		mundo.atualizar(pivo.position)
		_tempo_local -= delta
		if _tempo_local <= 0.0 and _painel_local != null:
			_tempo_local = 0.25
			_painel_local.text = mundo.info(pivo.position)
	tempo += delta
	_atualizar_noite()
	_atualizar_painel_sopro()
	_atualizar_painel_magia()
	var agora := Time.get_ticks_msec() / 1000.0
	if teste:
		_rodar_teste()
	elif not em_menu:
		_ler_entrada()
	if (esq_segurado or pedido_golpe) and agora >= max(proximo_golpe, atacando_ate):   # espera o golpe anterior terminar
		_golpear(agora)
		pedido_golpe = false
	_atualizar_movimento(delta, agora)
	_empurrar_dos_obstaculos()
	_seguir_camera()
	_escolher_animacao(agora)
	_atualizar_estamina_ui()
	if not teste:
		_enviar_posicao(delta)

func _unhandled_input(evento: InputEvent) -> void:
	if teste or em_menu:
		return
	if evento is InputEventMouseButton and evento.pressed and camera != null:
		if evento.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = clampf(camera.size / ZOOM_PASSO, ZOOM_MIN, ZOOM_MAX)   # roda para cima: aproxima
			return
		if evento.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = clampf(camera.size * ZOOM_PASSO, ZOOM_MIN, ZOOM_MAX)   # roda para baixo: afasta
			return
	if evento is InputEventMouseButton and evento.pressed:
		var ponto = _ponto_no_chao(evento.position)
		if evento.button_index == MOUSE_BUTTON_RIGHT and ponto != null:
			destino = ponto                      # clique direito: anda até o ponto
		elif evento.button_index == MOUSE_BUTTON_LEFT:
			var falta: float = proximo_golpe - Time.get_ticks_msec() / 1000.0
			if falta < FILA_GOLPE:
				pedido_golpe = true             # clique um pouco antes do ritmo: guarda o golpe
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_SPACE:
		_pular()
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_N:
		_alternar_noite()
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_Q:
		_soprar()
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_E:
		_lancar_magia()

func _ler_entrada() -> void:
	var ponto = _ponto_no_chao(get_viewport().get_mouse_position())
	if ponto != null:
		cursor = ponto
	r_segurado = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	w_segurado = Input.is_key_pressed(KEY_W)
	esq_segurado = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	shift_segurado = Input.is_key_pressed(KEY_SHIFT)

func _ponto_no_chao(pos_tela: Vector2):
	var origem := camera.project_ray_origin(pos_tela)
	var sentido := camera.project_ray_normal(pos_tela)
	return Plane(Vector3.UP, 0.0).intersects_ray(origem, sentido)

func _rodar_teste() -> void:
	while passos.size() > 0 and tempo >= passos[0][0]:
		var p = passos.pop_front()
		match p[1]:
			"captura": _capturar(p[2])
			"tp":
				pivo.position = p[2]
				destino = null
			"r":
				r_segurado = p[2][0]
				if p[2][1] != null:
					cursor = p[2][1]
					if p[2][0] == false:
						pass
				if p[2][0]:
					destino = null
			"w":
				w_segurado = p[2][0]
				if p[2][1] != null:
					cursor = p[2][1]
			"shift": shift_segurado = p[2]
			"esq": esq_segurado = p[2]
			"espaco": _pular()
			"log": print("t=%.1f clipe=%-10s vel=%.2f est=%3d exausto=%s cansado=%s tent=%d" % [tempo, ultimo_clipe, vel.length(), int(estamina), exausto, tempo < cansado_ate, _tentativas])
			"tocar":
				anim.play(p[2], 0.0)
				ultimo_clipe = p[2]
				atacando_ate = 9999.0
			"sopro":
				cursor = p[2]
				_soprar()
				_lancar_magia()
			"confirmar":
				if _tela != null and is_instance_valid(_tela):
					_tela.nome = "Teste"
					_tela.pericias = ["atletismo", "percepcao", "furtividade", "diplomacia"]
					_tela._confirmar()
			"sair":
				print("Teste concluído")
				get_tree().quit()

# ---------- rede (outros jogadores) ----------

func _conectar_rede() -> void:
	rede = load("res://rede.gd").new()
	add_child(rede)
	var endereco := "ws://127.0.0.1:3000/ws"
	if OS.has_feature("web"):
		# na versão web dá para escolher o servidor e o nome pela barra de endereço: ?servidor=ws://...&nome=Ana
		var srv = JavaScriptBridge.eval("new URLSearchParams(location.search).get('servidor') || ''")
		if typeof(srv) == TYPE_STRING and srv != "":
			endereco = srv
		var nome = JavaScriptBridge.eval("new URLSearchParams(location.search).get('nome') || ''")
		if typeof(nome) == TYPE_STRING and nome != "":
			_nome = nome
		var lv = JavaScriptBridge.eval("new URLSearchParams(location.search).get('leve') || ''")
		if typeof(lv) == TYPE_STRING and lv != "":
			_leve = lv.split(",")
	rede.bem_vindo.connect(func(_id): rede.enviar({"type": "entrar", "nome": _nome, "raca": raca, "talento": _escolha_humana.get("talento", ""), "pericias": _escolha_humana.get("pericias", [])}))
	rede.estado.connect(_atualizar_outros)
	rede.golpe_recebido.connect(_golpe_de_outro)
	rede.rolagem_recebida.connect(_mostrar_rolagem)
	rede.treino_recebido.connect(_atualizar_treino)
	rede.resultado_teste_recebido.connect(_mostrar_teste)
	rede.resultado_salvamento_recebido.connect(_mostrar_salvamento)
	rede.sopro_recebido.connect(_ao_sopro)
	rede.magia_recebida.connect(_ao_magia)
	rede.magia_recusada.connect(func(ms): _magia_pronta_em = Time.get_ticks_msec() / 1000.0 + ms / 1000.0)
	rede.sopro_recusado.connect(func(ms): _sopro_pronto_em = Time.get_ticks_msec() / 1000.0 + ms / 1000.0)
	rede.conectar(endereco)

func _enviar_posicao(delta: float) -> void:
	_tempo_envio += delta
	if rede == null or _tempo_envio < 0.1 or not rede.conectado():
		return
	_tempo_envio = 0.0
	rede.enviar({"type": "pos", "x": pivo.position.x, "z": pivo.position.z, "rot": pivo.rotation.y, "anim": ultimo_clipe})

func _atualizar_outros(lista: Array) -> void:
	var vistos := {}
	for j in lista:
		var id := int(j.get("id", -1))
		if id < 0 or id == rede.meu_id:
			continue
		vistos[id] = true
		if not outros.has(id):
			outros[id] = _criar_boneco_outro(String(j.get("nome", "?")))
		var no: Node3D = outros[id]
		var rotulo: Label3D = no.get_node("Rotulo")
		if rotulo.text != String(j.get("nome", "")):
			rotulo.text = String(j.get("nome", "?"))      # o nome pode chegar depois do boneco
		var alvo := Vector3(float(j.get("x", 0)), 0.0, float(j.get("z", 0)))
		no.position = no.position.lerp(alvo, 0.5)     # suaviza entre um envio e outro (10 por segundo)
		no.rotation.y = float(j.get("rot", 0))
		var longe := no.position.distance_to(pivo.position) > CARREGAR_RAIO
		no.visible = not longe                       # fora do raio de carregamento: some e nao anima
		if longe:
			continue
		# animação: segue o que o outro jogador está fazendo, sem interromper o golpe em andamento
		var clipe := String(j.get("anim", "idle"))
		if not _clipes.has(clipe):
			clipe = "idle"
		var ap: AnimationPlayer = no.get_meta("anim")
		if not _sem_anim() and Time.get_ticks_msec() / 1000.0 >= float(no.get_meta("golpe_ate")) and ap.current_animation != clipe:
			ap.speed_scale = float(VEL_CLIPE.get(clipe, 1.0))
			ap.play(clipe, 0.15)
	for id in outros.keys():
		if not vistos.has(id):
			outros[id].queue_free()
			outros.erase(id)

func _criar_boneco_outro(nome: String) -> Node3D:
	var raiz := Node3D.new()
	if "capsula" in _leve:
		var cap := MeshInstance3D.new()
		var capsula := CapsuleMesh.new()
		capsula.radius = 0.25
		capsula.height = 1.8
		cap.mesh = capsula
		cap.position = Vector3(0, 0.9, 0)
		raiz.add_child(cap)
		raiz.set_meta("anim", AnimationPlayer.new())
		raiz.set_meta("golpe_ate", 0.0)
	else:
		var corpo := _instanciar_boneco(not "espada" in _leve)
		raiz.add_child(corpo)
		raiz.set_meta("anim", _achar(corpo, AnimationPlayer))
		raiz.set_meta("golpe_ate", 0.0)
		(raiz.get_meta("anim") as AnimationPlayer).play("idle")
	var rotulo := Label3D.new()
	rotulo.name = "Rotulo"
	rotulo.visible = not "rotulo" in _leve
	rotulo.text = nome
	rotulo.position = Vector3(0, 2.1, 0)
	rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rotulo.font_size = 48
	raiz.add_child(rotulo)
	add_child(raiz)
	return raiz

func _golpe_de_outro(id: int, tipo: String) -> void:
	if not outros.has(id):
		return
	var raiz: Node3D = outros[id]
	if not _clipes.has(tipo):
		tipo = "golpe_h"
	var ap: AnimationPlayer = raiz.get_meta("anim")
	if not _sem_anim():
		ap.play(tipo, 0.05)
	raiz.set_meta("golpe_ate", Time.get_ticks_msec() / 1000.0 + float(_clipes[tipo].length))
	print("Golpe de ", raiz.get_node("Rotulo").text, ": ", tipo)

func _sem_anim() -> bool:
	return "anim" in _leve or "capsula" in _leve

# ---------- movimento (como o js/game.js) ----------


func _atualizar_movimento(dt: float, agora: float) -> void:
	var pos := Vector2(pivo.position.x, pivo.position.z)
	var direcao := Vector2.ZERO
	if r_segurado:
		destino = null
		var d := Vector2(cursor.x - pos.x, cursor.z - pos.y)
		if d.length() > PARADA_SEGURAR:
			direcao = d.normalized()
	elif w_segurado:
		var d := Vector2(cursor.x - pos.x, cursor.z - pos.y)
		if d.length() > PARADA_W:
			direcao = d.normalized()
	elif destino != null:
		var d := Vector2(destino.x - pos.x, destino.z - pos.y)
		if d.length() > PARADA_CLIQUE:
			direcao = d.normalized()
		else:
			destino = null

	# rosto: gira para onde vai. Virada grande usa o clipe de virar (o corpo gira de verdade); pequena gira suave
	if agora < atacando_ate and not _ataque_sup:
		direcao = Vector2.ZERO               # golpe parado: pés plantados (sem deslizar)
	if virando:
		direcao = Vector2.ZERO               # planta os pés durante a virada
		_atualizar_virada()
	elif direcao != Vector2.ZERO and agora >= atacando_ate:
		var dif := angle_difference(pivo.rotation.y, atan2(direcao.x, direcao.y))
		var lim := VIRAR_MIN_ANDANDO if vel.length() > VEL_ANDAR * 0.6 else VIRAR_MIN_PARADO
		if not pulando and agora >= _prox_virada and absf(rad_to_deg(dif)) >= lim:
			_iniciar_virada(dif)
		else:
			pivo.rotation.y += clampf(dif, -GIRO_SUAVE * dt, GIRO_SUAVE * dt)

	var cansado := agora < cansado_ate
	# tentar correr sem fôlego: ainda dá uns 2 passos correndo, depois o cansaço aumenta
	var tentando := shift_segurado and exausto and not cansado and direcao != Vector2.ZERO
	if tentando:
		_esforco += dt
		if _esforco >= PASSOS_CORRIDA:
			_esforco = 0.0
			_tentativas += 1
			cansado_ate = agora + minf(CANSACO_MAX, CANSACO_BASE + CANSACO_POR_TENTATIVA * _tentativas)
	else:
		_esforco = 0.0
	correndo = shift_segurado and (not exausto or tentando) and not cansado and (estamina > 3.0 or tentando) and vel.length() > MOVIMENTO_MIN
	var vmax := (VEL_CORRER if correndo else (VEL_EXAUSTO if cansado else VEL_ANDAR)) * RegrasRaciais.fator_velocidade(raca)   # anao, halfling, gnomo: 2/3
	vel = vel.lerp(direcao * vmax, min(1.0, ACEL * dt))
	if vel.length() < MOVIMENTO_MIN and direcao == Vector2.ZERO:
		vel = Vector2.ZERO
	movendo = vel.length() > MOVIMENTO_MIN
	correndo = correndo and movendo
	pivo.position.x += vel.x * dt
	pivo.position.z += vel.y * dt

	# estamina: corre gasta; parado e andando recuperam
	if correndo:
		estamina = max(0.0, estamina - CUSTO_CORRER * dt)
		if estamina <= FOLEGO_ACABOU and not exausto:
			exausto = true
			_mensagem_exausto()
	else:
		estamina = min(ESTAMINA_MAX, estamina + (REGEN_ANDANDO if movendo else REGEN_PARADO) * dt)
	if exausto and estamina >= LIMITE_FOLEGO:
		exausto = false
		_tentativas = 0


	# pulo: arco de 0,33 m por 0,38 s, anda junto
	if pulando:
		progresso_pulo += dt / DURACAO_PULO
		personagem.position.y = base_y * esc_raca + sin(min(1.0, progresso_pulo) * PI) * ALTURA_PULO
		if progresso_pulo >= 1.0:
			pulando = false
			personagem.position.y = base_y * esc_raca

func _iniciar_virada(dif: float) -> void:
	# escolhe o clipe cujo giro mais se aproxima, sem demorar (custo = erro em graus + tempo)
	var melhor := ""
	var custo := 1e9
	for nome in VIRADAS:
		var total := deg_to_rad(VIRADAS[nome])
		var c: float = absf(rad_to_deg(angle_difference(total, dif))) + 25.0 * float(_clipes[nome].length) / VIRAR_VEL
		if c < custo:
			custo = c
			melhor = nome
	virando = true
	_vir_clipe = melhor
	_vir_total = deg_to_rad(VIRADAS[melhor])
	_vir_resid = angle_difference(_vir_total, dif)
	_vir_rot0 = pivo.rotation.y
	_fase = ""
	anim.speed_scale = VIRAR_VEL
	anim.play(melhor, 0.1)
	ultimo_clipe = melhor

func _atualizar_virada() -> void:
	# o pivô gira só o resto; o resto do giro vem do próprio clipe. No fim, o pivô assume o giro do clipe
	var s := clampf(anim.current_animation_position / _clipes[_vir_clipe].length, 0.0, 1.0)
	if anim.current_animation == _vir_clipe and anim.is_playing() and s < 0.94:
		pivo.rotation.y = _vir_rot0 + _vir_resid * s
	else:
		pivo.rotation.y = _vir_rot0 + _vir_resid + _vir_total
		virando = false
		_corte = true
		_prox_virada = Time.get_ticks_msec() / 1000.0 + PAUSA_ENTRE_VIRADAS
		ultimo_clipe = ""

func _mensagem_exausto() -> void:
	print("EXAUSTO")
	cansado_ate = Time.get_ticks_msec() / 1000.0 + CANSACO_BASE      # o fôlego acabou: uns passos de Sad Walk

func _pular() -> void:
	if pulando or estamina < CUSTO_PULO:
		return
	if virando:
		return
	pulando = true
	progresso_pulo = 0.0
	estamina -= CUSTO_PULO
	_fase = ""
	anim.play("pulo", 0.08)              # pulo próprio (_criar_pulo): braços abrem e voltam
	anim.speed_scale = 1.0
	ultimo_clipe = "pulo"

# ---------- sopro de dragão (draconato, tecla Q) ----------

func _soprar() -> void:
	if em_menu or not RegrasRaciais.tem_sopro(raca):
		return
	var agora := Time.get_ticks_msec() / 1000.0
	if agora < _sopro_pronto_em or agora < atacando_ate:
		return
	_sopro_pronto_em = agora + RegrasRaciais.SOPRO_RECARGA
	var d := cursor - pivo.position
	if Vector2(d.x, d.z).length() > 0.01:
		pivo.rotation.y = atan2(d.x, d.z)         # sopra para onde o mouse aponta
	atacando_ate = agora + 0.6
	anim.speed_scale = 1.0
	if _clipes.has("golpe_h"):
		anim.play("golpe_h", 0.05)
		ultimo_clipe = "golpe_h"
	if rede != null and rede.conectado():
		# o servidor usa a posição e o rumo que ele guardou: manda a posição nova na frente do pedido
		rede.enviar({"type": "pos", "x": pivo.position.x, "z": pivo.position.z, "rot": pivo.rotation.y, "anim": ultimo_clipe})
		rede.enviar({"type": "sopro"})
	else:
		_ao_sopro({"x": pivo.position.x, "z": pivo.position.z, "rot": pivo.rotation.y,
			"alcance": RegrasRaciais.SOPRO_ALCANCE, "meioAngulo": RegrasRaciais.SOPRO_MEIO_ANGULO, "atingiu": false})

# ---------- repreensão infernal (tiferino, tecla E) ----------

func _lancar_magia() -> void:
	if em_menu or not RegrasRaciais.tem_magia(raca):
		return
	var agora := Time.get_ticks_msec() / 1000.0
	if agora < _magia_pronta_em or agora < atacando_ate:
		return
	_magia_pronta_em = agora + RegrasRaciais.MAGIA_RECARGA
	var d := cursor - pivo.position
	if Vector2(d.x, d.z).length() > 0.01:
		pivo.rotation.y = atan2(d.x, d.z)
	atacando_ate = agora + 0.5
	anim.speed_scale = 1.0
	if _clipes.has("golpe_b"):
		anim.play("golpe_b", 0.05)
		ultimo_clipe = "golpe_b"
	if rede != null and rede.conectado():
		rede.enviar({"type": "pos", "x": pivo.position.x, "z": pivo.position.z, "rot": pivo.rotation.y, "anim": ultimo_clipe})
		rede.enviar({"type": "magia"})
	else:
		_ao_magia({"x": pivo.position.x, "z": pivo.position.z, "rot": pivo.rotation.y,
			"alcance": RegrasRaciais.MAGIA_ALCANCE, "largura": RegrasRaciais.MAGIA_LARGURA, "atingiu": false})

func _atualizar_painel_magia() -> void:
	if _painel_magia == null:
		return
	var falta := _magia_pronta_em - Time.get_ticks_msec() / 1000.0
	if falta <= 0.0:
		_painel_magia.text = "Repreensão infernal (E): pronta"
		_painel_magia.modulate = Color(0.85, 0.5, 1.0)
	else:
		_painel_magia.text = "Repreensão infernal (E): %.0f s" % ceil(falta)
		_painel_magia.modulate = Color(0.7, 0.7, 0.7)

func _ao_magia(r: Dictionary) -> void:
	# raio de fogo infernal: faixa reta no chão, uma bola de fogo que corre até o fim e o resultado no boneco
	var raiz := Node3D.new()
	raiz.position = Vector3(float(r.get("x", 0.0)), 0.9, float(r.get("z", 0.0)))
	raiz.rotation.y = float(r.get("rot", 0.0))
	add_child(raiz)
	var alc := float(r.get("alcance", RegrasRaciais.MAGIA_ALCANCE))
	var larg := float(r.get("largura", RegrasRaciais.MAGIA_LARGURA))
	var faixa := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = Vector3(larg * 0.6, 0.12, alc)
	faixa.mesh = caixa
	faixa.position = Vector3(0, 0, alc / 2.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.8, 0.2, 0.9, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	faixa.material_override = mat
	raiz.add_child(faixa)
	var bola := MeshInstance3D.new()
	var esf := SphereMesh.new()
	esf.radius = 0.35
	esf.height = 0.7
	bola.mesh = esf
	var mb := StandardMaterial3D.new()
	mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mb.albedo_color = Color(1.0, 0.35, 0.2, 0.95)
	mb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bola.material_override = mb
	bola.position = Vector3(0, 0, 0.5)
	raiz.add_child(bola)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(bola, "position:z", alc, 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tw.tween_property(mb, "albedo_color:a", 0.0, 0.5)
	tw.chain().tween_callback(raiz.queue_free)
	if bool(r.get("atingiu", false)) and treino_raiz != null:
		var linhas := PackedStringArray()
		linhas.append("%s: %s" % [String(r.get("nome", "")), String(r.get("magia", "Magia"))])
		linhas.append(("RESISTIU: metade, %d de dano" if bool(r.get("sucesso", false)) else "ATINGIU: %d de dano") % int(r.get("dano", 0)))
		linhas.append(String(r.get("texto", "")))
		var lbl := Label3D.new()
		lbl.text = "\n".join(linhas)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 30
		lbl.outline_size = 6
		lbl.modulate = Color(0.85, 0.5, 1.0)
		lbl.position = treino_raiz.position + Vector3(0, 3.6, 0)
		add_child(lbl)
		var tw3 := create_tween()
		tw3.tween_interval(1.6)
		tw3.tween_property(lbl, "modulate:a", 0.0, 0.6)
		tw3.tween_callback(lbl.queue_free)

func _atualizar_painel_sopro() -> void:
	if _painel_sopro == null:
		return
	var falta := _sopro_pronto_em - Time.get_ticks_msec() / 1000.0
	if falta <= 0.0:
		_painel_sopro.text = "Sopro de dragão (Q): pronto"
		_painel_sopro.modulate = Color(1.0, 0.75, 0.3)
	else:
		_painel_sopro.text = "Sopro de dragão (Q): %.0f s" % ceil(falta)
		_painel_sopro.modulate = Color(0.7, 0.7, 0.7)

func _ao_sopro(r: Dictionary) -> void:
	# desenha o cone de fogo no chão e, se acertou o boneco, mostra o resultado que o servidor rolou
	var cx := float(r.get("x", 0.0))
	var cz := float(r.get("z", 0.0))
	var rot := float(r.get("rot", 0.0))
	var alc := float(r.get("alcance", RegrasRaciais.SOPRO_ALCANCE))
	var meio := float(r.get("meioAngulo", RegrasRaciais.SOPRO_MEIO_ANGULO))
	var raiz := Node3D.new()
	raiz.position = Vector3(cx, 0.15, cz)
	raiz.rotation.y = rot
	add_child(raiz)
	# leque no chão: vértices em (sen a, 0, cos a) * alcance, a de -meio a +meio
	var vs := PackedVector3Array()
	var passos := 12
	for i in range(passos):
		var a0 := -meio + 2.0 * meio * i / passos
		var a1 := -meio + 2.0 * meio * (i + 1) / passos
		vs.append(Vector3.ZERO)
		vs.append(Vector3(sin(a0), 0, cos(a0)) * alc)
		vs.append(Vector3(sin(a1), 0, cos(a1)) * alc)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.45, 0.1, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var leque := MeshInstance3D.new()
	leque.mesh = malha
	leque.material_override = mat
	raiz.add_child(leque)
	# labaredas: esferas que correm do soprador até o fim do cone e somem
	for i in range(10):
		var a := -meio + 2.0 * meio * (i + 0.5) / 10.0
		var esf := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		esf.mesh = sm
		var m2 := StandardMaterial3D.new()
		m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m2.albedo_color = Color(1.0, 0.7, 0.15, 0.85)
		m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		esf.material_override = m2
		esf.position = Vector3(sin(a), 0.5, cos(a)) * 0.6
		raiz.add_child(esf)
		var tw2 := create_tween()
		tw2.set_parallel(true)
		tw2.tween_property(esf, "position", Vector3(sin(a), 0.5, cos(a)) * alc * 0.95, 0.45)
		tw2.tween_property(m2, "albedo_color:a", 0.0, 0.5)
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(raiz.queue_free)
	if bool(r.get("atingiu", false)) and treino_raiz != null:
		var linhas := PackedStringArray()
		linhas.append("%s: SOPRO DE FOGO" % String(r.get("nome", "")))
		linhas.append(("RESISTIU: metade, %d de dano" if bool(r.get("sucesso", false)) else "ATINGIU: %d de dano") % int(r.get("dano", 0)))
		linhas.append(String(r.get("texto", "")))
		var lbl := Label3D.new()
		lbl.text = "\n".join(linhas)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 30
		lbl.outline_size = 6
		lbl.modulate = Color(1.0, 0.6, 0.2)
		lbl.position = treino_raiz.position + Vector3(0, 3.6, 0)
		add_child(lbl)
		var tw3 := create_tween()
		tw3.tween_interval(1.6)
		tw3.tween_property(lbl, "modulate:a", 0.0, 0.6)
		tw3.tween_callback(lbl.queue_free)

func _golpear(agora: float) -> void:
	if agora < max(proximo_golpe, atacando_ate):   # não corta o golpe que está acontecendo
		return
	virando = false
	_fase = ""
	golpe_n += 1
	var nome := "golpe_h" if golpe_n % 2 == 1 else "golpe_b"   # alterna como o js/boneco3d.js
	var d := cursor - pivo.position
	if Vector2(d.x, d.z).length() > 0.01:
		pivo.rotation.y = atan2(d.x, d.z)
	estamina = max(0.0, estamina - CUSTO_GOLPE)
	if estamina <= FOLEGO_ACABOU and not exausto:
		exausto = true
		_mensagem_exausto()
	proximo_golpe = agora + TEMPO_GOLPE * (1.5 if exausto else 1.0)
	var comp: float = anim.get_animation(nome).length
	if movendo:
		# andando: só o tronco golpeia e as pernas seguem a caminhada (sem deslizar)
		_ataque_sup = true
		atacando_ate = agora + comp / GOLPE_ANDANDO * 0.65
		anim_sup.speed_scale = GOLPE_ANDANDO
		anim_sup.play(nome + "_sup", 0.05)
	else:
		_ataque_sup = false
		anim_sup.stop()
		atacando_ate = agora + minf(comp, PLANTAR_GOLPE)
		anim.speed_scale = 1.0
		anim.play(nome, 0.05)
	ultimo_clipe = nome
	if rede != null and rede.conectado():
		rede.enviar({"type": "golpe", "tipo": nome})     # avisa os outros jogadores

func _escolher_animacao(agora: float) -> void:
	if _ataque_sup and agora >= atacando_ate:
		_ataque_sup = false
		anim_sup.stop()
	if agora < atacando_ate and not _ataque_sup:
		return                            # golpe parado: o clipe inteiro manda
	if virando:
		_estava_movendo = false
		return
	if pulando:
		anim.speed_scale = 1.0
		_tocar("pulo")
		_estava_movendo = movendo
		return
	# parar de andar: transição curta com o clipe do Mixamo. O estado só muda depois de 0,15 s firme
	# (se a velocidade oscila em volta do mínimo, o parar/andar não fica piscando)
	if movendo != _mov_candidato:
		_mov_candidato = movendo
		_mov_desde = agora
	var mov_firme := _estava_movendo
	if agora - _mov_desde >= 0.15:
		mov_firme = _mov_candidato
	if mov_firme != _estava_movendo:
		_fase = "parar_andar" if not mov_firme else ""
		_fase_ate = agora + 0.7
	_estava_movendo = mov_firme
	if _fase == "parar_andar" and movendo:
		_fase = ""
	if _fase != "" and agora < _fase_ate and not _ataque_sup:
		anim.speed_scale = VEL_CLIPE[_fase]
		_tocar(_fase)
		return
	_fase = ""
	if movendo:
		var ref := (VEL_CORRER if correndo else VEL_ANDAR) * RegrasRaciais.fator_velocidade(raca)
		var esc: float = clamp(vel.length() / ref, 0.8, 1.6)    # passo acompanha a velocidade real
		var clipe := "correr" if correndo else "andar"
		if agora < cansado_ate and not _ataque_sup:
			clipe = "cansado"
			esc = clamp(vel.length() / (VEL_EXAUSTO * RegrasRaciais.fator_velocidade(raca)), 0.6, 1.3)
		if _ataque_sup:
			# golpeando: o corpo olha para o mouse e as pernas andam de lado ou de costas conforme o rumo
			var rel := rad_to_deg(angle_difference(pivo.rotation.y, atan2(vel.x, vel.y)))
			if absf(rel) > 135.0:
				esc = -esc                                         # de costas: o passo roda ao contrário
			elif absf(rel) > 45.0:
				clipe = ("correr_lado_esq" if rel > 0 else "correr_lado_dir") if correndo else ("andar_lado_esq" if rel > 0 else "andar_lado_dir")
		anim.speed_scale = esc
		_tocar(clipe)
	else:
		anim.speed_scale = 1.0
		_tocar("idle")

func _arg_clipe() -> String:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("clipe="):
			return x.substr(6)
	return ""

func _capturar(nome: String) -> void:
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://") + "%s.png" % nome)
	print("Captura: ", nome, " pos=", pivo.position, " info=", mundo.info(pivo.position) if mundo != null else "")

func _achar(no: Node, tipo) -> Node:
	if is_instance_of(no, tipo):
		return no
	for filho in no.get_children():
		var achado := _achar(filho, tipo)
		if achado:
			return achado
	return null

func _achar_osso(sk: Skeleton3D, fim: String) -> String:
	for i in sk.get_bone_count():
		var nome := sk.get_bone_name(i)
		if nome.ends_with(fim):
			return nome
	return ""


func _textura_se_faltar(no: Node) -> void:
	# modelo reduzido sai do Blender sem textura: aplica a textura original quando faltar
	if no is MeshInstance3D:
		var m := no as MeshInstance3D
		var mat := m.get_active_material(0) as BaseMaterial3D
		if mat == null or mat.albedo_texture == null:
			var novo := StandardMaterial3D.new()
			novo.albedo_texture = load(QUALIDADES[qualidade].textura)
			m.material_override = novo
	for f in no.get_children():
		_textura_se_faltar(f)


# ---------- visao a noite (tecla N) ----------
# Mapa escurecido; o cone na direcao que o personagem olha e um circulo perto dele ficam claros.
# O alcance vem da raca (regras_raciais.gd). So visual: o servidor nao esconde nada.
# Visão à noite, igual à do JS (js/game.js, visaoAtualizar/renderLighting): de dia vê tudo; à noite só o CONE na frente
# e um círculo pequeno em volta ficam abertos. O cone nasce um pouco atrás do corpo, é mais forte perto e some no fim,
# e as bordas são bem macias (o JS borrava a máscara). Nunca abre 100%: fica real.
const SHADER_NOITE := """
shader_type canvas_item;
uniform vec2 centro = vec2(0.0);       // personagem, em pixels da tela
uniform vec2 origem = vec2(0.0);       // onde o leque nasce (um pouco atrás do corpo)
uniform vec2 direcao = vec2(0.0, 1.0); // para onde ele olha (unitário, em pixels da tela)
uniform vec2 tamanho = vec2(1280.0, 720.0);
uniform float cone_r = 360.0;          // alcance do cone
uniform float cone_meio = 0.84;        // metade da abertura (radianos; 48 graus como no JS)
uniform float anel_r = 70.0;           // círculo em volta do personagem
uniform float escuridao = 0.88;
void fragment() {
	vec2 p = UV * tamanho;
	vec2 d = p - origem;
	float fwd = dot(d, direcao);
	float lat = abs(dot(d, vec2(-direcao.y, direcao.x)));
	float borda = fwd * tan(cone_meio) - lat;       // positivo dentro do leque; borda macia em pixels (como o blur do JS)
	float t = clamp(length(d) / cone_r, 0.0, 1.0);
	float g = t < 0.35 ? mix(0.8, 0.72, t / 0.35) : (t < 0.75 ? mix(0.72, 0.35, (t - 0.35) / 0.4) : mix(0.35, 0.0, (t - 0.75) / 0.25));
	float lado = smoothstep(-anel_r * 0.75, anel_r * 0.75, borda);
	float cone = g * lado;
	float u = clamp(length(p - centro) / (anel_r * 1.6), 0.0, 1.0);
	float anel = u < 0.6 ? mix(0.75, 0.5, u / 0.6) : mix(0.5, 0.0, (u - 0.6) / 0.4);
	float vis = 1.0 - (1.0 - cone) * (1.0 - anel);
	COLOR = vec4(0.0, 0.02, 0.06, escuridao * (1.0 - vis));
}
"""

func _montar_noite() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 5
	add_child(camada)
	_noite = ColorRect.new()
	_noite.set_anchors_preset(Control.PRESET_FULL_RECT)
	_noite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER_NOITE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_noite.material = mat
	_noite.visible = false
	camada.add_child(_noite)

func _alternar_noite() -> void:
	noite_ligada = not noite_ligada
	if _noite != null:
		_noite.visible = noite_ligada
	if not noite_ligada and treino_raiz != null:
		treino_raiz.visible = true

const NOITE_CONE_M := 4.95              # alcance do cone: 330 px do JS / 66,7 px por metro
const NOITE_ANEL_M := 1.05              # círculo em volta: 70 px do JS
const NOITE_MEIO := 48.0                # metade da abertura do cone em graus (62 com tocha, quando houver)
var _vis_ang := 0.0                     # para onde o cone aponta, no mundo (x, z); acompanha o corpo suavemente

func _atualizar_noite() -> void:
	if not noite_ligada or _noite == null or camera == null:
		return
	# o cone vai para onde o corpo olha: golpe = para o mouse, andando = rumo, parado = fica
	var alvo := _vis_ang
	if agora_atacando():
		alvo = pivo.rotation.y
	elif vel.length() > 0.2:
		alvo = atan2(vel.x, vel.y)
	_vis_ang = lerp_angle(_vis_ang, alvo, min(1.0, get_process_delta_time() * 10.0))
	var tam := get_viewport().get_visible_rect().size
	var px_m := tam.y / camera.size             # pixels da tela por metro (câmera ortogonal)
	var escuro := RegrasRaciais.visao_escuro(raca)
	var dir_mundo := Vector3(sin(_vis_ang), 0, cos(_vis_ang))
	var base := pivo.global_position + Vector3(0, 1.0, 0)
	var centro := camera.unproject_position(base)
	var dir := (camera.unproject_position(base + dir_mundo * 2.0) - centro).normalized()
	var anel := NOITE_ANEL_M * px_m * (2.9 if escuro else 1.0)
	var mat: ShaderMaterial = _noite.material
	mat.set_shader_parameter("centro", centro)
	mat.set_shader_parameter("origem", centro - dir * anel * 0.6)
	mat.set_shader_parameter("direcao", dir)
	mat.set_shader_parameter("tamanho", tam)
	mat.set_shader_parameter("cone_r", NOITE_CONE_M * px_m * RegrasRaciais.visao_cone(raca))
	mat.set_shader_parameter("cone_meio", deg_to_rad(NOITE_MEIO))
	mat.set_shader_parameter("anel_r", anel)
	# bichos e pessoas fora da luz somem na névoa (js/game.js visaoVe)
	for id in outros:
		var no: Node3D = outros[id]
		no.visible = no.visible and _noite_ve(no.position)
	if treino_raiz != null:
		treino_raiz.visible = _noite_ve(treino_raiz.position)

func agora_atacando() -> bool:
	return Time.get_ticks_msec() / 1000.0 < atacando_ate

func _noite_ve(pos: Vector3) -> bool:
	# mesmas contas do visaoVe do JS, em metros: círculo em volta + cone (bordas largas); abaixo de 15% some
	var dx := pos.x - pivo.position.x
	var dz := pos.z - pivo.position.z
	var d := Vector2(dx, dz).length()
	var escuro := RegrasRaciais.visao_escuro(raca)
	var ri := NOITE_ANEL_M * (2.9 if escuro else 1.0)
	var ve := clampf((ri * 1.6 - d) / (ri * 0.8), 0.0, 1.0)
	var alcance := NOITE_CONE_M * RegrasRaciais.visao_cone(raca)
	if d < alcance * 1.2:
		var a := absf(angle_difference(_vis_ang, atan2(dx, dz)))
		var meio := deg_to_rad(NOITE_MEIO)
		var lado := clampf((meio * 1.35 - a) / (meio * 0.7), 0.0, 1.0)
		var fundo := clampf((alcance * 1.15 - d) / (alcance * 0.5), 0.0, 1.0)
		ve = maxf(ve, lado * fundo)
	return ve > 0.15

# ---------- tela de criação de personagem ----------
func _raca_explicita() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("raca="):
			return true
	if OS.has_feature("web"):
		var r = JavaScriptBridge.eval("new URLSearchParams(location.search).get('raca') || ''")
		return r != null and str(r) != ""
	return false

func _abrir_criacao() -> void:
	em_menu = true
	var tela = load("res://tela_criacao.gd").new()
	_tela = tela
	add_child(tela)
	tela.montar(self, _nome if _nome != "Jogador" else "", raca)
	tela.iniciar.connect(_ao_criar)

func _ao_criar(n: String, r: String, extras: Dictionary) -> void:
	em_menu = false
	_escolha_humana = extras
	_nome = n
	raca = r
	_aplicar_raca()
	_conectar_rede()

func _aplicar_raca() -> void:
	if _painel_sopro != null:
		_painel_sopro.visible = RegrasRaciais.tem_sopro(raca)
		_painel_magia.visible = RegrasRaciais.tem_magia(raca)
	esc_raca = RegrasRaciais.escala_corpo(raca)
	personagem.scale = Vector3.ONE * ESCALA * esc_raca
	personagem.position.y = base_y * esc_raca

func _ler_raca() -> String:
	# escolha por linha de comando (-- raca=anao) ou, na web, pela URL (?raca=anao)
	var escolha := "humano"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("raca="):
			escolha = a.substr(5)
	if OS.has_feature("web"):
		var r = JavaScriptBridge.eval("new URLSearchParams(location.search).get('raca') || ''")
		if r != null and str(r) != "":
			escolha = str(r)
	return RegrasRaciais.valida(escolha)

func _ler_qualidade() -> String:
	# escolha por linha de comando (-- qualidade=alto) ou, na web, pela URL (?qualidade=alto)
	var escolha := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("qualidade="):
			escolha = a.substr(10)
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(location.search).get('qualidade') || ''")
		if q != null and str(q) != "":
			escolha = str(q)
	if QUALIDADES.has(escolha):
		return escolha
	return "medio"


# ---------- fatia 1: boneco de treino e resultado da rolagem (quem decide é o servidor) ----------
func _atualizar_treino(t: Dictionary) -> void:
	if treino_raiz == null:
		_criar_treino()
	treino_raiz.position = Vector3(float(t.get("x", 0)), 0.0, float(t.get("z", 0)))
	var morto := bool(t.get("morto", false))
	treino_corpo.visible = not morto
	var tipo := String(t.get("tipo", ""))
	var titulo := "Boneco de treino (%s)" % tipo if tipo != "" else "Boneco de treino"
	treino_rotulo.text = titulo + ("\nderrotado" if morto else "\nPV %d/%d" % [int(t.get("pv", 0)), int(t.get("pvMax", 0))])

func _criar_treino() -> void:
	treino_raiz = Node3D.new()
	add_child(treino_raiz)
	treino_corpo = MeshInstance3D.new()
	var corpo := CapsuleMesh.new()
	corpo.radius = 0.3
	corpo.height = 1.6
	treino_corpo.mesh = corpo
	treino_corpo.position = Vector3(0, 0.8, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.6, 0.32)     # palha
	treino_corpo.material_override = mat
	treino_raiz.add_child(treino_corpo)
	treino_rotulo = Label3D.new()
	treino_rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	treino_rotulo.font_size = 40
	treino_rotulo.outline_size = 8
	treino_rotulo.position = Vector3(0, 2.0, 0)
	treino_raiz.add_child(treino_rotulo)

func _mostrar_rolagem(r: Dictionary) -> void:
	if treino_raiz == null:
		return
	var linhas := PackedStringArray()
	var cor := Color(0.85, 0.85, 0.85)
	if bool(r.get("longe", false)):
		linhas.append(String(r.get("texto", "")))
		cor = Color(1.0, 0.85, 0.3)
	else:
		linhas.append(String(r.get("nome", "")))
		if bool(r.get("acertou", false)):
			cor = Color(1.0, 0.8, 0.2) if bool(r.get("critico", false)) else Color(0.45, 1.0, 0.45)
			linhas.append(("CRÍTICO! " if bool(r.get("critico", false)) else "ACERTOU: ") + "%d de dano" % int(r.get("dano", 0)))
		else:
			linhas.append("ERROU")
		linhas.append(String(r.get("texto", "")))
	var lbl := Label3D.new()
	lbl.text = "\n".join(linhas)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 30
	lbl.outline_size = 6
	lbl.modulate = cor
	# cada resultado ocupa uma faixa livre acima do boneco (sem subir, para não bater no de cima)
	var faixa := 0
	while _faixas_ocupadas.has(faixa):
		faixa += 1
	_faixas_ocupadas[faixa] = true
	lbl.position = treino_raiz.position + Vector3(0, 2.4 + 0.85 * faixa, 0)
	add_child(lbl)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func():
		_faixas_ocupadas.erase(faixa)
		lbl.queue_free())


# ---------- fatia 2: teste de perícia (porta trancada; o servidor rola e manda o resultado) ----------
var _painel_teste: Label

func _montar_interface() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	var caixa := VBoxContainer.new()
	caixa.position = Vector2(16, 16)
	_montar_noite()
	camada.add_child(caixa)
	var botao := Button.new()
	botao.text = "Abrir porta (Força + Atletismo, dif. 15)"
	botao.custom_minimum_size = Vector2(280, 36)
	botao.pressed.connect(_pedir_teste)
	caixa.add_child(botao)
	_painel_teste = Label.new()
	_painel_teste.text = "Clique no botão para testar."
	_painel_teste.add_theme_font_size_override("font_size", 18)
	_painel_teste.add_theme_color_override("font_outline_color", Color.BLACK)
	_painel_teste.add_theme_constant_override("outline_size", 6)
	caixa.add_child(_painel_teste)
	var botao_sal := Button.new()
	botao_sal.text = "Teste de veneno (Constituição, dif. 14)"
	botao_sal.custom_minimum_size = Vector2(280, 36)
	botao_sal.pressed.connect(_pedir_salvamento)
	caixa.add_child(botao_sal)
	_painel_salvamento = Label.new()
	_painel_salvamento.text = "Teste de resistência: aqui aparece o resultado."
	_painel_salvamento.add_theme_font_size_override("font_size", 18)
	_painel_salvamento.add_theme_color_override("font_outline_color", Color.BLACK)
	_painel_salvamento.add_theme_constant_override("outline_size", 6)
	caixa.add_child(_painel_salvamento)
	# os dois contadores existem sempre; só aparece o da raça escolhida (a raça pode mudar depois da tela de criação)
	_painel_sopro = Label.new()
	_painel_sopro.add_theme_font_size_override("font_size", 18)
	_painel_sopro.add_theme_color_override("font_outline_color", Color.BLACK)
	_painel_sopro.add_theme_constant_override("outline_size", 6)
	caixa.add_child(_painel_sopro)
	_painel_magia = Label.new()
	_painel_magia.add_theme_font_size_override("font_size", 18)
	_painel_magia.add_theme_color_override("font_outline_color", Color.BLACK)
	_painel_magia.add_theme_constant_override("outline_size", 6)
	caixa.add_child(_painel_magia)
	_painel_sopro.visible = RegrasRaciais.tem_sopro(raca)
	_painel_magia.visible = RegrasRaciais.tem_magia(raca)
	_painel_local = Label.new()
	_painel_local.add_theme_font_size_override("font_size", 16)
	_painel_local.add_theme_color_override("font_outline_color", Color.BLACK)
	_painel_local.add_theme_constant_override("outline_size", 5)
	caixa.add_child(_painel_local)
	# barra de estamina embaixo no centro: verde, amarela e vermelha; "SEM FÔLEGO" quando cansado
	var rodape := VBoxContainer.new()
	rodape.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	rodape.position = Vector2(-110, -64)
	rodape.custom_minimum_size = Vector2(220, 0)
	rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(rodape)
	_rotulo_estamina = Label.new()
	_rotulo_estamina.add_theme_font_size_override("font_size", 16)
	_rotulo_estamina.add_theme_color_override("font_outline_color", Color.BLACK)
	_rotulo_estamina.add_theme_constant_override("outline_size", 5)
	_rotulo_estamina.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rodape.add_child(_rotulo_estamina)
	_barra_estamina = ProgressBar.new()
	_barra_estamina.custom_minimum_size = Vector2(220, 14)
	_barra_estamina.max_value = ESTAMINA_MAX
	_barra_estamina.show_percentage = false
	_barra_estamina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0, 0, 0, 0.55)
	fundo.set_corner_radius_all(4)
	_barra_estamina.add_theme_stylebox_override("background", fundo)
	var cheio := StyleBoxFlat.new()
	cheio.set_corner_radius_all(4)
	_barra_estamina.add_theme_stylebox_override("fill", cheio)
	rodape.add_child(_barra_estamina)

func _atualizar_estamina_ui() -> void:
	if _barra_estamina == null:
		return
	_barra_estamina.value = estamina
	var cheio := _barra_estamina.get_theme_stylebox("fill") as StyleBoxFlat
	var f := estamina / ESTAMINA_MAX
	cheio.bg_color = Color(0.85, 0.2, 0.2) if exausto else (Color(0.9, 0.75, 0.2) if f < 0.4 else Color(0.35, 0.78, 0.35))
	_rotulo_estamina.text = "SEM FÔLEGO" if exausto else "Estamina"
	_rotulo_estamina.modulate = Color(1, 0.45, 0.4) if exausto else Color(1, 1, 1, 0.85)

func _pedir_teste() -> void:
	if rede == null or not rede.conectado():
		_painel_teste.text = "Sem conexão com o servidor."
		return
	_painel_teste.text = "Rolando..."
	rede.enviar({"type": "teste", "atributo": "forca", "dificuldade": 15, "pericia": "atletismo"})

func _pedir_salvamento() -> void:
	if rede == null or not rede.conectado():
		_painel_salvamento.text = "Sem conexão com o servidor."
		return
	_painel_salvamento.text = "Rolando..."
	rede.enviar({"type": "salvamento", "tipo": "fort", "dificuldade": 14, "efeito": "veneno"})

func _mostrar_salvamento(r: Dictionary) -> void:
	if _painel_salvamento == null:
		return
	if bool(r.get("imune", false)):
		_painel_salvamento.text = "IMUNE: %s" % String(r.get("texto", ""))
		return
	var passou := bool(r.get("sucesso", false))
	_painel_salvamento.text = "%s (%s)\n%s" % ["RESISTIU" if passou else "NÃO RESISTIU", RegrasRaciais.nome(String(r.get("raca", "humano"))), String(r.get("texto", ""))]
	_painel_salvamento.add_theme_color_override("font_color", Color(0.45, 1.0, 0.45) if passou else Color(1.0, 0.55, 0.4))

func _mostrar_teste(r: Dictionary) -> void:
	if _painel_teste == null:
		return
	var passou := bool(r.get("sucesso", false))
	var cabeca := "PASSOU: a porta abre" if passou else "NÃO PASSOU: a porta continua trancada"
	if bool(r.get("critico", false)):
		cabeca = "CRÍTICO (20 natural): " + cabeca
	elif bool(r.get("falhaCritica", false)):
		cabeca = "FALHA AUTOMÁTICA (1 natural): " + cabeca
	_painel_teste.text = "%s\n%s" % [cabeca, String(r.get("texto", ""))]
	_painel_teste.add_theme_color_override("font_color", Color(0.45, 1.0, 0.45) if passou else Color(1.0, 0.55, 0.4))

# ---------- fatia 3: mapa de Ares ----------
var mundo: Node3D = null
var _painel_local: Label = null
var _tempo_local := 0.0
