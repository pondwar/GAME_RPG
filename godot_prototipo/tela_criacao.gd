extends CanvasLayer

# Tela de criação de personagem (espelha js/character_creation.js, com as decisões atuais):
# todo mundo nasce aldeão (10 em tudo + bônus da raça); a classe se escolhe depois, numa guilda.
# Três colunas: nome e raça | boneco 3D e traços | atributos e ficha.
# Quem usa: main.gd. Sinal "iniciar" leva o nome e a raça escolhidos.

signal iniciar(nome: String, raca: String, extras: Dictionary)

const RR := preload("res://regras_raciais.gd")

const OURO := Color("f0c05a")
const OURO_CLARO := Color("ffe7a8")
const TEXTO := Color("cfc5ae")
const TEXTO_FRACO := Color("8d836f")
const FUNDO := Color("0f0e0b")
const PAINEL := Color("17140f")
const BORDA := Color("5a4828")
const VERDE := Color("8ce99a")
const VERMELHO := Color("ff8787")

var main: Node                        # main.gd: fornece o boneco 3D (_instanciar_boneco)
var raca := "humano"
var nome := ""
var _campo_nome: LineEdit
var _botoes: Dictionary = {}          # raca -> Button
var _desc: RichTextLabel
var _aldeao: RichTextLabel
var _comeco: Label
var _humano: VBoxContainer          # escolhas do humano (talento e 4 perícias)
var talento := "foco_arma"
var pericias: Array = []
var _checks: Dictionary = {}
var _talento_desc: Label
var _pericias_cont: Label
var _tracos: RichTextLabel
var _tabela: GridContainer
var _ficha: GridContainer
var _erro: Label
var _preview_raiz: Node3D
var _preview_boneco: Node3D
var _base_y := 0.0
var _raiz: Control
const LARGURA_BASE := Vector2(1280, 720)

func montar(principal: Node, nome_inicial: String, raca_inicial: String) -> void:
	main = principal
	nome = nome_inicial
	raca = RR.valida(raca_inicial)
	layer = 20
	# a tela é desenhada para 1280x720 e ganha escala para caber em qualquer tamanho de janela
	var fundo := ColorRect.new()
	fundo.color = FUNDO
	fundo.position = Vector2(-6000, -6000)
	fundo.size = Vector2(12000, 12000)
	add_child(fundo)
	_raiz = Control.new()
	_raiz.size = LARGURA_BASE
	add_child(_raiz)
	get_viewport().size_changed.connect(_ajustar)
	var margem := MarginContainer.new()
	margem.size = LARGURA_BASE
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 22)
	_raiz.add_child(margem)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 10)
	margem.add_child(coluna)
	var titulo := _rotulo("Criar personagem", 30, OURO)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)
	var sub := _rotulo("Todo mundo começa como aldeão. A classe você escolhe depois, numa guilda da cidade.", 15, TEXTO_FRACO)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(sub)
	var tres := HBoxContainer.new()
	tres.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tres.add_theme_constant_override("separation", 18)
	coluna.add_child(tres)
	tres.add_child(_coluna_esquerda())
	tres.add_child(_coluna_centro())
	tres.add_child(_coluna_direita())
	_atualizar()
	_atualizar_pericias()
	_ajustar()

func _ajustar() -> void:
	var tam := Vector2(get_viewport().get_visible_rect().size)
	var esc := minf(tam.x / LARGURA_BASE.x, tam.y / LARGURA_BASE.y)
	transform = Transform2D().scaled(Vector2(esc, esc))
	transform.origin = (tam - LARGURA_BASE * esc) / 2.0

# ---------------------------------------------------------------- peças de interface

func _rotulo(texto: String, tamanho: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	return l

func _caixa(cor_borda: Color = BORDA) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PAINEL
	s.border_color = cor_borda
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _painel(largura: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(largura, 0)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _caixa())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.set_meta("painel", p)
	return v

func _texto_rico(altura: float) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.custom_minimum_size = Vector2(0, altura)
	r.scroll_active = false
	r.add_theme_color_override("default_color", TEXTO)
	r.add_theme_font_size_override("normal_font_size", 15)
	r.add_theme_font_size_override("bold_font_size", 15)
	return r

# ---------------------------------------------------------------- colunas

func _coluna_esquerda() -> Control:
	var v := _painel(400)
	v.add_child(_rotulo("NOME", 14, OURO))
	_campo_nome = LineEdit.new()
	_campo_nome.max_length = 20
	_campo_nome.text = nome
	_campo_nome.placeholder_text = "Nome do personagem"
	_campo_nome.add_theme_font_size_override("font_size", 18)
	_campo_nome.text_changed.connect(func(t): nome = t)
	v.add_child(_campo_nome)
	v.add_child(_rotulo("RAÇA", 14, OURO))
	var grade := GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override("h_separation", 6)
	grade.add_theme_constant_override("v_separation", 6)
	v.add_child(grade)
	for k in RR.ORDEM:
		var b := Button.new()
		b.text = RR.nome(k)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(118, 42)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(escolher.bind(k))
		var normal := _caixa()
		var marcado := _caixa(OURO)
		marcado.bg_color = Color("2a2214")
		marcado.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", _caixa(Color("b08a3e")))
		b.add_theme_stylebox_override("pressed", marcado)
		b.add_theme_stylebox_override("hover_pressed", marcado)
		b.add_theme_color_override("font_pressed_color", OURO_CLARO)
		b.add_theme_color_override("font_hover_pressed_color", OURO_CLARO)
		grade.add_child(b)
		_botoes[k] = b
	_desc = _texto_rico(80)
	v.add_child(_desc)
	_comeco = _rotulo("COMEÇO", 14, OURO)
	v.add_child(_comeco)
	var aldeao := _texto_rico(90)
	_aldeao = aldeao
	aldeao.text = "[b]Aldeão[/b] — gente simples do povo. Sem classe: corta lenha, planta, constrói e vive como quiser. Nas guildas da cidade grande você pode virar guerreiro, mago, ladino... (cada guilda diz se aceita a sua raça)."
	v.add_child(aldeao)
	_humano = VBoxContainer.new()
	_humano.add_theme_constant_override("separation", 5)
	v.add_child(_humano)
	_humano.add_child(_rotulo("TALENTO EXTRA", 14, OURO))
	var opcoes := OptionButton.new()
	for t in RR.TALENTOS:
		opcoes.add_item(t[1])
	opcoes.item_selected.connect(func(i):
		talento = RR.TALENTOS[i][0]
		_talento_desc.text = RR.TALENTOS[i][2])
	_humano.add_child(opcoes)
	_talento_desc = _rotulo(RR.TALENTOS[0][2], 14, TEXTO_FRACO)
	_humano.add_child(_talento_desc)
	_pericias_cont = _rotulo("", 14, OURO)
	_humano.add_child(_pericias_cont)
	var grade_p := GridContainer.new()
	grade_p.columns = 3
	grade_p.add_theme_constant_override("h_separation", 4)
	grade_p.add_theme_constant_override("v_separation", 0)
	_humano.add_child(grade_p)
	for p in RR.PERICIAS:
		var c := CheckBox.new()
		c.text = p[1]
		c.add_theme_font_size_override("font_size", 14)
		c.toggled.connect(_ao_marcar_pericia.bind(p[0], c))
		grade_p.add_child(c)
		_checks[p[0]] = c
	return v.get_meta("painel")

func _ao_marcar_pericia(ligado: bool, id: String, caixa: CheckBox) -> void:
	if ligado and pericias.size() >= RR.PERICIAS_EXTRAS:
		caixa.set_pressed_no_signal(false)       # só 4: o resto fica desligado
		return
	if ligado:
		pericias.append(id)
	else:
		pericias.erase(id)
	_atualizar_pericias()

func _atualizar_pericias() -> void:
	_pericias_cont.text = "PERÍCIAS EXTRAS (+1 em cada): %d de %d" % [pericias.size(), RR.PERICIAS_EXTRAS]

func _coluna_centro() -> Control:
	var v := _painel(410)
	v.add_child(_rotulo("APARÊNCIA", 14, OURO))
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.custom_minimum_size = Vector2(370, 290)
	cont.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cont)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_2X
	cont.add_child(vp)
	var fundo := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b1812")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe9c8")
	env.ambient_light_energy = 0.6
	fundo.environment = env
	vp.add_child(fundo)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-35, -30, 0)
	luz.light_energy = 1.2
	vp.add_child(luz)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.0, 3.9)
	cam.look_at_from_position(cam.position, Vector3(0, 0.95, 0))
	cam.fov = 32
	vp.add_child(cam)
	_preview_raiz = Node3D.new()
	vp.add_child(_preview_raiz)
	_preview_boneco = main._instanciar_boneco(false)
	_base_y = _preview_boneco.position.y
	_preview_raiz.add_child(_preview_boneco)
	var ap := main._achar(_preview_boneco, AnimationPlayer) as AnimationPlayer
	if ap != null and ap.has_animation("idle"):
		ap.play("idle")
	v.add_child(_rotulo("TRAÇOS DA RAÇA", 14, OURO))
	_tracos = _texto_rico(120)
	v.add_child(_tracos)
	return v.get_meta("painel")

func _coluna_direita() -> Control:
	var v := _painel(390)
	v.add_child(_rotulo("ATRIBUTOS", 14, OURO))
	var dica := _rotulo("Aldeão: 10 em tudo, mais o bônus da raça.", 14, TEXTO_FRACO)
	v.add_child(dica)
	_tabela = GridContainer.new()
	_tabela.columns = 5
	_tabela.add_theme_constant_override("h_separation", 18)
	_tabela.add_theme_constant_override("v_separation", 6)
	v.add_child(_tabela)
	v.add_child(HSeparator.new())
	_ficha = GridContainer.new()
	_ficha.columns = 2
	_ficha.add_theme_constant_override("h_separation", 40)
	v.add_child(_ficha)
	var espaco := Control.new()
	espaco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(espaco)
	_erro = _rotulo("", 15, VERMELHO)
	_erro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_erro)
	var ir := Button.new()
	ir.text = "Começar a aventura"
	ir.custom_minimum_size = Vector2(0, 54)
	ir.add_theme_font_size_override("font_size", 20)
	ir.pressed.connect(_confirmar)
	v.add_child(ir)
	return v.get_meta("painel")

# ---------------------------------------------------------------- comportamento

func escolher(k: String) -> void:
	raca = RR.valida(k)
	_atualizar()

func _sinal(n: int) -> String:
	return "+%d" % n if n >= 0 else str(n)

func _atualizar() -> void:
	if _humano != null:
		_humano.visible = raca == "humano"       # o humano escolhe talento e perícias; as outras raças veem o texto do aldeão
		_aldeao.visible = raca != "humano"
		_comeco.visible = raca != "humano"
	for k in _botoes:
		_botoes[k].set_pressed_no_signal(k == raca)
	_desc.text = "[b][color=#f0c05a]%s[/color][/b] — %s\n[color=#8d836f]%s · %d pés · %s[/color]" % [
		RR.nome(raca), RR.DESCRICAO[raca], _bonus_texto(), int(RR.RACAS[raca]["velocidade"]), RR.RACAS[raca]["tamanho"]]
	var linhas := ""
	for t in RR.TRACOS[raca]:
		if t[1]:
			linhas += "[color=#8ce99a]●[/color] %s\n" % t[0]
		else:
			linhas += "[color=#8d836f]○ %s (em breve)[/color]\n" % t[0]
	_tracos.text = linhas
	for c in _tabela.get_children():
		c.queue_free()
	for cab in ["", "BASE", "RAÇA", "FINAL", "MOD"]:
		_tabela.add_child(_rotulo(cab, 13, TEXTO_FRACO))
	var fin := RR.atributos_finais(raca)
	var b: Dictionary = RR.BONUS[raca]
	for a in RR.ATRIBUTOS:
		var nome_a := _rotulo("%s  %s" % [a[1], a[2]], 16, OURO_CLARO)
		nome_a.tooltip_text = a[3]
		_tabela.add_child(nome_a)
		_tabela.add_child(_rotulo("10", 16, TEXTO))
		var bn := int(b.get(a[0], 0))
		_tabela.add_child(_rotulo(_sinal(bn) if bn != 0 else "", 16, VERDE if bn > 0 else VERMELHO))
		_tabela.add_child(_rotulo(str(fin[a[0]]), 18, Color.WHITE))
		_tabela.add_child(_rotulo(_sinal(RR.mod(int(fin[a[0]]))), 16, TEXTO))
	var f := RR.ficha(raca)
	for c in _ficha.get_children():
		c.queue_free()
	for par in [["Vida (PV)", str(f["pv"])], ["Mana (PM)", str(f["pm"])], ["Defesa", str(f["defesa"])], ["Ataque", _sinal(int(f["ataque"]))], ["Iniciativa", _sinal(int(f["iniciativa"]))]]:
		_ficha.add_child(_rotulo(par[0], 17, TEXTO))
		_ficha.add_child(_rotulo(par[1], 17, Color.WHITE))
	if _preview_boneco != null:
		var e: float = RR.escala_corpo(raca)
		_preview_boneco.scale = Vector3.ONE * main.ESCALA * e
		_preview_boneco.position.y = _base_y * e

func _bonus_texto() -> String:
	var b: Dictionary = RR.BONUS[raca]
	if b.is_empty():
		return "Sem ajuste de atributo"
	var partes: Array = []
	for a in RR.ATRIBUTOS:
		if b.has(a[0]):
			partes.append("%s %s" % [a[1], _sinal(int(b[a[0]]))])
	return ", ".join(partes)

func _confirmar() -> void:
	var n := nome.strip_edges()
	var re := RegEx.new()
	re.compile("^[\\p{L}][\\p{L} '\\-]{1,19}$")
	if re.search(n) == null:
		_erro.text = "Nome: de 2 a 20 letras (pode ter espaço, hífen e apóstrofo)."
		return
	var extras := {}
	if raca == "humano":
		if pericias.size() != RR.PERICIAS_EXTRAS:
			_erro.text = "Humano: escolha %d perícias extras (você marcou %d)." % [RR.PERICIAS_EXTRAS, pericias.size()]
			return
		extras = {"talento": talento, "pericias": pericias.duplicate()}
	iniciar.emit(n, raca, extras)
	queue_free()

func _process(delta: float) -> void:
	if _preview_raiz != null:
		_preview_raiz.rotation.y += delta * 0.6        # gira devagar para mostrar o boneco
