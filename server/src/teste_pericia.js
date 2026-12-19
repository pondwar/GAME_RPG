// teste_pericia.js - Teste de pericia do Suritto (fatia 2): d20 + bonus da pericia + modificador do atributo,
// contra a dificuldade. Decidido pelo usuario em 2026-12-19: o teste SOMA o bonus da pericia.
//
// Decidido pelo usuario em 2026-12-19: o bonus da pericia e a trilha de EXP do js/skills.js (de +0 a +15).
// O nivel de 1 a 99 nao entra na rolagem (fica como marca de longo prazo).
//   bonus da pericia = de +0 a +15 para jogador (sobe com EXP, ver progressao.js). Monstro: sem teto.
//   modificador do atributo = (valor - 10) / 2, arredondado para baixo (3 = -4; 18 = +4). Atributo vai de 3 a 18.
//   20 natural = sucesso automatico (critico). 1 natural = falha automatica. O efeito ruim do 1 ainda nao existe.
//
// Ex.: porta trancada, dificuldade 15. Pericia com bonus +4 e Forca 14 (+2): precisa de d20 >= 9.
import { dadoN } from './combate_treino.js';

export const ATRIBUTOS = ['forca', 'destreza', 'constituicao', 'inteligencia', 'sabedoria', 'carisma'];

const limite = (v, min, max) => Math.min(max, Math.max(min, Math.floor(v)));

// Jogador: bonus de pericia de 0 a 15 e atributo de 3 a 18.
// Monstro (NPC de combate, monstro: true): sem teto. Pode passar de 15 e de 18 (dungeons, boss final).
const faixa = (v, min, max, monstro) => (monstro ? Math.max(min, Math.floor(v)) : limite(v, min, max));

export function bonusPericia(bonus, monstro = false) {
  return faixa(bonus, 0, 15, monstro);
}

export function modificadorAtributo(valor, monstro = false) {
  return Math.floor((faixa(valor, 3, 18, monstro) - 10) / 2);
}

// Bonus raciais em pericias e o Sortudo do halfling vem de regras_raciais.js (fonte unica do servidor).
import { bonusPericia as bonusRacialPericia, RACAS_COM_SORTE } from './regras_raciais.js';

// Rolagem do teste. rnd() devolve um numero entre 0 e 1 (injetavel nos testes).
// raca (opcional): traz o bonus racial da pericia e o Sortudo do halfling.
export function rolarTeste({ bonus: bonusDaPericia, valor, dificuldade, monstro = false, pericia = null, raca = null, extra = 0 }, rnd = Math.random) {
  const bonusRacial = bonusRacialPericia(raca, pericia) + extra;   // extra: pericias escolhidas pelo humano
  let d20 = dadoN(20, rnd);
  if (d20 === 1 && RACAS_COM_SORTE.includes(raca)) d20 = dadoN(20, rnd);
  const bonus = bonusPericia(bonusDaPericia, monstro) + modificadorAtributo(valor, monstro) + bonusRacial;
  const total = d20 + bonus;
  const critico = d20 === 20;
  const falhaCritica = d20 === 1;
  const sucesso = critico || (!falhaCritica && total >= dificuldade);
  const sinal = (n) => (n >= 0 ? '+' : '') + n;
  const texto = `d20 ${d20} ${sinal(bonus)} = ${total} vs ${dificuldade}`;
  return { sucesso, critico, falhaCritica, d20, bonus, total, dificuldade, texto };
}
