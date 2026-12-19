extends Node3D

# Protótipo espelhando o movimento do jogo atual (js/game.js, js/boneco3d.js).
# Conversão: 1,8 m = 120 px (altura do boneco no jogo), então 100 px/s = 1,5 m/s.
# Mouse: botão DIREITO (clique ou segurado) = andar até o cursor; botão ESQUERDO = golpe virado para o cursor (segurado repete).
# Teclado: W = andar em direção ao cursor (segurado); Shift = correr (gasta estamina); Espaço = pular.
# Modo teste: rodar com "-- teste" tira capturas sozinho.

const FALA := {"idle": "res://assets/idle.fbx", "andar": "res://assets/andar.fbx", "correr": "res://assets/correr.fbx",
	"golpe_h": "res://assets/golpe_h.fbx", "golpe_b": "res://assets/golpe_b.fbx", "pular": "res://assets/pular.fbx"}
const ESCALA := 1.94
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
const CUSTO_PULO := 8.0
const CUSTO_GOLPE := 7.0                     # espada (js/combate.js)
const TEMPO_GOLPE := 1.1                     # ritmo da espada (js/combate.js)
const FILA_GOLPE := 0.35
const DURACAO_PULO := 0.38
const ALTURA_PULO := 22.0 / PX_POR_M
const TAMANHO_MAPA := 60.0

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
var passos: Array = []

# rede (servidor em tempo real)
var rede: Node
var outros: Dictionary = {}          # id -> Node3D: outros jogadores (bonecos simples por enquanto)
var _tempo_envio := 0.0
var _nome := "Jogador"
var _clipes: Dictionary = {}         # nome -> Animation (carregados uma vez)
var _leve: PackedStringArray = []    # teste de desempenho (?leve=anim,rotulo,espada): desliga partes dos remotos

func _ready() -> void:
	teste = "teste" in OS.get_cmdline_user_args()
	pivo = Node3D.new()
	add_child(pivo)
	base_y = 0.47 * ESCALA      # origem no centro do modelo: sobe para os pés tocarem o chão
	_carregar_clipes()
	personagem = _instanciar_boneco()
	pivo.add_child(personagem)
	anim = _achar(personagem, AnimationPlayer)
	esqueleto = _achar(personagem, Skeleton3D)
	_montar_mapa()
	_montar_luz_e_camera()
	_tocar("idle")
	if not teste:
		_conectar_rede()
	if teste:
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
	var biblioteca := load("res://assets/clipes.res") as AnimationLibrary
	for nome in biblioteca.get_animation_list():
		_clipes[String(nome)] = biblioteca.get_animation(nome)

func _instanciar_boneco(com_espada: bool = true) -> Node3D:
	# boneco completo: modelo, clipes, espada na mão direita
	var b: Node3D = (load("res://assets/mulher.fbx") as PackedScene).instantiate()
	b.scale = Vector3.ONE * ESCALA
	b.position = Vector3(0, base_y, 0)
	var ap := _achar(b, AnimationPlayer) as AnimationPlayer
	var biblioteca: AnimationLibrary = ap.get_animation_library("")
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
	anim.play(nome, 0.15)

# ---------- mapa de teste ----------

func _montar_mapa() -> void:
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
	tempo += delta
	var agora := Time.get_ticks_msec() / 1000.0
	if teste:
		_rodar_teste()
	else:
		_ler_entrada()
	if (esq_segurado or pedido_golpe) and agora >= max(proximo_golpe, atacando_ate):   # espera o golpe anterior terminar
		_golpear(agora)
		pedido_golpe = false
	_atualizar_movimento(delta, agora)
	_empurrar_dos_obstaculos()
	_seguir_camera()
	_escolher_animacao(agora)
	if not teste:
		_enviar_posicao(delta)

func _unhandled_input(evento: InputEvent) -> void:
	if teste:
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
	rede.bem_vindo.connect(func(_id): rede.enviar({"type": "entrar", "nome": _nome}))
	rede.estado.connect(_atualizar_outros)
	rede.golpe_recebido.connect(_golpe_de_outro)
	rede.conectar(endereco)

func _enviar_posicao(delta: float) -> void:
	_tempo_envio += delta
	if _tempo_envio < 0.1 or not rede.conectado():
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
		# animação: segue o que o outro jogador está fazendo, sem interromper o golpe em andamento
		var clipe := String(j.get("anim", "idle"))
		if not _clipes.has(clipe):
			clipe = "idle"
		var ap: AnimationPlayer = no.get_meta("anim")
		if not _sem_anim() and Time.get_ticks_msec() / 1000.0 >= float(no.get_meta("golpe_ate")) and ap.current_animation != clipe:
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

	correndo = shift_segurado and not exausto and estamina > 3.0 and vel.length() > MOVIMENTO_MIN
	var vmax := VEL_CORRER if correndo else (VEL_EXAUSTO if exausto else VEL_ANDAR)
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
		if estamina <= 0.0 and not exausto:
			exausto = true
			_mensagem_exausto()
	else:
		estamina = min(ESTAMINA_MAX, estamina + (REGEN_ANDANDO if movendo else REGEN_PARADO) * dt)
	if exausto and estamina >= LIMITE_FOLEGO:
		exausto = false

	# rosto: para onde anda, e para o cursor quando golpeia
	if movendo and agora >= atacando_ate:
		var alvo_rot := atan2(vel.x, vel.y)
		pivo.rotation.y = lerp_angle(pivo.rotation.y, alvo_rot, min(1.0, dt * 12.0))

	# pulo: arco de 0,33 m por 0,38 s, anda junto
	if pulando:
		progresso_pulo += dt / DURACAO_PULO
		personagem.position.y = base_y + sin(min(1.0, progresso_pulo) * PI) * ALTURA_PULO
		if progresso_pulo >= 1.0:
			pulando = false
			personagem.position.y = base_y

func _mensagem_exausto() -> void:
	print("EXAUSTO")

func _pular() -> void:
	if pulando or estamina < CUSTO_PULO:
		return
	pulando = true
	progresso_pulo = 0.0
	estamina -= CUSTO_PULO
	ultimo_clipe = ""

func _golpear(agora: float) -> void:
	if agora < max(proximo_golpe, atacando_ate):   # não corta o golpe que está acontecendo
		return
	golpe_n += 1
	var nome := "golpe_h" if golpe_n % 2 == 1 else "golpe_b"   # alterna como o js/boneco3d.js
	var d := cursor - pivo.position
	if Vector2(d.x, d.z).length() > 0.01:
		pivo.rotation.y = atan2(d.x, d.z)
	estamina = max(0.0, estamina - CUSTO_GOLPE)
	if estamina <= 0.0 and not exausto:
		exausto = true
		_mensagem_exausto()
	proximo_golpe = agora + TEMPO_GOLPE * (1.5 if exausto else 1.0)
	atacando_ate = agora + anim.get_animation(nome).length
	anim.speed_scale = 1.0
	anim.play(nome, 0.05)
	ultimo_clipe = nome
	if rede != null and rede.conectado():
		rede.enviar({"type": "golpe", "tipo": nome})     # avisa os outros jogadores

func _escolher_animacao(agora: float) -> void:
	if agora < atacando_ate:
		return
	if pulando:
		anim.speed_scale = 1.0
		_tocar("pular")
	elif movendo:
		var ref := VEL_CORRER if correndo else VEL_ANDAR
		anim.speed_scale = clamp(vel.length() / ref, 0.5, 1.6)   # passo acompanha a velocidade real
		_tocar("correr" if correndo else "andar")
	else:
		anim.speed_scale = 1.0
		_tocar("idle")

func _capturar(nome: String) -> void:
	get_viewport().get_texture().get_image().save_png("E:/Projetos/Game_RPG/godot_prototipo/%s.png" % nome)
	print("Captura: ", nome)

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
