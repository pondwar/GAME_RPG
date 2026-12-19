extends Node3D

# Mapa de Ares no Godot (fatia 3). Mesmo terreno do JS (mundo_terreno.gd, conferido ponto a ponto),
# desenhado em pedacos (chunks) de 64 m em volta do jogador. Cor por bioma, sem altura, como no mapa do JS.
# Coordenadas: 1 m = 40 px do JS. x = 0 do Godot e o meridiano 0 (UTC+0); z = 0 e a latitude 50,6 (Elmford).
# O mundo se repete para o leste (wrap), como no JS.

const PX_M := 40.0
const CHUNK := 64.0          # metros por pedaco
const CELULA := 2.0          # metros por celula de cor
const N := 32                # celulas por lado (64 / 2)
const RAIO := 1              # pedacos carregados em volta do jogador (3 x 3)
const Z_OFFSET_M := 17511.0  # y do spawn em metros do mundo (700444 px = latitude 50,6)

const NOMES := {
	"deep": "Oceano profundo", "ocean": "Mar", "water": "Águas rasas", "shore": "Praia",
	"snow": "Terras geladas", "canyon": "Cânion", "mountain": "Montanha", "hills": "Colinas",
	"desert": "Deserto", "plains": "Planície", "forest": "Floresta", "dense_forest": "Floresta densa"
}

var terreno: MundoTerreno
var _chunks := {}            # "cx,cz" -> MeshInstance3D
var _fila: Array = []        # pedacos que ainda vao ser construidos
var _centro := Vector2i(999999, 999999)
var _material: StandardMaterial3D

func _ready() -> void:
	terreno = MundoTerreno.new()
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.roughness = 1.0
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # cor chapada, como o mapa do JS; mais leve para a GPU
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	atualizar(Vector3.ZERO)

# Chamado a cada quadro com a posicao do jogador: pede os pedacos perto e solta os longe.
func atualizar(pos: Vector3) -> void:
	var c := Vector2i(floori(pos.x / CHUNK), floori(pos.z / CHUNK))
	if c != _centro:
		_centro = c
		_fila.clear()
		for dz in range(-RAIO, RAIO + 1):
			for dx in range(-RAIO, RAIO + 1):
				var k := Vector2i(c.x + dx, c.y + dz)
				if not _chunks.has(_chave(k)) and not _fila.has(k):
					_fila.append(k)
		for chave in _chunks.keys():
			var no: MeshInstance3D = _chunks[chave]
			var k: Vector2i = no.get_meta("c")
			if absi(k.x - c.x) > RAIO + 1 or absi(k.y - c.y) > RAIO + 1:
				no.queue_free()
				_chunks.erase(chave)
	# constroi um pedaco por quadro, para nao travar o jogo
	if not _fila.is_empty():
		var k: Vector2i = _fila.pop_front()
		_construir(k)

func _chave(k: Vector2i) -> String:
	return "%d,%d" % [k.x, k.y]

func _construir(k: Vector2i) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := k.x * CHUNK
	var z0 := k.y * CHUNK
	for j in N:
		for i in N:
			var cor := _cor_em(x0 + (i + 0.5) * CELULA, z0 + (j + 0.5) * CELULA)
			var p00 := Vector3(i * CELULA, 0.0, j * CELULA)
			var p10 := Vector3((i + 1) * CELULA, 0.0, j * CELULA)
			var p01 := Vector3(i * CELULA, 0.0, (j + 1) * CELULA)
			var p11 := Vector3((i + 1) * CELULA, 0.0, (j + 1) * CELULA)
			for p in [p00, p01, p11, p00, p11, p10]:
				st.set_color(cor)
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
	var no := MeshInstance3D.new()
	no.mesh = st.commit()
	no.material_override = _material
	no.position = Vector3(x0, 0.0, z0)
	no.set_meta("c", k)
	add_child(no)
	_chunks[_chave(k)] = no

# Cor do terreno no ponto (x, z) do Godot, com o mesmo calculo do JS.
func _cor_em(x_m: float, z_m: float) -> Color:
	var x_px := terreno.wrap_x(x_m * PX_M)
	var y_px := terreno.clamp_y((z_m + Z_OFFSET_M) * PX_M)
	var f := terreno.campos(x_px / MundoTerreno.LARGURA_PX, y_px / MundoTerreno.ALTURA_PX)
	return MundoTerreno.CORES[terreno.bioma(f)]

# Texto para a tela: regiao, fuso, latitude e bioma do ponto
func info(pos: Vector3) -> String:
	var x_px := terreno.wrap_x(pos.x * PX_M)
	var y_px := terreno.clamp_y((pos.z + Z_OFFSET_M) * PX_M)
	var f := terreno.campos(x_px / MundoTerreno.LARGURA_PX, y_px / MundoTerreno.ALTURA_PX)
	var b := terreno.bioma(f)
	var r: Dictionary = terreno.regiao_de(x_px, y_px)
	var fuso := terreno.fuso_de(x_px)
	var la := terreno.lat_de(y_px)
	var sinal := "+" if fuso >= 0 else "-"
	return "%s · UTC%s%d · %.1f° %s · %s" % [r["nome"], sinal, absi(fuso), absf(la), "N" if la >= 0.0 else "S", NOMES[b]]
