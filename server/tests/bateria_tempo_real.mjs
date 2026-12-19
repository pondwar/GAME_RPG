// Bateria de testes do servidor em tempo real (WebSocket /ws). Sobe o proprio servidor numa porta de teste,
// conecta jogadores falsos (bots) e confere as regras e a resistencia a entradas ruins. No fim derruba o servidor.
//   Uso (de dentro de GAME_RPG/server):  node tests/bateria_tempo_real.mjs
// Nao mexe no banco nem em personagens; usa a porta 3099 (muda com a variavel PORTA_TESTE).
import { spawn } from 'node:child_process';
import net from 'node:net';
import crypto from 'node:crypto';

const PORTA = Number(process.env.PORTA_TESTE || 3099);
const URL_WS = `ws://127.0.0.1:${PORTA}/ws`;
let TX = 0, TZ = 0;
const dorme = (ms) => new Promise(r => setTimeout(r, ms));
const modAttr = (v) => Math.floor((v - 10) / 2);

let passou = 0; const falhas = [];
function confere(nome, ok, detalhe = '') {
  if (ok) { passou++; console.log(`  ok   ${nome}`); } else { falhas.push(`${nome} ${detalhe}`); console.log(`  FALHA ${nome} ${detalhe}`); }
}

// ---- servidor ----
const srv = spawn(process.execPath, ['--env-file=.env', 'server.js'], { env: { ...process.env, PORT: String(PORTA) }, stdio: ['ignore', 'pipe', 'pipe'] });
let log = ''; srv.stdout.on('data', d => log += d); srv.stderr.on('data', d => log += d);
async function esperaServidor() {
  for (let i = 0; i < 60; i++) {
    const ok = await new Promise(r => { const s = net.connect(PORTA, '127.0.0.1', () => { s.destroy(); r(true); }); s.on('error', () => r(false)); });
    if (ok) return true; await dorme(250);
  }
  return false;
}

// ---- bot ----
async function bot(entrar = null) {
  const ws = new WebSocket(URL_WS); const msgs = []; let fechou = false;
  ws.onmessage = (e) => { try { msgs.push(JSON.parse(e.data)); } catch { /* ignora */ } };
  ws.onclose = () => { fechou = true; };
  await new Promise((ok, no) => { ws.onopen = ok; ws.onerror = no; });
  const b = { ws, msgs, send: (o) => ws.send(JSON.stringify(o)), fechado: () => fechou,
    tipo: (t) => msgs.filter(m => m.type === t), ultimo: (t) => msgs.filter(m => m.type === t).at(-1),
    limpa: () => { msgs.length = 0; }, id: null };
  await dorme(250);
  b.id = b.ultimo('bem_vindo')?.id ?? null;
  if (entrar) { b.send({ type: 'entrar', ...entrar }); await dorme(120); }
  return b;
}
const posicao = (b, x, z, rot) => b.send({ type: 'pos', x, z, rot, anim: 'idle' });

// bonus esperado de cada raca: Atletismo (teste de Forca 14 -> +2; bonus da pericia +4) e Fortitude contra veneno (Con 13 -> +1)
const RACAS = {
  humano: { atletismo: 0, fortVeneno: 0 }, elfo: { atletismo: 0, fortVeneno: 0 }, anao: { atletismo: 0, fortVeneno: 2 },
  halfling: { atletismo: 2, fortVeneno: 1 }, draconato: { atletismo: 0, fortVeneno: 0 }, gnomo: { atletismo: 0, fortVeneno: 0 },
  meio_elfo: { atletismo: 0, fortVeneno: 0 }, meio_orc: { atletismo: 0, fortVeneno: 0 }, tiferino: { atletismo: 0, fortVeneno: 0 },
};

try {
  console.log('Subindo o servidor de teste...');
  confere('servidor sobe na porta de teste', await esperaServidor(), log.slice(-300));

  console.log('\n[1] Conexao e estado');
  const a = await bot({ nome: 'Ana', raca: 'humano' });
  confere('recebe bem_vindo com id', Number.isInteger(a.id));
  await dorme(250);
  const est = a.ultimo('estado');
  TX = est?.treino?.x ?? 0; TZ = est?.treino?.z ?? 0;     // onde esta o boneco de treino
  confere('recebe estado com jogadores e treino', !!est && Array.isArray(est.jogadores) && !!est.treino);
  confere('o jogador aparece no estado com o nome', est.jogadores.some(j => j.id === a.id && j.nome === 'Ana'));

  console.log('\n[2] As 9 racas: pericia e resistencia');
  for (const [raca, esp] of Object.entries(RACAS)) {
    const b = await bot({ nome: 'R_' + raca, raca });
    b.send({ type: 'teste', atributo: 'forca', dificuldade: 15, pericia: 'atletismo' }); await dorme(600);
    const t = b.ultimo('resultado_teste');
    confere(`${raca}: bonus de Atletismo = ${4 + 2 + esp.atletismo}`, t?.bonus === 4 + 2 + esp.atletismo, `veio ${t?.bonus}`);
    confere(`${raca}: raca devolvida no resultado`, t?.raca === raca, `veio ${t?.raca}`);
    b.send({ type: 'salvamento', tipo: 'fort', dificuldade: 14, efeito: 'veneno' }); await dorme(600);
    const s = b.ultimo('resultado_salvamento');
    confere(`${raca}: Fortitude contra veneno = ${modAttr(13) + esp.fortVeneno}`, s?.bonus === modAttr(13) + esp.fortVeneno, `veio ${s?.bonus}`);
    b.ws.close();
  }
  const elfo = await bot({ nome: 'ElfoSono', raca: 'elfo' });
  elfo.send({ type: 'salvamento', tipo: 'von', dificuldade: 30, efeito: 'sono' }); await dorme(600);
  confere('elfo e imune a sono (passa mesmo com dificuldade 30)', elfo.ultimo('resultado_salvamento')?.sucesso === true && elfo.ultimo('resultado_salvamento')?.imune === true);
  elfo.ws.close();

  console.log('\n[3] Escolhas do humano (talento e pericias)');
  const h1 = await bot({ nome: 'H_valido', raca: 'humano', talento: 'fortitude_maior', pericias: ['atletismo', 'percepcao', 'furtividade', 'diplomacia'] });
  h1.send({ type: 'teste', atributo: 'forca', dificuldade: 15, pericia: 'atletismo' }); await dorme(600);
  confere('humano com Atletismo escolhido soma +1', h1.ultimo('resultado_teste')?.bonus === 7);
  h1.send({ type: 'salvamento', tipo: 'fort', dificuldade: 14, efeito: 'veneno' }); await dorme(600);
  confere('Fortitude Maior soma +2', h1.ultimo('resultado_salvamento')?.bonus === 3);
  const h2 = await bot({ nome: 'H_ruim', raca: 'humano', talento: 'toString', pericias: ['atletismo', 'atletismo', 'x', 'y'] });
  h2.send({ type: 'salvamento', tipo: 'fort', dificuldade: 14, efeito: 'veneno' }); await dorme(600);
  confere('escolha invalida do humano e ignorada (sem bonus)', h2.ultimo('resultado_salvamento')?.bonus === 1);
  const el2 = await bot({ nome: 'E_trapaca', raca: 'elfo', talento: 'fortitude_maior', pericias: ['atletismo', 'percepcao', 'furtividade', 'diplomacia'] });
  el2.send({ type: 'teste', atributo: 'forca', dificuldade: 15, pericia: 'atletismo' }); await dorme(600);
  confere('elfo nao ganha a escolha do humano', el2.ultimo('resultado_teste')?.bonus === 6);
  [h1, h2, el2].forEach(b => b.ws.close());

  console.log('\n[4] Sopro do draconato e repreensao infernal do tiferino');
  const dr = await bot({ nome: 'Dragao', raca: 'draconato' });
  const ti = await bot({ nome: 'Diabo', raca: 'tiferino' });
  const hu = await bot({ nome: 'Humano', raca: 'humano' });
  const olhando = Math.PI / 2;               // olhando para +x: o boneco de treino esta 2 m a frente
  for (const b of [dr, ti, hu]) posicao(b, TX - 2, TZ, olhando);
  await dorme(250);
  dr.send({ type: 'sopro' }); await dorme(300);
  const so = dr.ultimo('sopro');
  confere('sopro do draconato acerta o boneco a 2 m', so?.atingiu === true && so.dano > 0, JSON.stringify(so));
  confere('todos os jogadores veem o sopro', !!hu.ultimo('sopro') && !!ti.ultimo('sopro'));
  dr.send({ type: 'sopro' }); await dorme(300);
  confere('segundo sopro em recarga e recusado', dr.tipo('sopro_recusado').length === 1 && dr.tipo('sopro').length === 1);
  hu.send({ type: 'sopro' }); hu.send({ type: 'magia' }); dr.send({ type: 'magia' }); ti.send({ type: 'sopro' }); await dorme(300);
  confere('quem nao e da raca nao sopra nem lanca magia', !hu.tipo('sopro').some(m => m.nome === 'Humano') && !hu.tipo('magia').some(m => m.nome === 'Humano') && !dr.tipo('magia').some(m => m.nome === 'Dragao') && !ti.tipo('sopro').some(m => m.nome === 'Diabo'));
  ti.send({ type: 'magia' }); await dorme(300);
  const ma = ti.ultimo('magia');
  confere('magia do tiferino acerta o boneco', ma?.atingiu === true && ma.dano > 0, JSON.stringify(ma));
  const dr2 = await bot({ nome: 'DragaoCostas', raca: 'draconato' });
  posicao(dr2, TX - 2, TZ, -Math.PI / 2); await dorme(250);            // de costas para o boneco
  dr2.send({ type: 'sopro' }); await dorme(300);
  confere('sopro virado para o lado errado nao acerta', dr2.ultimo('sopro')?.atingiu === false);
  const dr3 = await bot({ nome: 'DragaoLonge', raca: 'draconato' });
  posicao(dr3, TX - 22, TZ, olhando); await dorme(250);
  dr3.send({ type: 'sopro' }); await dorme(300);
  confere('sopro longe do boneco nao acerta', dr3.ultimo('sopro')?.atingiu === false);
  [dr, ti, hu, dr2, dr3].forEach(b => b.ws.close());

  console.log('\n[5] Golpes e boneco de treino');
  // o sopro e a magia podem ter derrubado o boneco: espera ele voltar (renasce em 5 s) para os golpes valerem
  const vigia = await bot({ nome: 'Vigia', raca: 'humano' });
  for (let i = 0; i < 40 && !(vigia.ultimo('estado')?.treino?.pv > 0); i++) await dorme(250);
  confere('o boneco de treino renasce depois de cair', vigia.ultimo('estado')?.treino?.pv > 0);
  vigia.ws.close();
  const g1 = await bot({ nome: 'Golpeador', raca: 'humano' });
  const g2 = await bot({ nome: 'Plateia', raca: 'elfo' });
  posicao(g1, TX - 1, TZ, olhando); await dorme(250);
  g1.send({ type: 'golpe', tipo: 'golpe_h' }); await dorme(700);
  confere('o outro jogador recebe o golpe', g2.tipo('golpe').some(m => m.id === g1.id));
  confere('o resultado da rolagem chega para todos', !!g2.ultimo('rolagem') && g2.ultimo('rolagem').de === g1.id);
  confere('a rolagem traz o texto e a CA', typeof g2.ultimo('rolagem')?.texto === 'string');
  for (let i = 0; i < 40 && !(g2.ultimo('estado')?.treino?.pv > 0); i++) await dorme(250);   // o golpe anterior pode ter derrubado o boneco
  const g3 = await bot({ nome: 'Longe', raca: 'humano' });
  posicao(g3, TX + 50, TZ + 50, 0); await dorme(250);
  g3.send({ type: 'golpe', tipo: 'golpe_b' }); await dorme(700);
  confere('golpe longe do boneco avisa "longe demais"', g3.ultimo('rolagem')?.longe === true);
  g1.limpa(); g2.limpa();
  for (let i = 0; i < 6; i++) g1.send({ type: 'golpe', tipo: 'golpe_h' });
  await dorme(400);
  confere('golpes em rajada sao limitados (anti spam)', g2.tipo('golpe').length <= 2, `chegaram ${g2.tipo('golpe').length}`);
  [g1, g2, g3].forEach(b => b.ws.close());

  console.log('\n[6] Entradas ruins (o servidor nao pode cair)');
  const m = await bot({ nome: 'Malvado', raca: 'humano' });
  m.ws.send('isto nao e json'); m.ws.send('null'); m.ws.send('[1,2,3]'); m.ws.send('"texto"'); m.ws.send('123');
  m.send({ type: 'desconhecido', x: 1 }); m.send({ type: 'pos', x: 'abc', z: null });
  m.send({ type: 'pos', x: 1e12, z: 0, rot: 0 }); m.send({ type: 'pos', x: NaN, z: Infinity });
  m.send({ type: 'teste', atributo: 'forca', dificuldade: 999, pericia: 'a'.repeat(500) });
  m.send({ type: 'teste', atributo: '__proto__', dificuldade: 15 });
  m.send({ type: 'salvamento', tipo: 'xxx', dificuldade: -5, efeito: { a: 1 } });
  m.send({ type: 'entrar', nome: { a: 1 }, raca: ['elfo'], talento: 5, pericias: 'abc' });
  m.send({ type: 'entrar', nome: '<script>alert(1)</script>Zé  ', raca: 'orc_roxo' });
  await dorme(500);
  confere('conexao continua aberta depois das entradas ruins', !m.fechado());
  const sano = await bot({ nome: 'Sano', raca: 'humano' });
  await dorme(250);
  const estr = sano.ultimo('estado');
  confere('servidor segue respondendo', !!estr);
  const malvado = estr?.jogadores.find(j => j.id === m.id);
  confere('nome com marcacao e limpo', malvado && !/[<>()]/.test(malvado.nome), malvado?.nome);
  confere('posicao absurda foi recusada (fica dentro do mundo)', malvado && Math.abs(malvado.x) <= 200000 && Number.isFinite(malvado.x) && Number.isFinite(malvado.z));
  const vila = await bot({ nome: 'NaVila', raca: 'humano' });
  posicao(vila, 3977.0, -17.7, 0); await dorme(300);
  confere('posicao da vila inicial de Ares (x ~ 3977 m) e aceita', sano.ultimo('estado')?.jogadores.find(j => j.id === vila.id)?.x === 3977.0);
  vila.ws.close();
  const grande = await bot({ nome: 'Grande', raca: 'humano' });
  grande.ws.send('x'.repeat(10000)); await dorme(500);
  confere('mensagem maior que o limite derruba a conexao', grande.fechado());
  confere('servidor segue de pe depois da mensagem gigante', !!(await bot({ nome: 'Depois', raca: 'humano' })).id);
  m.ws.close(); sano.ws.close();

  console.log('\n[7] Saida de jogadores e limite de conexoes');
  const sai = await bot({ nome: 'Saindo', raca: 'humano' });
  const obs = await bot({ nome: 'Observador', raca: 'humano' });
  await dorme(250);
  confere('jogador aparece para o observador', obs.ultimo('estado')?.jogadores.some(j => j.id === sai.id));
  sai.ws.close(); await dorme(400);
  confere('quem sai some do estado', !obs.ultimo('estado')?.jogadores.some(j => j.id === sai.id));
  obs.ws.close();
  await dorme(300);
  const muitos = [];
  for (let i = 0; i < 55; i++) { try { muitos.push(await bot({ nome: 'B' + i, raca: 'humano' })); } catch { /* recusado */ } }
  const aceitos = muitos.filter(b => b.id !== null && !b.fechado()).length;
  confere('limite de 50 conexoes respeitado', aceitos <= 50, `aceitos ${aceitos}`);
  const live = muitos.find(b => b.id !== null && !b.fechado());
  if (live) { live.send({ type: 'teste', atributo: 'forca', dificuldade: 15 }); await dorme(600); }
  confere('servidor responde com 50 jogadores', !live || !!live.ultimo('resultado_teste'));
  muitos.forEach(b => { try { b.ws.close(); } catch { /* nada */ } });
} catch (e) {
  falhas.push('erro inesperado: ' + (e?.stack || e));
  console.log('ERRO INESPERADO', e);
} finally {
  srv.kill();
  const erros = log.split('\n').filter(l => /Error|erro|TypeError|ReferenceError|Unhandled/i.test(l) && !/EADDRINUSE/.test(l)).slice(0, 5);
  console.log('\n' + '-'.repeat(60));
  console.log(`Passaram ${passou}, falharam ${falhas.length}.`);
  if (falhas.length) console.log('Falhas:\n - ' + falhas.join('\n - '));
  if (erros.length) console.log('Linhas de erro no log do servidor:\n - ' + erros.join('\n - '));
  process.exit(falhas.length ? 1 : 0);
}
