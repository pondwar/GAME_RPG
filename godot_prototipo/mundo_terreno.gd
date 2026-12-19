class_name MundoTerreno
extends RefCounted

# Porta de GAME_RPG/js/terrain.js (Ares, Marte terraformado) e das regioes de js/regions.js e js/world.js.
# As contas sao as mesmas do JS, para o mapa bater com o jogo anterior. Mudou o JS? Mude aqui tambem.
# Entrada: x_px e y_px em pixels do mundo (como no JS). u = x/largura (com volta), v = y/altura (0 = polo norte).

const M32 := 0xFFFFFFFF
const SEMENTE := 20241021
const LARGURA_PX := 6660096.0
const ALTURA_PX := 3200000.0
const FUSOS := 24

# Massas de terra [centro u, centro v, raio u, raio v]
const BLOBS := [
	[0.20, 0.25, 0.12, 0.17], [0.21, 0.47, 0.12, 0.21], [0.15, 0.72, 0.12, 0.19], [0.27, 0.86, 0.12, 0.12],
	[0.33, 0.60, 0.13, 0.20], [0.37, 0.25, 0.07, 0.12], [0.67, 0.26, 0.13, 0.12], [0.79, 0.46, 0.10, 0.16],
	[0.86, 0.60, 0.07, 0.13], [0.65, 0.79, 0.18, 0.20], [0.51, 0.90, 0.15, 0.10], [0.47, 0.50, 0.08, 0.18],
	[0.956, 0.295, 0.045, 0.085], [0.055, 0.20, 0.02, 0.04], [0.50, 1.00, 0.55, 0.12], [0.58, 0.45, 0.09, 0.10],
	[0.065, 0.36, 0.085, 0.15]
]
# Mares interiores [centro u, centro v, raio u, raio v, profundidade]
const SEAS := [
	[0.505, 0.305, 0.07, 0.11, 1.0], [0.555, 0.205, 0.075, 0.065, 0.9], [0.395, 0.80, 0.03, 0.05, 0.9],
	[0.905, 0.31, 0.03, 0.20, 1.0], [0.955, 0.80, 0.07, 0.30, 1.0], [0.045, 0.62, 0.05, 0.25, 1.0],
	[0.975, 0.50, 0.04, 0.45, 1.0]
]
# Valles Marineris
const CANAL_PTS := [[0.50, 0.79], [0.52, 0.67], [0.58, 0.555], [0.66, 0.475], [0.74, 0.45], [0.805, 0.50]]
const CANAL_W := 0.014
const HELLAS := {"u": 0.70, "v": 0.73, "island": 0.085, "sea": 0.145}
# Altiplanos e vulcoes [cu, cv, ru, rv, altura]
const MOUNTS := [
	[0.27, 0.48, 0.10, 0.15, 0.55],
	[0.79, 0.43, 0.10, 0.12, 0.60],
	[0.885, 0.60, 0.05, 0.13, 0.55],
	[0.20, 0.22, 0.05, 0.075, 1.15],
	[0.60, 0.88, 0.09, 0.07, 0.45]
]

# Regioes culturais (js/regions.js): utc [min, max] e latitude [min, max]. A primeira que bater vence.
const REGIOES := [
	{"id": "ilhas_ocidentais", "nome": "Ilhas do Oeste", "utc": [0, 0], "lat": [35, 90]},
	{"id": "iberia", "nome": "Península Ibérica", "utc": [-1, 1], "lat": [15, 35]},
	{"id": "galia", "nome": "Gália", "utc": [1, 1], "lat": [35, 55]},
	{"id": "norte_europeu", "nome": "Norte Europeu", "utc": [1, 3], "lat": [55, 90]},
	{"id": "europa_oriental", "nome": "Europa Oriental", "utc": [2, 4], "lat": [35, 90]},
	{"id": "oriente_medio", "nome": "Oriente Médio", "utc": [3, 4], "lat": [0, 35]},
	{"id": "africa", "nome": "África", "utc": [-1, 3], "lat": [-90, 15]},
	{"id": "sudoeste_asiatico", "nome": "Sudoeste Asiático", "utc": [5, 6], "lat": [-90, 90]},
	{"id": "china", "nome": "Norte Asiático", "utc": [7, 8], "lat": [20, 90]},
	{"id": "japao", "nome": "Leste Asiático", "utc": [9, 9], "lat": [30, 90]},
	{"id": "sul_asiatico", "nome": "Sul Asiático", "utc": [7, 9], "lat": [-90, 90]},
	{"id": "oceania", "nome": "Oceania", "utc": [10, 12], "lat": [-90, 90]},
	{"id": "oceania_leste", "nome": "Oceania", "utc": [-12, -10], "lat": [-90, 90]},
	{"id": "america_norte", "nome": "América do Norte", "utc": [-9, -4], "lat": [25, 90]},
	{"id": "america_central", "nome": "América Central", "utc": [-8, -5], "lat": [0, 25]},
	{"id": "america_sul_hispanica", "nome": "América do Sul Hispânica", "utc": [-6, -4], "lat": [-90, 10]},
	{"id": "brasil", "nome": "Terras de Santa Cruz", "utc": [-3, -2], "lat": [-90, 90]},
	{"id": "mares", "nome": "Mares Ocidentais", "utc": [-12, 12], "lat": [-90, 90]}
]

# Cor de cada bioma (so para desenhar; o JS usa texturas, aqui e cor chapada)
const CORES := {
	"deep": Color(0.10, 0.23, 0.36), "ocean": Color(0.14, 0.35, 0.53), "water": Color(0.23, 0.48, 0.69),
	"shore": Color(0.78, 0.70, 0.48), "snow": Color(0.93, 0.95, 0.96), "canyon": Color(0.55, 0.29, 0.17),
	"mountain": Color(0.48, 0.43, 0.40), "hills": Color(0.50, 0.61, 0.35), "desert": Color(0.82, 0.64, 0.42),
	"plains": Color(0.65, 0.71, 0.36), "forest": Color(0.31, 0.48, 0.23), "dense_forest": Color(0.18, 0.35, 0.17)
}

func _imul(a: int, b: int) -> int:
	# multiplicacao de 32 bits, igual a Math.imul do JS (o estouro de 64 bits nao muda os 32 bits de baixo)
	return ((a & M32) * (b & M32)) & M32

func _h(ix: int, iy: int, s: int) -> float:
	var h: int = (_imul(ix, 374761393) ^ _imul(iy, 668265263) ^ _imul(s + 1, 2147483647) ^ SEMENTE) & M32
	h = _imul(h ^ (h >> 13), 1274126177)
	h = (h ^ (h >> 16)) & M32
	return float(h) / 4294967296.0

func _rond(x: float) -> int:
	# Math.round do JS: meio arredonda para cima
	return floori(x + 0.5)

func _vn(u: float, v: float, nx: int, ny: int, s: int) -> float:
	var x := u * nx
	var y := v * ny
	var ix := floori(x)
	var iy := floori(y)
	var fx := x - ix
	var fy := y - iy
	var sx := fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
	var sy := fy * fy * fy * (fy * (fy * 6.0 - 15.0) + 10.0)
	var x0 := posmod(ix, nx)
	var x1 := (x0 + 1) % nx
	var a := _h(x0, iy, s)
	var b := _h(x1, iy, s)
	var c := _h(x0, iy + 1, s)
	var d := _h(x1, iy + 1, s)
	return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy

func _fbm(u: float, v: float, lambda: float, oct: int, s: int) -> float:
	var soma := 0.0
	var amp := 1.0
	var tot := 0.0
	var l := lambda
	for k in oct:
		var nx := maxi(1, _rond(LARGURA_PX / l))
		var ny := maxi(1, _rond(ALTURA_PX / l))
		soma += amp * _vn(u, v, nx, ny, s + k * 7)
		tot += amp
		amp *= 0.5
		l *= 0.5
	return soma / tot

func _ridged(u: float, v: float, lambda: float, oct: int, s: int) -> float:
	var soma := 0.0
	var amp := 1.0
	var tot := 0.0
	var l := lambda
	for k in oct:
		var nx := maxi(1, _rond(LARGURA_PX / l))
		var ny := maxi(1, _rond(ALTURA_PX / l))
		var n := 1.0 - absf(2.0 * _vn(u, v, nx, ny, s + k * 11) - 1.0)
		soma += amp * n * n
		tot += amp
		amp *= 0.5
		l *= 0.5
	return soma / tot

func _du(u: float, c: float) -> float:
	var d := u - c
	d -= _rond(d)
	return d

func _bump(u: float, v: float, cu: float, cv: float, ru: float, rv: float) -> float:
	var du := _du(u, cu) / ru
	var dv := (v - cv) / rv
	var d2 := du * du + dv * dv
	if d2 >= 1.0:
		return 0.0
	var q := 1.0 - d2
	return q * q

func _seg_dist(u: float, v: float, a: Array, b: Array) -> float:
	var A: float = LARGURA_PX / ALTURA_PX
	var a0: float = a[0]
	var a1: float = a[1]
	var b0: float = b[0]
	var b1: float = b[1]
	var px: float = _du(u, a0) * A
	var py: float = v - a1
	var bx: float = _du(b0, a0) * A
	var by: float = b1 - a1
	var l2: float = bx * bx + by * by
	var t: float = 0.0
	if l2 > 0.0:
		t = (px * bx + py * by) / l2
	t = clampf(t, 0.0, 1.0)
	var dx: float = px - bx * t
	var dy: float = py - by * t
	return sqrt(dx * dx + dy * dy)

func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# Campos do terreno em (u, v). Mesmo calculo de TerrainModel.field().
func campos(u: float, v: float) -> Dictionary:
	var A := LARGURA_PX / ALTURA_PX
	var wu := u + (_fbm(u, v, 700000.0, 2, 31) - 0.5) * 0.045
	var wv := v + (_fbm(u, v, 700000.0, 2, 47) - 0.5) * 0.045
	var keep := 1.0
	for b in BLOBS:
		var bb := _bump(wu, wv, b[0], b[1], b[2], b[3])
		if bb > 0.0:
			keep *= (1.0 - bb)
	var L := 1.0 - keep
	var e := (L - 0.30) * 1.25
	var carve := 0.0
	for s in SEAS:
		var bb := _bump(wu, wv, s[0], s[1], s[2], s[3])
		if bb > 0.0:
			carve = maxf(carve, bb * s[4])
	var norte := _smooth(0.20, 0.115, wv) * (1.0 - 0.85 * _bump(wu, wv, 0.20, 0.14, 0.13, 0.11))
	carve = maxf(carve, norte * 1.2)
	var cd := 9.0
	for i in range(CANAL_PTS.size() - 1):
		cd = minf(cd, _seg_dist(wu, wv, CANAL_PTS[i], CANAL_PTS[i + 1]))
	var alargar := 1.0 + 0.5 * _fbm(u, v, 90000.0, 2, 61)
	var chv := _smooth(CANAL_W * alargar * 2.1, CANAL_W * alargar * 0.6, cd)
	carve = maxf(carve, chv * 1.0)
	var hr := sqrt(pow(_du(wu, HELLAS["u"]) * A, 2.0) + pow(wv - HELLAS["v"], 2.0))
	var anel := _smooth(HELLAS["sea"] + 0.012, HELLAS["sea"] - 0.006, hr) * _smooth(HELLAS["island"] - 0.012, HELLAS["island"] + 0.006, hr)
	carve = maxf(carve, anel * 1.1)
	e -= carve * 1.25
	var rid := _ridged(u, v, 260000.0, 5, 83)
	var hm := 0.0
	for mt in MOUNTS:
		var bb := _bump(wu, wv, mt[0], mt[1], mt[2], mt[3])
		if bb > 0.0:
			hm += bb * mt[4]
	e += hm * 0.55 * (0.35 + 0.65 * rid) * (1.0 if e > -0.1 else 0.3)
	var n := _fbm(u, v, 300000.0, 6, 5) - 0.5
	e += n * (0.16 + 0.10 * clampf(e, 0.0, 1.0))
	var lat := 90.0 - v * 180.0
	var t := pow(maxf(0.0, cos(lat * PI / 180.0)), 1.15) - 0.45 * maxf(0.0, e - 0.35)
	var m := 0.58 - 0.55 * clampf(e, 0.0, 1.0) + (_fbm(u, v, 260000.0, 4, 91) - 0.5) * 0.55
	m -= 0.26 * exp(-pow((lat - 22.0) / 12.0, 2.0)) + 0.24 * exp(-pow((lat + 24.0) / 12.0, 2.0))
	m += 0.10 * exp(-pow(lat / 12.0, 2.0))
	var c := _smooth(CANAL_W * 6.5, CANAL_W * 2.6, cd)
	var th := _bump(wu, wv, 0.30, 0.50, 0.075, 0.09) * _ridged(u, v, 60000.0, 3, 17)
	c = maxf(c, 1.0 if th > 0.38 else 0.0)
	return {"e": e, "m": m, "t": t, "c": c, "carve": carve, "cd": cd, "hr": hr}

# Bioma a partir dos campos (TerrainModel.classify)
func bioma(f: Dictionary) -> String:
	var e: float = f["e"]
	var m: float = f["m"]
	var t: float = f["t"]
	var c: float = f["c"]
	if e < 0.0:
		return "deep" if e < -0.30 else ("ocean" if e < -0.12 else "water")
	if e < 0.03:
		return "snow" if t < 0.17 else "shore"
	if t < 0.17 or e > 0.95:
		return "snow"
	if c > 0.5 and e < 0.6:
		return "canyon"
	if e > 0.72:
		return "mountain"
	if e > 0.50:
		return "hills"
	if m < 0.30:
		return "desert"
	if m < 0.44:
		return "plains"
	if m < 0.60:
		return "forest"
	return "dense_forest"

func agua(bioma_nome: String) -> bool:
	return bioma_nome == "deep" or bioma_nome == "ocean" or bioma_nome == "water"

# Mundo em pixels (como no JS): x com volta, y limitado entre os polos
func wrap_x(x: float) -> float:
	return fposmod(x, LARGURA_PX)

func clamp_y(y: float) -> float:
	return clampf(y, 0.0, ALTURA_PX)

func fuso_de(x_px: float) -> int:
	var idx := floori(wrap_x(x_px) / LARGURA_PX * FUSOS) % FUSOS
	return idx - FUSOS if idx > 12 else idx

func lat_de(y_px: float) -> float:
	return 90.0 - clamp_y(y_px) / ALTURA_PX * 180.0

func regiao_de(x_px: float, y_px: float) -> Dictionary:
	var utc := fuso_de(x_px)
	var la := lat_de(y_px)
	for r in REGIOES:
		if utc >= r["utc"][0] and utc <= r["utc"][1] and la >= r["lat"][0] and la <= r["lat"][1]:
			return r
	return REGIOES[REGIOES.size() - 1]
