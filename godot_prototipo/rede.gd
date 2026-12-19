extends Node

# Conexão com o servidor em tempo real (ws://.../ws). Protocolo: GAME_RPG/server/src/tempo_real.js.
# Envia a posição do jogador e recebe a lista de todos os jogadores 10 vezes por segundo.

signal bem_vindo(id: int)
signal estado(jogadores: Array)
signal golpe_recebido(id: int, tipo: String)
signal rolagem_recebida(dados: Dictionary)     # resultado de um golpe, decidido pelo servidor
signal treino_recebido(dados: Dictionary)     # estado do boneco de treino (PV, posição)
signal resultado_teste_recebido(dados: Dictionary)     # resultado de um teste de perícia (só para quem pediu)
signal resultado_salvamento_recebido(dados: Dictionary)     # resultado de um teste de resistência (só para quem pediu)
signal sopro_recebido(dados: Dictionary)     # alguém soprou fogo (todos veem; o servidor já traz o resultado)
signal sopro_recusado(restante_ms: int)      # sopro em recarga
signal magia_recebida(dados: Dictionary)     # alguém lançou a repreensão infernal (tiferino)
signal magia_recusada(restante_ms: int)

var meu_id := -1
var _ws := WebSocketPeer.new()

func conectar(endereco: String) -> void:
	var erro := _ws.connect_to_url(endereco)
	if erro != OK:
		push_error("Não consegui conectar em %s (erro %d)" % [endereco, erro])

func conectado() -> bool:
	return _ws.get_ready_state() == WebSocketPeer.STATE_OPEN

func enviar(dados: Dictionary) -> void:
	if conectado():
		_ws.send_text(JSON.stringify(dados))

func _process(_delta: float) -> void:
	_ws.poll()
	if not conectado():
		return
	while _ws.get_available_packet_count() > 0:
		var msg = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(msg) != TYPE_DICTIONARY:
			continue
		if msg.get("type") == "bem_vindo":
			meu_id = int(msg.get("id", -1))
			bem_vindo.emit(meu_id)
		elif msg.get("type") == "estado":
			estado.emit(msg.get("jogadores", []))
			if msg.has("treino"):
				treino_recebido.emit(msg["treino"])
		elif msg.get("type") == "rolagem":
			rolagem_recebida.emit(msg)
		elif msg.get("type") == "resultado_teste":
			resultado_teste_recebido.emit(msg)
		elif msg.get("type") == "sopro":
			sopro_recebido.emit(msg)
		elif msg.get("type") == "magia":
			magia_recebida.emit(msg)
		elif msg.get("type") == "magia_recusada":
			magia_recusada.emit(int(msg.get("restante", 0)))
		elif msg.get("type") == "sopro_recusado":
			sopro_recusado.emit(int(msg.get("restante", 0)))
		elif msg.get("type") == "resultado_salvamento":
			resultado_salvamento_recebido.emit(msg)
		elif msg.get("type") == "golpe":
			golpe_recebido.emit(int(msg.get("id", -1)), String(msg.get("tipo", "golpe_h")))
