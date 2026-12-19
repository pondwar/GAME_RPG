// tempo_real.js - Canal em tempo real (WebSocket) do Suritto, sem bibliotecas extras.
//   Endereco: ws://localhost:3000/ws
// Protocolo (mensagens em JSON de texto):
//   servidor -> cliente: { type: 'bem_vindo', id }            ao conectar
//                        { type: 'estado', jogadores: [...] } 10 vezes por segundo (todos os jogadores)
//   cliente -> servidor: { type: 'entrar', nome }             define o nome (ate 20 letras)
//                        { type: 'pos', x, z, rot, anim }     posicao atual (metros; rot em radianos)
//                        { type: 'golpe', tipo }              golpe ('golpe_h' ou 'golpe_b'); o servidor repassa aos outros
//   servidor -> cliente: { type: 'golpe', id, tipo }          um outro jogador bateu
// Ainda sem login, sem banco e sem regras de combate: so posicao, para provar a conexao.
import crypto from 'node:crypto';
import {
  FICHA_TESTE, ALCANCE_M, ATRASO_IMPACTO_MS, COOLDOWN_MS, ESCALA_DANO, criarTreino, treinoParaEnvio,
  rolarAtaque, aplicarDano, renascer, distancia,
} from './combate_treino.js';
import { ATRIBUTOS, rolarTeste } from './teste_pericia.js';
import { racaValida, bonusAtaqueRacial, RACAS_COM_SORTE, salvamento, SOPRO, rolarSopro, dentroDoCone, MAGIA_INFERNAL, dentroDoRaio,
  validarEscolhaHumana, bonusExtraPericia, bonusExtraAtaque, bonusExtraSalvamento } from './regras_raciais.js';

// Ficha de teste da pericia (fatia 2): ate existir login e banco, todo jogador rola com estes valores.
const FICHA_PERICIA_TESTE = {
  bonus: 4,                                    // bonus da pericia (trilha de EXP, de +0 a +15): +4
  atributos: { forca: 14, destreza: 12, constituicao: 13, inteligencia: 10, sabedoria: 11, carisma: 9 },
};

const GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';
const CAMINHO = '/ws';
const MAX_CLIENTES = 50;
const MAX_MENSAGEM = 4096;          // bytes; mensagem maior derruba a conexao
const INTERVALO_ENVIO = 100;        // ms (10 vezes por segundo)
const LIMITE_MUNDO = 200000;        // metros; o mundo de Ares tem ~100 km x 48 km, e a vila inicial fica em x ~ 3977 (fora disso a posicao e recusada)

const clientes = new Map();         // id -> { socket, jogador, buf, fragmento }
let proximoId = 1;
const treino = criarTreino();       // boneco de treino: a unica coisa que leva dano nesta fatia

function quadro(op, carga) {        // monta um quadro do servidor (sem mascara)
  const n = carga.length;
  let cabeca;
  if (n < 126) { cabeca = Buffer.alloc(2); cabeca[1] = n; }
  else if (n < 65536) { cabeca = Buffer.alloc(4); cabeca[1] = 126; cabeca.writeUInt16BE(n, 2); }
  else { cabeca = Buffer.alloc(10); cabeca[1] = 127; cabeca.writeBigUInt64BE(BigInt(n), 2); }
  cabeca[0] = 0x80 | op;            // FIN ligado: mensagem inteira em um quadro
  return Buffer.concat([cabeca, carga]);
}

function enviar(cliente, obj) {
  if (!cliente.socket.destroyed) cliente.socket.write(quadro(0x1, Buffer.from(JSON.stringify(obj), 'utf8')));
}

// Lê quadros completos do buffer. Devolve os quadros e o que sobrou para depois.
function lerQuadros(buf) {
  const quadros = [];
  while (buf.length >= 2) {
    const fin = (buf[0] & 0x80) !== 0;
    const op = buf[0] & 0x0f;
    const mascarado = (buf[1] & 0x80) !== 0;
    let n = buf[1] & 0x7f;
    let pos = 2;
    if (n === 126) { if (buf.length < 4) break; n = buf.readUInt16BE(2); pos = 4; }
    else if (n === 127) { if (buf.length < 10) break; n = Number(buf.readBigUInt64BE(2)); pos = 10; }
    if (n > MAX_MENSAGEM) return { quadros, resto: null, erro: true };
    let mascara = null;
    if (mascarado) { if (buf.length < pos + 4) break; mascara = buf.subarray(pos, pos + 4); pos += 4; }
    if (buf.length < pos + n) break;
    const carga = Buffer.from(buf.subarray(pos, pos + n));
    if (mascara) for (let i = 0; i < n; i++) carga[i] ^= mascara[i % 4];
    quadros.push({ fin, op, carga });
    buf = buf.subarray(pos + n);
  }
  return { quadros, resto: buf, erro: false };
}

function remover(id) {
  const c = clientes.get(id);
  if (!c) return;
  clientes.delete(id);
  c.socket.destroy();
}

// Resolve o golpe no impacto: alcance, rolagem pela ficha e dano no boneco de treino. Manda o resultado para todos.
function resolverGolpe(id) {
  const c = clientes.get(id);
  if (!c || treino.pv <= 0) return;
  const j = c.jogador;
  if (distancia(j.x, j.z, treino.x, treino.z) > ALCANCE_M) {
    enviar(c, { type: 'rolagem', de: id, nome: j.nome, longe: true, texto: 'Longe demais do boneco' });
    return;
  }
  // regras de raca do atacante: Pequeno +1 no ataque; halfling rerrola o 1 (Sortudo)
  const r = rolarAtaque({ ...FICHA_TESTE, racial: bonusAtaqueRacial(c.raca, {}, treino.tipo) + bonusExtraAtaque(c.escolha), sorte: RACAS_COM_SORTE.includes(c.raca) }, treino.ca);
  const caiu = r.acertou && aplicarDano(treino, r.dano, Date.now());
  const msg = { type: 'rolagem', de: id, nome: j.nome, arma: FICHA_TESTE.nome, ...r, caiu, pv: treino.pv, pvMax: treino.pvMax };
  for (const outro of clientes.values()) enviar(outro, msg);
}

function tratarMensagem(id, texto) {
  const c = clientes.get(id);
  let msg;
  try { msg = JSON.parse(texto); } catch { return; }
  if (!msg || typeof msg !== 'object') return;
  if (msg.type === 'entrar' && typeof msg.nome === 'string') {
    const limpo = msg.nome.replace(/[^\p{L}\p{N} _-]/gu, '').trim().slice(0, 20);
    if (limpo) c.jogador.nome = limpo;
    c.raca = racaValida(msg.raca);     // raca fica no servidor (as regras e as rolagens usam a dela)
    c.escolha = validarEscolhaHumana(c.raca, msg.talento, msg.pericias);   // humano: talento extra e 4 pericias (ou null)
  } else if (msg.type === 'pos') {
    const ok = [msg.x, msg.z].every(v => Number.isFinite(v) && Math.abs(v) <= LIMITE_MUNDO);
    if (!ok) return;
    c.jogador.x = msg.x;
    c.jogador.z = msg.z;
    c.jogador.rot = Number.isFinite(msg.rot) ? msg.rot : 0;
    c.jogador.anim = typeof msg.anim === 'string' ? msg.anim.slice(0, 20) : 'idle';
  } else if (msg.type === 'teste') {
    // teste de pericia (ex.: abrir uma porta): o resultado vai so para quem pediu. Dificuldade de 2 a 30.
    const agora = Date.now();
    if (agora - (c.ultimoTeste || 0) < 500) return;
    c.ultimoTeste = agora;
    const atributo = ATRIBUTOS.includes(msg.atributo) ? msg.atributo : null;
    const dif = Number.isInteger(msg.dificuldade) && msg.dificuldade >= 2 && msg.dificuldade <= 30 ? msg.dificuldade : null;
    if (!atributo || dif === null) return;
    // pericia e raca (opcionais): o bonus racial da pericia entra no teste (teste_pericia.js). Sem raca, nada muda.
    const pericia = typeof msg.pericia === 'string' && /^[a-z_]{2,20}$/.test(msg.pericia) ? msg.pericia : null;
    const r = rolarTeste({ bonus: FICHA_PERICIA_TESTE.bonus, valor: FICHA_PERICIA_TESTE.atributos[atributo], dificuldade: dif, pericia, raca: c.raca, extra: bonusExtraPericia(c.escolha, pericia) });
    enviar(c, { type: 'resultado_teste', atributo, pericia, raca: c.raca || null, ...r });
  } else if (msg.type === 'salvamento') {
    // teste de resistencia (veneno, medo, magia...): tipo fort | ref | von; efeito opcional. So quem pediu recebe.
    const agora = Date.now();
    if (agora - (c.ultimoTeste || 0) < 500) return;
    c.ultimoTeste = agora;
    const tipo = ['fort', 'ref', 'von'].includes(msg.tipo) ? msg.tipo : null;
    const dif = Number.isInteger(msg.dificuldade) && msg.dificuldade >= 2 && msg.dificuldade <= 30 ? msg.dificuldade : null;
    const efeito = ['nenhum', 'veneno', 'medo', 'encantamento', 'ilusao', 'magia', 'sono', 'fogo'].includes(msg.efeito) ? msg.efeito : 'nenhum';
    if (!tipo || dif === null) return;
    const r = salvamento({ raca: c.raca, atributos: FICHA_PERICIA_TESTE.atributos, tipo, dificuldade: dif, efeito, extra: bonusExtraSalvamento(c.escolha, tipo) });
    enviar(c, { type: 'resultado_salvamento', tipo, efeito, raca: c.raca || null, ...r });
  } else if (msg.type === 'sopro') {
    // sopro de dragao: so o draconato, com recarga. O servidor usa a posicao e o rumo que ele mesmo guardou.
    if (c.raca !== SOPRO.raca) return;
    const agora = Date.now();
    if (agora - (c.ultimoSopro || 0) < SOPRO.recargaMs) {
      enviar(c, { type: 'sopro_recusado', restante: SOPRO.recargaMs - (agora - c.ultimoSopro) });
      return;
    }
    c.ultimoSopro = agora;
    const j = c.jogador;
    const aviso = { type: 'sopro', de: id, nome: j.nome, x: j.x, z: j.z, rot: j.rot, alcance: SOPRO.alcance, meioAngulo: SOPRO.meioAngulo, atingiu: false };
    if (treino.pv > 0 && dentroDoCone(j, treino)) {
      const r = rolarSopro({ nivel: 1, con: FICHA_PERICIA_TESTE.atributos.constituicao, alvoReflexos: 0, escala: ESCALA_DANO });
      const caiu = aplicarDano(treino, r.dano, agora);
      Object.assign(aviso, { atingiu: true, ...r, caiu, pv: treino.pv, pvMax: treino.pvMax });
    }
    for (const outro of clientes.values()) enviar(outro, aviso);
  } else if (msg.type === 'magia') {
    // repreensao infernal (tiferino): raio de fogo reto; so o tiferino, com recarga; Carisma dita a dificuldade
    if (c.raca !== MAGIA_INFERNAL.raca) return;
    const agora = Date.now();
    if (agora - (c.ultimaMagia || 0) < MAGIA_INFERNAL.recargaMs) {
      enviar(c, { type: 'magia_recusada', restante: MAGIA_INFERNAL.recargaMs - (agora - c.ultimaMagia) });
      return;
    }
    c.ultimaMagia = agora;
    const j = c.jogador;
    const aviso = { type: 'magia', de: id, nome: j.nome, magia: MAGIA_INFERNAL.nome, x: j.x, z: j.z, rot: j.rot, alcance: MAGIA_INFERNAL.alcance, largura: MAGIA_INFERNAL.largura, atingiu: false };
    if (treino.pv > 0 && dentroDoRaio(j, treino)) {
      const r = rolarSopro({ nivel: 1, atributo: FICHA_PERICIA_TESTE.atributos.carisma, alvoReflexos: 0, escala: ESCALA_DANO, magia: MAGIA_INFERNAL });
      const caiu = aplicarDano(treino, r.dano, agora);
      Object.assign(aviso, { atingiu: true, ...r, caiu, pv: treino.pv, pvMax: treino.pvMax });
    }
    for (const outro of clientes.values()) enviar(outro, aviso);
  } else if (msg.type === 'golpe') {
    // golpe: repassa na hora para os outros jogadores (no maximo um a cada 300 ms por jogador)
    const agora = Date.now();
    if (agora - (c.ultimoGolpe || 0) < 300) return;
    c.ultimoGolpe = agora;
    const tipo = msg.tipo === 'golpe_b' ? 'golpe_b' : 'golpe_h';
    const aviso = { type: 'golpe', id, tipo };
    for (const [outroId, outro] of clientes) if (outroId !== id) enviar(outro, aviso);
    // o golpe de verdade (rolagem e dano) so conta no ritmo da espada, e o dano entra no impacto
    if (agora - (c.ultimoAtaque || 0) >= COOLDOWN_MS) {
      c.ultimoAtaque = agora;
      setTimeout(() => resolverGolpe(id), ATRASO_IMPACTO_MS);
    }
  }
}

function tratarDados(id, dados) {
  const c = clientes.get(id);
  if (!c) return;
  c.buf = Buffer.concat([c.buf, dados]);
  const { quadros, resto, erro } = lerQuadros(c.buf);
  if (erro) return remover(id);
  c.buf = resto;
  for (const q of quadros) {
    if (q.op === 0x8) { c.socket.write(quadro(0x8, Buffer.alloc(0))); return remover(id); }   // fechar
    if (q.op === 0x9) { c.socket.write(quadro(0xa, q.carga)); continue; }                     // ping -> pong
    if (q.op === 0x1 || q.op === 0x0) {                                                       // texto (inteiro ou em partes)
      c.fragmento = Buffer.concat([c.fragmento || Buffer.alloc(0), q.carga]);
      if (q.fin) { tratarMensagem(id, c.fragmento.toString('utf8')); c.fragmento = null; }
    }
  }
}

export function iniciarTempoReal(servidor) {
  servidor.on('upgrade', (req, socket, cabeca) => {
    const url = new URL(req.url, 'http://localhost');
    const chave = req.headers['sec-websocket-key'];
    if (url.pathname !== CAMINHO || !chave || req.headers.upgrade?.toLowerCase() !== 'websocket') {
      socket.write('HTTP/1.1 404 Not Found\r\nConnection: close\r\n\r\n');
      return socket.destroy();
    }
    if (clientes.size >= MAX_CLIENTES) {
      socket.write('HTTP/1.1 503 Service Unavailable\r\nConnection: close\r\n\r\n');
      return socket.destroy();
    }
    const aceite = crypto.createHash('sha1').update(chave + GUID).digest('base64');
    socket.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n' +
      `Sec-WebSocket-Accept: ${aceite}\r\n\r\n`);
    socket.setNoDelay(true);

    const id = proximoId++;
    const cliente = {
      socket,
      jogador: { id, nome: 'jogador' + id, x: 0, z: 0, rot: 0, anim: 'idle' },
      buf: Buffer.alloc(0),
      fragmento: null,
    };
    clientes.set(id, cliente);
    enviar(cliente, { type: 'bem_vindo', id });
    if (cabeca && cabeca.length) tratarDados(id, cabeca);
    socket.on('data', dados => tratarDados(id, dados));
    socket.on('close', () => remover(id));
    socket.on('error', () => remover(id));
  });

  setInterval(() => {
    if (clientes.size === 0) return;
    const jogadores = [...clientes.values()].map(c => c.jogador);
    renascer(treino, Date.now());
    const msg = { type: 'estado', jogadores, treino: treinoParaEnvio(treino) };
    for (const c of clientes.values()) enviar(c, msg);
  }, INTERVALO_ENVIO).unref();

  console.log(`[tempo-real] conexao em ws://…${CAMINHO} (ate ${MAX_CLIENTES} jogadores)`);
}
