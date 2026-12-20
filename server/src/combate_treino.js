// combate_treino.js - Regra de combate do servidor (fatia 1): rolagem do ataque e do dano pela ficha D&D.
// Fonte: js/combate.js (rolar) e SRD 5.1. O servidor decide; o navegador/Godot so mostra o resultado.
//
//   Ataque:  d20 + Forca + proficiencia contra a CA do alvo. 20 natural = critico (dados de dano em dobro).
//            1 natural sempre erra. Sem proficiencia: -5 (Tormenta20), aqui nao se aplica (a ficha de teste sabe a arma).
//   Dano:    dados da arma + Forca, vezes ESCALA (js/combate.js usa 2,5 para o jogador).
//
// Ficha de teste (ate existir login e banco): humano guerreiro, Forca 15 (+2), proficiente com espada longa (1d8).

export const ESCALA_DANO = 2.5;
export const ALCANCE_M = 2.1;          // distancia centro a centro: ponta da espada no 3D chega a 1,8 m do corpo (medido nos golpes) + raio do boneco 0,3
export const ATRASO_IMPACTO_MS = 250;  // o dano entra quando a lamina chega, nao no clique
export const COOLDOWN_MS = 1000;       // espada: 1,1 s entre golpes (js/combate.js FICHA.sword), com folga de rede
export const TEMPO_RESPAWN_MS = 5000;

export const FICHA_TESTE = {
  nome: 'Espada longa',
  forca: 2,           // modificador de Forca (15)
  proficiencia: 2,    // bonus de proficiencia (nivel 1)
  dado: 8,            // 1d8
};

// tipo: o tipo de criatura do alvo (para os bonus raciais de ataque). Boneco de treino = goblinoide (placeholder).
// Fica 2 m a leste da vila inicial de Ares (Elmford), onde o jogador nasce no Godot.
export const TREINO_INICIAL = { x: 3979.0, z: -17.7, ca: 12, pvMax: 30, tipo: 'goblinoide' };

export function dadoN(lados, rnd) {
  return 1 + Math.floor(rnd() * lados);
}

// Rolagem de ataque. rnd() devolve um numero entre 0 e 1 (injetavel nos testes).
// ficha.racial: bonus racial no ataque (regras_raciais.js: Pequeno +1). ficha.sorte: halfling rerrola o 1 natural.
export function rolarAtaque(ficha, ca, rnd = Math.random) {
  let d20 = dadoN(20, rnd);
  if (d20 === 1 && ficha.sorte) d20 = dadoN(20, rnd);
  const racial = ficha.racial || 0;
  const total = d20 + ficha.forca + ficha.proficiencia + racial;
  const critico = d20 === 20;
  const acertou = critico || (d20 !== 1 && total >= ca);
  let dano = 0;
  if (acertou) {
    const base = dadoN(ficha.dado, rnd) + (critico ? dadoN(ficha.dado, rnd) : 0);
    dano = Math.max(1, Math.round((base + ficha.forca) * ESCALA_DANO));
  }
  const sinal = (n) => (n >= 0 ? '+' : '') + n;
  const texto = `d20 ${d20} ${sinal(ficha.forca)} ${sinal(ficha.proficiencia)}${racial ? ' ' + sinal(racial) + ' racial' : ''} = ${total} vs CA ${ca}`;
  return { acertou, critico, d20, total, dano, texto };
}

// Estado do boneco de treino (um por servidor, por enquanto).
export function criarTreino() {
  return { x: TREINO_INICIAL.x, z: TREINO_INICIAL.z, ca: TREINO_INICIAL.ca, tipo: TREINO_INICIAL.tipo, pvMax: TREINO_INICIAL.pvMax, pv: TREINO_INICIAL.pvMax, morreuEm: 0 };
}

export function treinoParaEnvio(t) {
  return { x: t.x, z: t.z, ca: t.ca, tipo: t.tipo, pv: t.pv, pvMax: t.pvMax, morto: t.pv <= 0 };
}

// Aplica o dano e devolve se o boneco caiu agora.
export function aplicarDano(t, dano, agora) {
  if (t.pv <= 0) return false;
  t.pv = Math.max(0, t.pv - dano);
  if (t.pv === 0) { t.morreuEm = agora; return true; }
  return false;
}

// Renasce depois de TEMPO_RESPAWN_MS. Devolve true se renasceu agora.
export function renascer(t, agora) {
  if (t.pv > 0 || agora - t.morreuEm < TEMPO_RESPAWN_MS) return false;
  t.pv = t.pvMax;
  return true;
}

export function distancia(ax, az, bx, bz) {
  return Math.hypot(ax - bx, az - bz);
}
