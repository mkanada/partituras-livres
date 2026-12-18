// Passo 08: o nível de 1 a 100 de cada música, a partir do que ela exige
// (`dist/medidas.jsonl`, do passo 07) e da escada (`escada.json`, gerada do
// zywny-aprendizado por `lib/escada_zywny.dart`). Esta parte não conhece o
// zywny: só recebe números e mapas, o que deixa os testes rápidos.
//
// A regra (versão 1, `kRegraNivel`): o maior de dois pisos.
//
// 1. Piso dos recursos, por janela de 8 compassos: o maior nível em que um
//    recurso que a janela usa foi liberado (a tabela da escada). Recurso raro
//    não manda: se aparece em menos de [kLimiteRaro] dos compassos da peça,
//    vira observação ("só no compasso 12").
// 2. Piso da carga: a pontuação do `SightDifficulty` da janela, contra a curva
//    da escada (a mediana de cada nível, em ordem crescente). Os limites da mão
//    (abertura e polifonia) também são pisos, pela tabela da escada.
// 3. Por janela, o maior dos três. O nível da peça é o da janela no percentil
//    75 (a régua do passo), e nunca menos que os pisos da peça inteira: a
//    armadura, a fórmula e as figuras (que não têm compasso no medidor).
//
// O que sai por peça: `nivel`, `fase`, `motivo`, `confianca`, `trechos` (o
// nível de cada janela, para os níveis baixos), `pisos` e `observacoes`.
import 'dart:math';

/// A versão da regra. Entra em cada resultado, junto com a versão da escada.
const int kRegraNivel = 1;

/// Recurso que aparece em menos desta fração dos compassos é observação.
const double kLimiteRaro = 0.05;

/// Figura que aparece em menos desta fração das notas não manda no piso.
const double kLimiteFiguraRara = 0.05;

/// Acima desta diferença entre o piso dos recursos e o da carga, a confiança é
/// baixa (os dois pisos muito distantes).
const int kDistanciaPisos = 30;

/// O nível mais alto da escada.
const int kNivelMaximo = 100;

/// A fusa, em tiques (48 por semínima): a figura mais curta que a escada
/// mede como recurso, `thirtySecond`.
const int kTiquesDaFusa = 6;

/// Compassos por fase: a escada tem 5 fases de 20 níveis.
const int kNiveisPorFase = 20;

/// Textos em português dos recursos (`SightFeature`), para o `motivo`.
const Map<String, String> kRotulosRecursos = {
  'ledgerLines': 'linhas suplementares',
  'accidental': 'acidentes',
  'minorKey': 'tom menor',
  'tie': 'ligaduras de valor',
  'triplet': 'tercinas',
  'doubleNotes': 'notas duplas',
  'octaves': 'oitavas',
  'fourNoteChord': 'acordes de quatro notas',
  'twoVoicesOneHand': 'duas vozes numa pauta',
  'counterpoint': 'contraponto',
  'articulation': 'articulação',
  'dynamics': 'dinâmica',
  'pedal': 'pedal',
  'ornament': 'ornamentos',
  'grace': 'apojaturas',
  'clefChange': 'mudança de clave',
  'octaveShift': 'oitava na pauta',
  'thirtySecond': 'fusas',
  'twoAgainstThree': 'dois contra três',
  'threeAgainstFour': 'três contra quatro',
  'irregularTuplet': 'quiálteras',
  'handCrossing': 'mãos cruzadas',
  'fastLeap': 'saltos rápidos',
  'compoundMeter': 'compasso composto',
  'chromaticChord': 'acordes cromáticos',
  'modulation': 'modulação',
  'repeatedNote': 'notas repetidas',
  'tremolo': 'trêmolo',
  'wideArpeggio': 'arpejo largo',
  'cadenza': 'cadência livre',
};

/// Textos dos componentes da carga, para o `motivo` ("carga: …").
const Map<String, String> kRotulosCarga = {
  'notas_s': 'notas por segundo',
  'polifonia': 'notas ao mesmo tempo',
  'densidade': 'notas juntas',
  'abertura': 'abertura da mão',
  'salto': 'saltos',
  'acidentes': 'acidentes por compasso',
  'armadura': 'armadura',
  'linhas': 'linhas suplementares',
  'ritmos': 'figuras diferentes',
  'independencia': 'mãos independentes',
  'vozes': 'vozes numa pauta',
  'partes': 'vozes nas duas pautas',
};

/// Os códigos dos componentes da carga no `level_why` do índice (sem idioma).
const Map<String, String> kCodigosCarga = {
  'notas_s': 'speed',
  'polifonia': 'polyphony',
  'densidade': 'density',
  'abertura': 'span',
  'salto': 'leaps',
  'acidentes': 'accidentals',
  'armadura': 'key',
  'linhas': 'ledger',
  'ritmos': 'rhythms',
  'independencia': 'independence',
  'vozes': 'voices',
  'partes': 'parts',
};

/// Os pesos do `SightDifficulty.score` (zywny, `sightWeights`), por componente
/// das medidas. Ficam no `escada.json`; estes são só o padrão de teste.
const Map<String, double> kPesosPadrao = {
  'notas_s': 1.0,
  'polifonia': 0.5,
  'densidade': 2.0,
  'abertura': 0.15,
  'salto': 0.05,
  'acidentes': 0.4,
  'armadura': 0.25,
  'linhas': 0.3,
  'ritmos': 0.3,
  'independencia': 2.0,
  'vozes': 0.8,
  'partes': 1.2,
};

/// Uma janela de compassos inteiros: o que a janela mede.
class Janela {
  Janela({
    required this.de,
    required this.ate,
    required this.componentes,
    required this.pontos,
  });

  /// Primeiro e último compasso da janela (base 1, inclusive).
  final int de;
  final int ate;

  /// Os componentes do `SightDifficulty` (as chaves de `medidas.jsonl`).
  final Map<String, num> componentes;

  /// A pontuação da janela (`SightDifficulty.score`).
  final double pontos;

  int get abertura => componentes['abertura']?.round() ?? 0;
  int get polifonia => componentes['polifonia']?.round() ?? 0;
}

/// Uma peça (ou um exercício) do ponto de vista do nível.
class Peca {
  Peca({
    required this.compassos,
    required this.recursos,
    required this.figuras,
    required this.notas,
    required this.armaduras,
    required this.formulas,
    required this.andamentoEscrito,
    required this.janelas,
  });

  final int compassos;

  /// Recurso (`SightFeature.name`) → compassos (base 1) em que aparece.
  final Map<String, List<int>> recursos;

  /// Figura (em tiques de 48 por semínima, como a escada) → notas.
  final Map<int, int> figuras;

  /// Notas que soam (o denominador das figuras).
  final int notas;

  /// `|fifths|` de cada armadura que a peça usa.
  final List<int> armaduras;

  /// Fórmulas de compasso (`4/4`, `6/8`…).
  final List<String> formulas;

  /// `false` quando o andamento é o padrão (o Verovio usa 120): a velocidade não
  /// vale e a confiança é baixa.
  final bool andamentoEscrito;

  final List<Janela> janelas;

  /// Lê uma linha de `dist/medidas.jsonl` (o passo 07). Devolve `null` quando a
  /// linha é um erro de medida.
  static Peca? deMedidas(Map<String, Object?> linha) {
    if (linha['ok'] != true) return null;
    final compassos = linha['compassos'] as int;
    final figuras = <int, int>{};
    final figurasMedidas = linha['figuras'] as Map<String, Object?>;
    for (final e in figurasMedidas.entries) {
      final t = tiquesDaFigura(e.key);
      if (t == null) continue; // quiálteras: a feature `triplet` já conta
      figuras[t] = (figuras[t] ?? 0) + (e.value as int);
    }
    return Peca(
      compassos: compassos,
      recursos: {
        for (final e in (linha['recursos'] as Map<String, Object?>).entries)
          e.key: [for (final m in e.value as List) m as int],
      },
      figuras: figuras,
      notas: linha['notas'] as int,
      armaduras: [(linha['armadura'] as int).abs()],
      formulas: [for (final f in linha['formulas'] as List) f as String],
      andamentoEscrito: linha['andamento'] == 'escrito',
      janelas: [
        for (final j in linha['janelas'] as List)
          Janela(
            de: (j as Map)['de'] as int,
            ate: j['ate'] as int,
            componentes: {
              for (final c in (j['componentes'] as Map).entries)
                c.key as String: c.value as num,
            },
            pontos: (j['pontos'] as num).toDouble(),
          ),
      ],
    );
  }
}

/// Os tiques (48 por semínima) de uma figura do medidor (`"8."`, `"4.."`, `"16"`).
/// Quiálteras (`"8t"`) e formatos que não se leem devolvem `null`.
int? tiquesDaFigura(String chave) {
  final m = RegExp(r'^(\d+)(\.{0,2})$').firstMatch(chave);
  if (m == null) return null;
  final dur = int.parse(m.group(1)!);
  if (dur == 0 || 192 % dur != 0) return null;
  final pontos = m.group(2)!.length;
  final base = 192 ~/ dur;
  return base * ((1 << (pontos + 1)) - 1) ~/ (1 << pontos);
}

/// A escada, como o `escada.json` a grava: o nível em que cada recurso, figura,
/// armadura, fórmula ou limite da mão aparece, e a curva de carga.
class Escada {
  Escada({
    required this.versao,
    required this.recursos,
    required this.figuras,
    required this.armaduras,
    required this.formulas,
    required this.abertura,
    required this.polifonia,
    required this.carga,
    required this.pesos,
    this.limiteAbertura = true,
    this.limitePolifonia = true,
    this.saltoChave = 'salto',
  }) : assert(carga.length == kNivelMaximo);

  /// `escada <git>`, `regra <n>`, `amostra <n>`: o que vai em cada resultado.
  final Map<String, Object?> versao;

  /// `SightFeature.name` → nível em que é liberado.
  final Map<String, int> recursos;

  /// Figura (tiques) → nível.
  final Map<int, int> figuras;

  /// `|fifths|` → nível.
  final Map<int, int> armaduras;

  /// Fórmula de compasso → nível.
  final Map<String, int> formulas;

  /// Limite (semitons) → nível: a abertura até [abertura]`[k]` cabe no nível
  /// `abertura[k]`. Valores acima do maior limite não cabem em nenhum nível.
  final Map<int, int> abertura;
  final Map<int, int> polifonia;

  /// A pontuação típica de cada nível (índice 0 = nível 1), crescente.
  final List<double> carga;

  /// Os pesos da pontuação (a carga da janela e o `motivo`).
  final Map<String, double> pesos;

  /// Se a abertura e a polifonia da janela entram como piso (passo 09: a
  /// abertura medida conta notas seguradas, então a calibração pode desligar).
  final bool limiteAbertura;
  final bool limitePolifonia;

  /// O componente que vale como `salto` na carga: `salto` (o máximo da janela)
  /// ou um percentil (`salto_p90`, `salto_p75`, `salto_p50`), que o ornamento
  /// não infla (passo 09).
  final String saltoChave;

  /// O nível da janela pela carga: o menor nível cuja pontuação típica chega a
  /// [pontos]. Acima da escada inteira, é o último nível.
  int pisoCarga(double pontos) {
    for (var i = 0; i < kNivelMaximo; i++) {
      if (carga[i] >= pontos) return i + 1;
    }
    return kNivelMaximo;
  }

  /// O menor nível cujo limite cobre [valor], numa das tabelas de limite.
  int pisoLimite(Map<int, int> limites, int valor) {
    final chaves = limites.keys.toList()..sort();
    for (final k in chaves) {
      if (valor <= k) return limites[k]!;
    }
    return kNivelMaximo;
  }

  int pisoRecurso(String nome) => recursos[nome] ?? kNivelMaximo;

  /// O nível de uma figura (em tiques). Uma figura que a escada não usa herda o
  /// maior nível das figuras de até o dobro ou a metade do seu valor (a
  /// semicolcheia pontuada, 18, é como a semicolcheia e a colcheia pontuada). A
  /// fusa e as menores são o recurso `thirtySecond` (6 tiques ou menos). Sem
  /// vizinha nenhuma, é o topo.
  int pisoFigura(int tiques) {
    final nivel = figuras[tiques];
    if (nivel != null) return nivel;
    if (tiques <= kTiquesDaFusa) return pisoRecurso('thirtySecond');
    final vizinhas = [
      for (final e in figuras.entries)
        if (e.key * 2 >= tiques && e.key <= tiques * 2) e.value,
    ];
    return vizinhas.isEmpty ? kNivelMaximo : vizinhas.reduce(max);
  }

  int pisoArmadura(int fifths) => armaduras[fifths] ?? kNivelMaximo;

  /// O nível de uma fórmula de compasso. A que a escada não usa herda da
  /// família: 2/2 e 1/4 como 2/4; 3/8 e 3/2 como 3/4; 4/8, 4/2 e 8/4 como 4/4; 6/4
  /// e 9/8 como 6/8 (compostos); 12/16 como 12/8. As irregulares (5, 7, 10 e 11
  /// pulsos) valem a fórmula mais difícil da escada, a 12/8.
  int pisoFormula(String formula) {
    final direto = formulas[formula];
    if (direto != null) return direto;
    final base = switch (int.tryParse(formula.split('/').first)) {
      1 || 2 => '2/4',
      3 => '3/4',
      4 || 8 => '4/4',
      6 || 9 => '6/8',
      12 || 5 || 7 || 10 || 11 => '12/8',
      _ => null,
    };
    return base == null ? kNivelMaximo : formulas[base] ?? kNivelMaximo;
  }

  factory Escada.deJson(Map<String, Object?> j) {
    Map<int, int> inteiros(Object? m) => {
      for (final e in (m as Map).entries)
        int.parse(e.key as String): e.value as int,
    };
    return Escada(
      versao: Map<String, Object?>.from(j['versao'] as Map),
      recursos: {
        for (final e in (j['recursos'] as Map).entries)
          e.key as String: e.value as int,
      },
      figuras: inteiros(j['figuras']),
      armaduras: inteiros(j['armaduras']),
      formulas: {
        for (final e in (j['formulas'] as Map).entries)
          e.key as String: e.value as int,
      },
      abertura: inteiros(j['abertura']),
      polifonia: inteiros(j['polifonia']),
      carga: [for (final c in j['carga'] as List) (c as num).toDouble()],
      pesos: {
        for (final e in (j['pesos'] as Map).entries)
          e.key as String: (e.value as num).toDouble(),
      },
      limiteAbertura: ((j['limites'] as Map?)?['abertura'] as bool?) ?? true,
      limitePolifonia: ((j['limites'] as Map?)?['polifonia'] as bool?) ?? true,
      saltoChave: (j['salto'] as String?) ?? 'salto',
    );
  }
}

/// O resultado de nivelar uma peça.
class Nivelamento {
  Nivelamento({
    required this.nivel,
    required this.motivo,
    this.codigos = const [],
    required this.confianca,
    required this.pisos,
    required this.trechos,
    required this.observacoes,
    required this.constantes,
  });

  final int nivel;
  final String motivo;

  /// O motivo em códigos, sem idioma (o app traduz, D8): o nome do recurso
  /// (`triplet`), `key:N`, `meter:6/8`, `figure:<tiques>`, `span:N`, `chord:N`,
  /// `load:<componente>` ou `none`. Na mesma ordem do [motivo].
  final List<String> codigos;

  /// `alta` ou `baixa`.
  final String confianca;

  /// Pisos da peça: `recursos` e `carga` (percentil 75 das janelas) e
  /// `constantes` (armadura, fórmula e figuras da peça inteira).
  final Map<String, int> pisos;

  /// Para cada janela, `[de, ate, nivel]`.
  final List<List<int>> trechos;

  /// Recursos raros: `{recurso, nivel, compassos}`.
  final List<Map<String, Object?>> observacoes;
  final int constantes;

  int get fase => faseDoNivel(nivel);

  Map<String, Object?> toJson() => {
    'nivel': nivel,
    'fase': fase,
    'motivo': motivo,
    'codigos': codigos,
    'confianca': confianca,
    'pisos': pisos,
    'trechos': trechos,
    'observacoes': observacoes,
  };
}

/// A fase (1 a 5) de um nível: 20 níveis por fase.
int faseDoNivel(int nivel) => (nivel - 1) ~/ kNiveisPorFase + 1;

/// Nivela uma peça pela regra [kRegraNivel].
Nivelamento nivelarPeca(Peca peca, Escada escada) {
  if (peca.janelas.isEmpty) {
    throw ArgumentError('A peça não tem janelas.');
  }

  // Recursos: os raros viram observação; os outros entram no piso das janelas.
  final contaveis = <String, List<int>>{};
  final observacoes = <Map<String, Object?>>[];
  for (final e in peca.recursos.entries) {
    final fracao = e.value.toSet().length / peca.compassos;
    if (fracao < kLimiteRaro) {
      observacoes.add({
        'recurso': e.key,
        'nivel': escada.pisoRecurso(e.key),
        'compassos': e.value,
      });
    } else {
      contaveis[e.key] = e.value;
    }
  }

  // Constantes da peça inteira.
  final constantes = <int>[
    for (final a in peca.armaduras) escada.pisoArmadura(a),
    for (final f in peca.formulas) escada.pisoFormula(f),
    for (final e in peca.figuras.entries)
      if (e.value / peca.notas >= kLimiteFiguraRara) escada.pisoFigura(e.key),
  ];
  final pisoConstantes = constantes.fold(1, max);

  // Janelas: o maior dos pisos de recursos, carga e limites da mão.
  final recursosJ = <int>[];
  final cargaJ = <int>[];
  final limitesJ = <int>[];
  final nivelJ = <int>[];
  final trechos = <List<int>>[];
  for (final j in peca.janelas) {
    var rec = 1;
    for (final e in contaveis.entries) {
      if (!e.value.any((m) => m >= j.de && m <= j.ate)) continue;
      rec = max(rec, escada.pisoRecurso(e.key));
    }
    final carga = escada.pisoCarga(
      _pontosDaJanela(j, escada, peca.andamentoEscrito),
    );
    final limites = max(
      escada.limiteAbertura
          ? escada.pisoLimite(escada.abertura, j.abertura)
          : 1,
      escada.limitePolifonia
          ? escada.pisoLimite(escada.polifonia, j.polifonia)
          : 1,
    );
    final nv = [rec, carga, limites].reduce(max);
    recursosJ.add(rec);
    cargaJ.add(carga);
    limitesJ.add(limites);
    nivelJ.add(nv);
    trechos.add([j.de, j.ate, nv]);
  }

  final p75Nivel = _percentil75(nivelJ);
  final nivel = max(p75Nivel, pisoConstantes);
  final pisoRecursos = max(_percentil75(recursosJ), pisoConstantes);
  final pisoCarga = _percentil75(cargaJ);

  // O motivo: a janela cujo nível é o da peça (a de maior nível, se nenhuma
  // chega exatamente), e o que a puxa para cima.
  var w = 0;
  for (var i = 0; i < nivelJ.length; i++) {
    if (nivelJ[i] == nivel) {
      w = i;
      break;
    }
    if (nivelJ[i] > nivelJ[w]) w = i;
  }
  final janela = peca.janelas[w];
  final partes = <String>[];
  final codigos = <String>[];
  if (pisoConstantes >= nivel && pisoConstantes > 1) {
    for (final (rotulo, codigo) in _constantesDoMotivo(peca, escada)) {
      partes.add(rotulo);
      codigos.add(codigo);
    }
  }
  if (recursosJ[w] >= nivel && recursosJ[w] > 1) {
    final doNivel = [
      for (final e in contaveis.entries)
        if (escada.pisoRecurso(e.key) == recursosJ[w] &&
            e.value.any((m) => m >= janela.de && m <= janela.ate))
          e.key,
    ]..sort();
    for (final r in doNivel.take(3)) {
      partes.add(kRotulosRecursos[r] ?? r);
      codigos.add(r);
    }
  }
  if (limitesJ[w] >= nivel && limitesJ[w] > 1) {
    final (rotulo, codigo) = _limiteDoMotivo(janela, escada);
    partes.add(rotulo);
    codigos.add(codigo);
  }
  final dominante = _chaveDominante(
    janela,
    escada,
    escrito: peca.andamentoEscrito,
  );
  if (cargaJ[w] >= nivel && cargaJ[w] > 1) {
    partes.add('carga: ${kRotulosCarga[dominante] ?? dominante}');
    codigos.add('load:${kCodigosCarga[dominante] ?? dominante}');
  }
  // Nível acima de 1 sem nenhum dos pisos da janela ganhar: é o componente
  // de carga que mais pesa, para o motivo nunca ficar vazio.
  if (partes.isEmpty) {
    if (nivel == 1) {
      partes.add('sem recurso novo');
      codigos.add('none');
    } else {
      partes.add('carga: ${kRotulosCarga[dominante] ?? dominante}');
      codigos.add('load:${kCodigosCarga[dominante] ?? dominante}');
    }
  }
  final motivo = partes.take(3).join('; ');

  final confianca =
      !peca.andamentoEscrito ||
          (pisoRecursos - pisoCarga).abs() > kDistanciaPisos
      ? 'baixa'
      : 'alta';

  return Nivelamento(
    nivel: nivel,
    motivo: motivo,
    codigos: codigos.take(3).toList(),
    confianca: confianca,
    pisos: {
      'recursos': pisoRecursos,
      'carga': pisoCarga,
      'constantes': pisoConstantes,
    },
    trechos: trechos,
    observacoes: observacoes,
    constantes: pisoConstantes,
  );
}

/// A pontuação da janela. Sem andamento escrito o medidor usa o padrão do
/// Verovio (120), então a velocidade não vale: as notas por segundo e o salto
/// saem da soma, e o nível sai do resto (o passo 07 pede esse tratamento à
/// parte). A confiança dessas peças é sempre baixa.
double _pontosDaJanela(Janela j, Escada e, bool escrito) => pontosDosComponentes(
  j.componentes,
  e.pesos,
  escrito: escrito,
  saltoChave: e.saltoChave,
);

/// A pontuação a partir dos componentes e dos pesos da escada (os do zywny ou os
/// calibrados no passo 09). Sem andamento escrito, sem velocidade nem salto.
double pontosDosComponentes(
  Map<String, num> componentes,
  Map<String, double> pesos, {
  bool escrito = true,
  String saltoChave = 'salto',
}) {
  final termos = _termosDaPontuacao(componentes, pesos, saltoChave);
  if (!escrito) {
    termos['notas_s'] = 0;
    termos['salto'] = 0;
  }
  return termos.values.fold(0.0, (a, b) => a + b);
}

/// O limite da mão que puxa a janela para cima: a abertura ou a polifonia que
/// a escada só libera mais tarde. Rótulo e código.
(String, String) _limiteDoMotivo(Janela j, Escada e) {
  final abertura = e.limiteAbertura ? e.pisoLimite(e.abertura, j.abertura) : 1;
  final polifonia = e.limitePolifonia ? e.pisoLimite(e.polifonia, j.polifonia) : 1;
  return abertura >= polifonia
      ? ('abertura de ${j.abertura} semitons', 'span:${j.abertura}')
      : ('${j.polifonia} notas numa mão ao mesmo tempo', 'chord:${j.polifonia}');
}

/// As constantes da peça que chegam ao nível dela: rótulo e código.
List<(String, String)> _constantesDoMotivo(Peca peca, Escada escada) {
  final saida = <(String, String)>[];
  for (final a in peca.armaduras) {
    if (escada.pisoArmadura(a) > 1) {
      saida.add((
        'armadura de $a ${a == 1 ? 'alteração' : 'alterações'}',
        'key:$a',
      ));
    }
  }
  for (final f in peca.formulas) {
    if (escada.pisoFormula(f) > 1) saida.add(('compasso $f', 'meter:$f'));
  }
  final figuras = [
    for (final e in peca.figuras.entries)
      if (e.value / peca.notas >= kLimiteFiguraRara &&
          escada.pisoFigura(e.key) > 1)
        e.key,
  ]..sort();
  for (final t in figuras.take(2)) {
    saida.add((_nomeDaFigura(t), 'figure:$t'));
  }
  return saida;
}

String _nomeDaFigura(int tiques) => switch (tiques) {
  6 => 'fusa',
  12 => 'semicolcheia',
  24 => 'colcheia',
  36 => 'colcheia pontuada',
  48 => 'semínima',
  72 => 'semínima pontuada',
  96 => 'mínima',
  144 => 'mínima pontuada',
  192 => 'semibreve',
  _ => 'figura de $tiques tiques',
};

/// O componente que mais pesa na pontuação da janela (o termo do
/// `SightDifficulty.score` de maior valor): a chave das medidas (`notas_s`…).
String _chaveDominante(
  Janela j,
  Escada e, {
  bool escrito = true,
}) {
  final termos = _termosDaPontuacao(j.componentes, e.pesos, e.saltoChave);
  if (!escrito) {
    termos.remove('notas_s');
    termos.remove('salto');
  }
  var melhor = termos.keys.first;
  for (final k in termos.keys) {
    if (termos[k]! > termos[melhor]!) melhor = k;
  }
  return melhor;
}

/// Cada termo da soma do `SightDifficulty.score`, com os mesmos cortes dele:
/// a densidade conta a partir de 2,5, as vozes e as partes a partir de uma e de
/// duas.
Map<String, double> _termosDaPontuacao(
  Map<String, num> c,
  Map<String, double> pesos, [
  String saltoChave = 'salto',
]) {
  double p(String k) => pesos[k] ?? 0;
  double v(String k) => (c[k] ?? 0).toDouble();
  return {
    'notas_s': v('notas_s') * p('notas_s'),
    'polifonia': v('polifonia') * p('polifonia'),
    'densidade': max(0.0, v('densidade') - 2.5) * p('densidade'),
    'abertura': v('abertura') * p('abertura'),
    'salto': v(saltoChave) * p('salto'),
    'acidentes': v('acidentes') * p('acidentes'),
    'armadura': v('armadura') * p('armadura'),
    'linhas': v('linhas') * p('linhas'),
    'ritmos': v('ritmos') * p('ritmos'),
    'independencia': v('independencia') * p('independencia'),
    'vozes': max(0.0, v('vozes') - 1) * p('vozes'),
    'partes': max(0.0, v('partes') - 2) * p('partes'),
  };
}

/// O percentil 75 pelo método do posto mais próximo: um valor que existe na
/// lista (a janela, e não uma média entre duas).
int _percentil75(List<int> valores) {
  final ordenados = [...valores]..sort();
  final posto = (0.75 * ordenados.length).ceil() - 1;
  return ordenados[max(0, posto)];
}
