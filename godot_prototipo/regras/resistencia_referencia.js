// resistencia.js - Testes de resistencia (salvamento) e resistencia a dano, com os bonus raciais.
// Base: D&D 3.5 SRD (Player's Handbook, capitulo de racas). Quando a regra da 3.5 nao cabe no jogo, o
// traco do draconato e do tiferino (nossos, do Suritto) entra como reducao fixa de dano.
//
// Como funciona:
//   salvamento(player, 'fort' | 'ref' | 'von', dificuldade, efeito)
//     d20 + modificador do atributo (fort = Constituicao, ref = Destreza, von = Sabedoria) + bonus racial do efeito
//     efeito: 'veneno', 'medo', 'encantamento', 'ilusao', 'magia', 'sono', 'fogo', ou 'nenhum'
//     1 natural sempre falha; 20 natural sempre passa.
//   reduzirDano(player, 'fogo', dano): aplica a resistencia da raca (draconato e tiferino).
//
// Carregado no index.html depois de ruleset.js. Fica em window.SurittoResist.
(function () {
  const TIPOS = { fort: 'constituicao', ref: 'destreza', von: 'sabedoria' };

  // Bonus racial em testes de resistencia (3.5 SRD). 'todos' vale para qualquer efeito.
  // anao: +2 contra veneno e magia (3.5: "+2 vs spells and spell-like effects")
  // elfo e meio-elfo: +2 contra encantamento (3.5), e imunidade a sono magico
  // gnomo: +2 contra ilusoes (3.5)
  // halfling: +1 em todo teste (3.5) e +2 extra contra medo (morale)
  const BONUS = {
    anao: { veneno: 2, magia: 2 },
    elfo: { encantamento: 2 },
    meio_elfo: { encantamento: 2 },
    gnomo: { ilusao: 2 },
    halfling: { todos: 1, medo: 2 }
  };
  const IMUNE = { elfo: ['sono'], meio_elfo: ['sono'] };

  // Resistencia a dano por tipo (valor fixo subtraido do dano, minimo 1). Nossos, nao da 3.5.
  const RESISTE = { draconato: { fogo: 2 }, tiferino: { fogo: 2 } };

  const mod = (v) => Math.floor(((v || 10) - 10) / 2);
  const dado20 = (rnd) => 1 + Math.floor((rnd ? rnd() : Math.random()) * 20);

  // Bonus racial para um efeito. Devolve { bonus, motivo, imune }.
  function bonusRacial(raca, efeito) {
    const imune = (IMUNE[raca] || []).includes(efeito);
    const b = BONUS[raca] || {};
    const bonus = (efeito && b[efeito] ? b[efeito] : 0) + (b.todos || 0);
    return { bonus, imune };
  }

  // Teste de resistencia. rnd (opcional) devolve 0..1, para testar.
  function salvamento(player, tipo, dificuldade, efeito = 'nenhum', rnd) {
    const raca = player && player.race;
    const attr = TIPOS[tipo] || 'constituicao';
    const { bonus: racial, imune } = bonusRacial(raca, efeito);
    if (imune) return { sucesso: true, imune: true, d20: null, total: null, bonus: 0, texto: `imune a ${efeito} (${raca})` };
    const attrs = (player && player.attributes) || {};
    const modAtr = mod(attrs[attr]);
    const d20 = dado20(rnd);
    const total = d20 + modAtr + racial;
    const sucesso = d20 === 20 || (d20 !== 1 && total >= dificuldade);
    const sinal = (n) => (n >= 0 ? '+' : '') + n;
    const texto = `d20 ${d20} ${sinal(modAtr)}${racial ? ' ' + sinal(racial) + ' racial' : ''} = ${total} vs ${dificuldade}`;
    return { sucesso, imune: false, d20, total, bonus: modAtr + racial, texto };
  }

  // Reduz o dano pela resistencia racial ao tipo. Devolve { dano, reduzido }.
  function reduzirDano(player, tipo, dano) {
    const r = (RESISTE[player && player.race] || {})[tipo] || 0;
    if (!r || dano <= 0) return { dano, reduzido: 0 };
    const novo = Math.max(1, dano - r);
    return { dano: novo, reduzido: dano - novo };
  }

  window.SurittoResist = { BONUS, IMUNE, RESISTE, TIPOS, bonusRacial, salvamento, reduzirDano, mod };
})();
