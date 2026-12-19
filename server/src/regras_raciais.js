// regras_raciais.js - Regras de raca do Suritto no servidor (fonte unica para o Godot e para o servidor).
// Base: D&D 3.5 SRD (Player's Handbook, capitulo de racas). Draconato e tiferino sao nossos (liberdade criativa),
// e o traco deles entra como reducao fixa de dano (RESISTENCIA_DANO).
//
// O servidor decide as rolagens; o Godot so mostra. Quem chama estas funcoes: teste_pericia.js (pericias),
// tempo_real.js (salvamento e ataque).

export const RACAS = {
  humano:    { nome: 'Humano',    tamanho: 'Medio',   velocidade: 30 },
  elfo:      { nome: 'Elfo',      tamanho: 'Medio',   velocidade: 30 },
  anao:      { nome: 'Anão',      tamanho: 'Medio',   velocidade: 20 },
  halfling:  { nome: 'Halfling',  tamanho: 'Pequeno', velocidade: 20 },
  draconato: { nome: 'Draconato', tamanho: 'Medio',   velocidade: 30 },
  gnomo:     { nome: 'Gnomo',     tamanho: 'Pequeno', velocidade: 20 },
  meio_elfo: { nome: 'Meio-elfo', tamanho: 'Medio',   velocidade: 30 },
  meio_orc:  { nome: 'Meio-orc',  tamanho: 'Medio',   velocidade: 30 },
  tiferino:  { nome: 'Tiferino',  tamanho: 'Medio',   velocidade: 30 }
};

// Bonus racial em testes de resistencia (3.5 SRD). 'todos' vale para qualquer efeito.
//   anao: +2 contra veneno e magia (3.5: "+2 vs spells and spell-like effects")
//   elfo e meio-elfo: +2 contra encantamento; imunes a sono magico
//   gnomo: +2 contra ilusao
//   halfling: +1 em todo teste (3.5); +2 extra contra medo (morale)
export const BONUS_SALVAMENTO = {
  anao: { veneno: 2, magia: 2 },
  elfo: { encantamento: 2 },
  meio_elfo: { encantamento: 2 },
  gnomo: { ilusao: 2 },
  halfling: { todos: 1, medo: 2 }
};
export const IMUNIDADES = { elfo: ['sono'], meio_elfo: ['sono'] };

// Reducao fixa de dano por tipo (nossa; a 3.5 usa resistencia a energia N). Minimo de 1 de dano.
export const RESISTENCIA_DANO = { draconato: { fogo: 2 }, tiferino: { fogo: 2 } };

// Bonus racial em pericias, pelos ids de js/skills.js (3.5 SRD)
//   elfo: +2 Percepcao (Escuta, Procurar, Observar)
//   meio-elfo: +1 Percepcao; +2 Diplomacia
//   gnomo: +2 Percepcao (Escuta); +2 Herbologia & Alquimia (oficio de alquimia)
//   halfling: +2 Furtividade; +2 Atletismo (Escalar, Saltar); +2 Percepcao (Escuta)
//   anao: +2 Mineracao (procurar pedra); +2 Metalurgia & Forja (oficio em pedra e metal); +2 Investigacao (avaliar pedra e metal)
export const BONUS_PERICIA = {
  elfo: { percepcao: 2 },
  meio_elfo: { percepcao: 1, diplomacia: 2 },
  gnomo: { percepcao: 2, herblore: 2 },
  halfling: { furtividade: 2, atletismo: 2, percepcao: 2 },
  anao: { mining: 2, smithing: 2, investigacao: 2 }
};

// Sortudo do halfling (nosso traco): rerrola o 1 natural no ataque, no teste de pericia e no salvamento.
export const RACAS_COM_SORTE = ['halfling'];

const ATRIBUTO_DO_SALVAMENTO = { fort: 'constituicao', ref: 'destreza', von: 'sabedoria' };

export function racaValida(raca) {
  return typeof raca === 'string' && Object.prototype.hasOwnProperty.call(RACAS, raca) ? raca : null;
}

// Pequeno: +1 de CA e +1 em todo ataque (3.5 SRD)
export function ehPequeno(raca) {
  return !!RACAS[racaValida(raca)] && RACAS[raca].tamanho === 'Pequeno';
}

// Bonus de ataque racial: Pequeno +1 em todo ataque; halfling +1 com arma de arremesso ou funda (3.5 SRD)
export function bonusAtaqueRacial(raca, arma = {}, alvoTipo = null) {
  let b = ehPequeno(raca) ? 1 : 0;
  if (raca === 'halfling' && (arma.arremesso || arma.funda)) b += 1;
  b += bonusContraTipo(raca, alvoTipo);
  return b;
}

// Bonus de ataque contra um tipo de alvo (3.5 SRD): anao +1 contra orc e goblinoide; gnomo +1 contra kobold e goblinoide
export const BONUS_CONTRA_TIPO = {
  anao: { orc: 1, goblinoide: 1 },
  gnomo: { kobold: 1, goblinoide: 1 }
};
export function bonusContraTipo(raca, alvoTipo) {
  return ((BONUS_CONTRA_TIPO[racaValida(raca)] || {})[alvoTipo]) || 0;
}

// Visao (3.5 SRD). cone: visao na penumbra (elfo, meio-elfo, gnomo) enxerga o dobro de longe.
// escuro: visao no escuro (anao, meio-orc, tiferino) ve a volta toda perto, em preto e branco.
export function visaoCone(raca) {
  return ['elfo', 'meio_elfo', 'gnomo'].includes(racaValida(raca)) ? 2 : 1;
}
export function visaoEscuro(raca) {
  return ['anao', 'meio_orc', 'tiferino'].includes(racaValida(raca));
}

// Fator de velocidade: 30 pes = 1; 20 pes = 2/3 (anao, halfling, gnomo)
export function fatorVelocidade(raca) {
  const r = RACAS[racaValida(raca)];
  return r ? r.velocidade / 30 : 1;
}

export function bonusPericia(raca, pericia) {
  return ((BONUS_PERICIA[racaValida(raca)] || {})[pericia]) || 0;
}

// ---- Humano: 1 talento extra e 4 pericias extras no 1o nivel (3.5 SRD) ----
// O jogo ainda nao tem o sistema de talentos inteiro: estes 4 sao os que ja mexem em algo que existe hoje.
//   salv = bonus em teste de resistencia; ataque = bonus no ataque. (O resto vem com o sistema de talentos.)
export const TALENTOS = {
  foco_arma:        { nome: 'Foco em Arma',      ataque: 1 },
  fortitude_maior:  { nome: 'Fortitude Maior',   salv: { fort: 2 } },
  reflexos_rapidos: { nome: 'Reflexos Rapidos',  salv: { ref: 2 } },
  vontade_ferro:    { nome: 'Vontade de Ferro',  salv: { von: 2 } },
};
export const PERICIAS_ESCOLHA = ['sobrevivencia', 'atletismo', 'furtividade', 'percepcao', 'oficio', 'ladinagem', 'diplomacia',
  'enganacao', 'investigacao', 'intuicao', 'cavalgar', 'arcanismo', 'jogatina', 'atuacao'];
export const PERICIAS_EXTRAS = 4;      // quantas pericias o humano escolhe (+1 em cada)

// Confere a escolha que o cliente mandou. So humano; talento da lista; 4 pericias diferentes da lista. Senao, null.
export function validarEscolhaHumana(raca, talento, pericias) {
  if (racaValida(raca) !== 'humano') return null;
  if (!Object.hasOwn(TALENTOS, talento)) return null;
  if (!Array.isArray(pericias)) return null;
  const unicas = [...new Set(pericias)];
  if (unicas.length !== PERICIAS_EXTRAS || !unicas.every(p => PERICIAS_ESCOLHA.includes(p))) return null;
  return { talento, pericias: unicas };
}

export function bonusExtraPericia(escolha, pericia) {
  return escolha && escolha.pericias.includes(pericia) ? 1 : 0;
}
export function bonusExtraAtaque(escolha) {
  return escolha ? ((TALENTOS[escolha.talento] || {}).ataque || 0) : 0;
}
export function bonusExtraSalvamento(escolha, tipo) {
  return escolha ? (((TALENTOS[escolha.talento] || {}).salv || {})[tipo] || 0) : 0;
}

export function reduzirDano(raca, tipo, dano) {
  const r = (RESISTENCIA_DANO[racaValida(raca)] || {})[tipo] || 0;
  if (!r || dano <= 0) return { dano, reduzido: 0 };
  const novo = Math.max(1, dano - r);
  return { dano: novo, reduzido: dano - novo };
}

// Teste de resistencia: d20 + atributo (fort = Constituicao, ref = Destreza, von = Sabedoria) + bonus racial.
//   efeito: 'veneno', 'medo', 'encantamento', 'ilusao', 'magia', 'sono', 'fogo' ou 'nenhum'.
//   1 natural sempre falha; 20 natural sempre passa. Halfling rerrola o 1 (Sortudo).
export function salvamento({ raca, atributos = {}, tipo = 'fort', dificuldade = 12, efeito = 'nenhum', extra = 0 }, rnd = Math.random) {
  const r = racaValida(raca);
  if (r && (IMUNIDADES[r] || []).includes(efeito)) {
    return { sucesso: true, imune: true, d20: null, total: null, bonus: 0, texto: `imune a ${efeito} (${RACAS[r].nome})` };
  }
  const attr = ATRIBUTO_DO_SALVAMENTO[tipo] || 'constituicao';
  const modAtr = Math.floor(((Number(atributos[attr]) || 10) - 10) / 2);
  const b = (r && BONUS_SALVAMENTO[r]) || {};
  const racial = (efeito && b[efeito] ? b[efeito] : 0) + (b.todos || 0) + extra;   // extra: talento (Fortitude Maior etc.)
  let d20 = dadoN(20, rnd);
  if (d20 === 1 && RACAS_COM_SORTE.includes(r)) d20 = dadoN(20, rnd);
  const total = d20 + modAtr + racial;
  const sucesso = d20 === 20 || (d20 !== 1 && total >= dificuldade);
  const sinal = (n) => (n >= 0 ? '+' : '') + n;
  const texto = `d20 ${d20} ${sinal(modAtr)}${racial ? ' ' + sinal(racial) + ' racial' : ''} = ${total} vs ${dificuldade}`;
  return { sucesso, imune: false, d20, total, bonus: modAtr + racial, texto };
}

// Sopro de dragao (draconato): cone de fogo a frente. Tempo real: recarga de 8 s em vez de "1 vez por descanso".
// Dano 2d6 (como o 3.5 no 1o nivel, 5d6 la, mas aqui o jogo e continuo), Reflexos pela metade. Dificuldade = 10 + metade do nivel + Con.
export const SOPRO = {
  raca: 'draconato',
  alcance: 4.0,          // metros
  meioAngulo: 0.5236,    // 30 graus para cada lado (cone de 60)
  recargaMs: 8000,
  dadosDano: 2, ladoDano: 6,
  tipoDano: 'fogo',
};

// Rolagem do sopro contra um alvo. nivel e Con do soprador entram na dificuldade; o alvo rola Reflexos com o bonus dele.
// Devolve { dano, sucesso, dificuldade, d20, total, texto }. Sucesso no salvamento = metade do dano.
// atributo = o atributo da raca que dita a dificuldade (Con no sopro, Car na magia infernal); magia = dados do efeito.
export function rolarSopro({ nivel = 1, con = 10, atributo = con, alvoReflexos = 0, escala = 2.5, magia = SOPRO }, rnd = Math.random) {
  const dificuldade = 10 + Math.floor(nivel / 2) + Math.floor((atributo - 10) / 2);
  let base = 0;
  for (let i = 0; i < magia.dadosDano; i++) base += dadoN(magia.ladoDano, rnd);
  const d20 = dadoN(20, rnd);
  const total = d20 + alvoReflexos;
  const sucesso = d20 === 20 || (d20 !== 1 && total >= dificuldade);
  const cheio = Math.max(1, Math.round(base * escala));
  const dano = sucesso ? Math.max(1, Math.floor(cheio / 2)) : cheio;
  const texto = `Reflexos d20 ${d20} ${alvoReflexos >= 0 ? '+' : ''}${alvoReflexos} = ${total} vs ${dificuldade}`;
  return { dano, sucesso, dificuldade, d20, total, texto };
}

// Repreensao infernal (tiferino): raio de fogo reto, na direcao em que ele aponta. Dificuldade pelo Carisma.
// Menos dano que o sopro de dragao, mas alcance de 8 m e recarga mais curta (6 s): o tiferino e o conjurador a distancia.
export const MAGIA_INFERNAL = {
  raca: 'tiferino',
  nome: 'Repreensão infernal',
  alcance: 8.0,          // metros
  largura: 0.8,          // meia largura do raio em metros
  recargaMs: 6000,
  dadosDano: 2, ladoDano: 6,
  tipoDano: 'fogo',
};

// O alvo esta no raio? (frente do conjurador = (sen rot, cos rot); lateral <= meia largura)
export function dentroDoRaio(de, alvo, alcance = MAGIA_INFERNAL.alcance, largura = MAGIA_INFERNAL.largura) {
  const dx = alvo.x - de.x, dz = alvo.z - de.z;
  const fx = Math.sin(de.rot), fz = Math.cos(de.rot);
  const ao = dx * fx + dz * fz;          // distancia ao longo do raio
  const lado = Math.abs(-dx * fz + dz * fx);
  return ao >= 0 && ao <= alcance && lado <= largura;
}

// O alvo esta dentro do cone? (x, z, rot do soprador; rot em radianos: frente = (sen rot, cos rot))
export function dentroDoCone(de, alvo, alcance = SOPRO.alcance, meioAngulo = SOPRO.meioAngulo) {
  const dx = alvo.x - de.x, dz = alvo.z - de.z;
  const dist = Math.hypot(dx, dz);
  if (dist > alcance) return false;
  if (dist < 0.05) return true;
  const fx = Math.sin(de.rot), fz = Math.cos(de.rot);
  const cos = (dx * fx + dz * fz) / dist;
  return Math.acos(Math.max(-1, Math.min(1, cos))) <= meioAngulo;
}

function dadoN(lados, rnd) {
  return 1 + Math.floor(rnd() * lados);
}
