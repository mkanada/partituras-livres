// Passo 07: o que cada música de piano exige, medido sobre a `MusicPiece` que o
// Verovio dá (`readMusic`, do medidor do zywny-aprendizado). Nada aqui lê o XML.
//
// Para cada janela de [kJanelaCompassos] compassos sai o que o `SightDifficulty`
// pede (os 12 componentes), e a pontuação dele, com os pesos do próprio
// `sightWeights`. Para a música inteira sai o que ela usa: os recursos
// (`SightFeature`, nos casos que a `MusicPiece` deixa medir), as figuras, a
// armadura, as fórmulas e a extensão de cada mão.
//
// O que a `MusicPiece` não traz e por isso não é medido: dinâmica, pedal,
// articulação, clave no meio da peça, tom menor, cruzamento de mãos, arpejo
// largo, salto rápido e as quiálteras de duas mãos (2 contra 3). Ficam de fora
// da lista de recursos; não são zero.
//
// Decisões:
// - a janela é de compassos inteiros, sem sobrepor: os compassos 1 a 8, 9 a 16…
//   A última pode ser curta. Os máximos da peça inteira não servem (um compasso
//   raro dominaria uma peça longa), por isso cada janela tem os seus;
// - os segundos de uma janela saem do andamento de [medirPeca] (`bpm`). Sem
//   andamento escrito, o `bpm` é o padrão do Verovio (120) e o `andamento` diz
//   `padrao`: a velocidade (`notas_s` e os saltos) não vale ali;
// - a armadura é a da peça inteira (a da primeira nota). Trocas de armadura
//   contam em `trocas_armadura`, mas os acidentes são medidos com a armadura
//   inicial;
// - a altura da nota é o MIDI do `MusicNote` (dó4 = 60); a posição na pauta, o
//   grau diatônico, com a pauta 1 em sol e a 2 em fá (as claves que o filtro do
//   passo 06 deixa passar).
import 'package:zywny_aprendizado/course/score/key_signature.dart';
import 'package:zywny_aprendizado/music_reading/music_piece.dart';
import 'package:zywny_aprendizado/sight_reading/sight_difficulty.dart';

/// Compassos por janela (o passo 07).
const int kJanelaCompassos = 8;

/// O andamento que o Verovio usa quando a partitura não escreve um.
const double kAndamentoPadrao = 120;

/// Tiques por semínima no `SightDifficulty` (`sightTicksPerQuarter`). A chave de
/// uma figura é o comprimento em 48avos, o que separa também as quiálteras.
const int _avosPorSeminima = 48;

/// Letras dos passos (0 = dó … 6 = si), como o `KeySignature.alterOf` espera.
const List<String> _letras = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];

/// Graus diatônicos das linhas extremas de cada pauta (dó4 = 28): a pauta 1 é de
/// sol (linhas de mi4 a fá5), a 2 é de fá (linhas de sol2 a lá3).
const Map<int, (int, int)> _linhasDaPauta = {1: (30, 38), 2: (18, 26)};

/// Linhas suplementares que uma nota pede, pelo grau diatônico [grau] na pauta
/// [pauta]: 0 dentro da pauta e na primeira linha suplementar vizinha.
int linhasSuplementares(int grau, int pauta) {
  final (inferior, superior) = _linhasDaPauta[pauta] ?? (30, 38);
  if (grau < inferior) return (inferior - grau) ~/ 2;
  if (grau > superior) return (grau - superior) ~/ 2;
  return 0;
}

/// A alteração que a armadura põe no passo [passo] (0 = dó … 6 = si).
int _alteracaoDaArmadura(int fifths, int passo) =>
    KeySignature(fifths).alterOf(_letras[passo]);

/// A nota ataca: tem som e não é continuação de ligadura nem apojatura.
bool _ataca(MusicNote n) => n.attack && n.midi != null;

/// Um instante de uma pauta: o começo de notas, com a altura mais baixa e a mais
/// alta de quem começa ali.
typedef _Instante = ({double onset, int low, int high, int medida});

/// Mede uma música. [bpm] é o andamento usado para os segundos; [escrito] diz se
/// ele veio da partitura. Devolve um mapa pronto para o JSON.
Map<String, Object?> medirPeca(
  MusicPiece peca, {
  required double bpm,
  required bool escrito,
}) {
  final compassos = peca.measures;
  final n = compassos.length;
  final armadura = peca.keyFifths.abs();
  final notas = peca.notes;
  final ataques = [for (final x in notas) if (_ataca(x)) x];

  double segundosDe(double semibreves) => semibreves * 60 / bpm;

  // Instantes de ataque por pauta, em ordem, com os extremos e o compasso.
  final instantesDaPauta = <int, List<_Instante>>{};
  for (final pauta in [1, 2]) {
    final porTempo = <double, List<MusicNote>>{};
    for (final x in ataques) {
      if (x.staff == pauta) (porTempo[x.onset] ??= []).add(x);
    }
    final tempos = porTempo.keys.toList()..sort();
    instantesDaPauta[pauta] = [
      for (final t in tempos)
        (
          onset: t,
          low: porTempo[t]!.map((x) => x.midi!).reduce((a, b) => a < b ? a : b),
          high: porTempo[t]!.map((x) => x.midi!).reduce((a, b) => a > b ? a : b),
          medida: porTempo[t]!.first.measure,
        ),
    ];
  }

  // Notas que soam (para polifonia e abertura), por pauta.
  final soantes = <int, List<MusicNote>>{
    1: [for (final x in notas) if (!x.rest && !x.grace && x.midi != null && x.staff == 1) x],
    2: [for (final x in notas) if (!x.rest && !x.grace && x.midi != null && x.staff == 2) x],
  };

  final janelas = <Map<String, Object?>>[];
  var maxPontos = 0.0;
  for (var ini = 0; ini < n; ini += kJanelaCompassos) {
    final fim = (ini + kJanelaCompassos) < n ? ini + kJanelaCompassos : n;
    final dentro = (int m) => m >= ini && m < fim;
    final seg = segundosDe(
      [for (var m = ini; m < fim; m++) compassos[m].length].fold(0.0, (a, b) => a + b),
    );
    final atq = [for (final x in ataques) if (dentro(x.measure)) x];

    // Começos por segundo: uma nota por (pauta, voz, instante), as duas mãos.
    final comecos = {for (final x in atq) (x.staff, x.layer, x.onset)};
    final notasPorSegundo = seg == 0 ? 0.0 : comecos.length / seg;

    // Densidade: quantas notas começam juntas, em média, por instante.
    final instantes = {for (final x in atq) x.onset};
    final densidade = instantes.isEmpty ? 1.0 : atq.length / instantes.length;

    // Polifonia e abertura: as notas que soam numa pauta em cada ataque.
    var polifonia = 0;
    var abertura = 0;
    final vistos = <(int, double)>{};
    for (final x in atq) {
      if (!vistos.add((x.staff, x.onset))) continue;
      final soando = [
        for (final y in soantes[x.staff]!)
          if (y.onset <= x.onset && y.end > x.onset) y.midi!,
      ];
      if (soando.length > polifonia) polifonia = soando.length;
      if (soando.isNotEmpty) {
        final span = soando.reduce((a, b) => a > b ? a : b) -
            soando.reduce((a, b) => a < b ? a : b);
        if (span > abertura) abertura = span;
      }
    }

    // Salto: entre dois instantes seguidos de uma pauta, o maior deslocamento
    // dos extremos, por segundo. Conta no compasso do segundo instante.
    var salto = 0.0;
    final taxas = <double>[];
    for (final pauta in [1, 2]) {
      final lista = instantesDaPauta[pauta]!;
      for (var i = 1; i < lista.length; i++) {
        final b = lista[i];
        if (!dentro(b.medida)) continue;
        final a = lista[i - 1];
        final semitons = [(a.low - b.low).abs(), (a.high - b.high).abs()]
            .reduce((x, y) => x > y ? x : y);
        final dt = segundosDe(b.onset - a.onset);
        if (dt > 0) taxas.add(semitons / dt);
        if (dt > 0 && semitons / dt > salto) salto = semitons / dt;
      }
    }

    // Acidentes escritos (alteração que soa diferente da armadura) por compasso.
    final acidentes = atq
        .where((x) => x.alter != _alteracaoDaArmadura(peca.keyFifths, x.step!))
        .length;

    var linhas = 0;
    for (final x in atq) {
      final l = linhasSuplementares(x.diatonic!, x.staff);
      if (l > linhas) linhas = l;
    }

    final ritmos = {
      for (final x in notas)
        if (dentro(x.measure) && !x.rest && !x.grace) (x.length * _avosPorSeminima).round(),
    };

    // Independência: fração dos começos de uma pauta que não coincidem com os da
    // outra.
    final direita = {for (final x in atq) if (x.staff == 1) x.onset};
    final esquerda = {for (final x in atq) if (x.staff == 2) x.onset};
    final independencia = direita.isEmpty || esquerda.isEmpty
        ? 0.0
        : (direita.difference(esquerda).length + esquerda.difference(direita).length) /
            (direita.length + esquerda.length);

    // Vozes: a maior quantidade de vozes com ataques numa pauta; partes: as vozes
    // com notas, somadas as duas pautas.
    var vozes = 1;
    var partes = 0;
    for (final pauta in [1, 2]) {
      final comAtaque = {for (final x in atq) if (x.staff == pauta) x.layer}.length;
      if (comAtaque > vozes) vozes = comAtaque;
      partes += {for (final x in notas) if (dentro(x.measure) && x.staff == pauta && !x.rest && !x.grace) x.layer}.length;
    }

    final tamanho = fim - ini;
    final componentes = SightDifficulty(
      notesPerSecond: notasPorSegundo,
      maxPolyphony: polifonia,
      density: densidade,
      maxSpan: abertura,
      leapRate: salto,
      accidentalsPerBar: acidentes / tamanho,
      keyAccidentals: armadura,
      maxLedgerLines: linhas,
      rhythmKinds: ritmos.length,
      independence: independencia,
      voices: vozes,
      parts: partes,
    );
    final pontos = componentes.score;
    if (pontos > maxPontos) maxPontos = pontos;
    janelas.add({
      'de': ini + 1,
      'ate': fim,
      'componentes': {
        'notas_s': _r(componentes.notesPerSecond),
        'polifonia': componentes.maxPolyphony,
        'densidade': _r(componentes.density),
        'abertura': componentes.maxSpan,
        'salto': _r(componentes.leapRate),
        // Passo 09: o máximo é sensível a ornamento; estes são robustos.
        'salto_p90': _r(percentilDeTaxas(taxas, 0.9)),
        'salto_p75': _r(percentilDeTaxas(taxas, 0.75)),
        'salto_p50': _r(percentilDeTaxas(taxas, 0.5)),
        'acidentes': _r(componentes.accidentalsPerBar),
        'armadura': componentes.keyAccidentals,
        'linhas': componentes.maxLedgerLines,
        'ritmos': componentes.rhythmKinds,
        'independencia': _r(componentes.independence),
        'vozes': componentes.voices,
        'partes': componentes.parts,
      },
      'pontos': _r(pontos),
    });
  }

  return {
    'compassos': n,
    'nao_tocados': peca.unplayedMeasures,
    'notas': notas.length,
    'segundos': _r(segundosDe(compassos.fold(0.0, (a, m) => a + m.length))),
    'andamento': escrito ? 'escrito' : 'padrao',
    'bpm': bpm,
    'armadura': peca.keyFifths,
    'trocas_armadura': peca.keyChanges,
    'formulas': peca.meters,
    'figuras': _figuras(ataques),
    'extensao': {
      for (final pauta in [1, 2]) 'pauta$pauta': _extensao(notas, pauta),
    },
    'recursos': _recursos(peca, ataques),
    'janelas': janelas,
    'pontos_max': _r(maxPontos),
  };
}

/// O percentil [p] (posto mais próximo) das taxas de salto (semitons por
/// segundo) de uma janela; 0 sem nenhum par de instantes.
double percentilDeTaxas(List<double> taxas, double p) {
  if (taxas.isEmpty) return 0.0;
  final o = [...taxas]..sort();
  final posto = (p * o.length).ceil() - 1;
  return o[posto < 0 ? 0 : posto];
}

/// A fórmula que se põe numa obra sem nenhuma (o passo 07: "assuma 4/4").
const String kFormulaPadrao = '4/4';

/// O MusicXML com a fórmula [kFormulaPadrao] no primeiro compasso da primeira
/// parte, para a obra que o Verovio lê sem fórmula nenhuma. Só dá uma fórmula a
/// quem não tem nenhuma: a obra com fórmula escrita não passa por aqui.
String comFormulaPadrao(String xml) {
  final parte = RegExp(r'<part\b[^>]*>').firstMatch(xml);
  if (parte == null) throw const FormatException('sem parte no MusicXML');
  final compasso = RegExp(r'<measure\b[^>]*>').matchAsPrefix(xml, parte.end) ??
      RegExp(r'<measure\b[^>]*>').allMatches(xml, parte.end).first;
  final fim = compasso.end;
  const formula = '<attributes><time><beats>4</beats><beat-type>4</beat-type>'
      '</time></attributes>';
  return xml.substring(0, fim) + formula + xml.substring(fim);
}

/// O MusicXML sem os arpejos. O Verovio atrasa o ataque das notas de um acorde
/// arpejado; numa nota curta o atraso passa do fim dela, e ela fica sem tempo.
/// O arpejo não entra no nível.
String semArpejos(String xml) =>
    xml.replaceAll(RegExp(r'<arpeggiate\b[^>]*/>'), '');

/// Quantas notas de cada figura (valor, pontos e quiáltera), contadas nos ataques.
Map<String, int> _figuras(List<MusicNote> ataques) {
  final saida = <String, int>{};
  for (final x in ataques) {
    final chave = '${x.dur}${'.' * x.dots}${x.tuplet ? 't' : ''}';
    saida[chave] = (saida[chave] ?? 0) + 1;
  }
  return saida;
}

/// Menor e maior altura de uma pauta, em MIDI; `null` se a pauta não tem nota.
List<int>? _extensao(List<MusicNote> notas, int pauta) {
  final alturas = [
    for (final x in notas)
      if (x.staff == pauta && !x.rest && !x.grace && x.midi != null) x.midi!,
  ];
  if (alturas.isEmpty) return null;
  return [alturas.reduce((a, b) => a < b ? a : b), alturas.reduce((a, b) => a > b ? a : b)];
}

/// Os recursos que a peça usa, pelo nome de `SightFeature`, com os compassos (base
/// 1) em que aparecem. Só os que a `MusicPiece` deixa medir.
Map<String, List<int>> _recursos(MusicPiece peca, List<MusicNote> ataques) {
  final em = <String, Set<int>>{};
  void marca(String nome, int medida) => (em[nome] ??= {}).add(medida + 1);

  for (final x in ataques) {
    if (linhasSuplementares(x.diatonic!, x.staff) >= 2) marca('ledgerLines', x.measure);
    if (x.alter != _alteracaoDaArmadura(peca.keyFifths, x.step!)) {
      marca('accidental', x.measure);
    }
    if (x.dur == 32 && !x.tuplet) marca('thirtySecond', x.measure);
    if (x.tuplet && x.dur > 0) {
      final nominal = 4 / x.dur * (2 - 1 / (1 << x.dots));
      final razao = x.length / nominal;
      marca((razao - 2 / 3).abs() < 0.02 ? 'triplet' : 'irregularTuplet', x.measure);
    }
  }
  for (final x in peca.notes) {
    if (x.tieStart) marca('tie', x.measure);
    if (x.grace) marca('grace', x.measure);
    if (peca.ornamented.contains(x.id)) marca('ornament', x.measure);
  }

  // Acordes: notas que começam juntas numa voz de uma pauta.
  final grupos = <(int, int, double), List<MusicNote>>{};
  for (final x in ataques) {
    (grupos[(x.staff, x.layer, x.onset)] ??= []).add(x);
  }
  for (final g in grupos.values) {
    final m = g.first.measure;
    if (g.length == 2) marca('doubleNotes', m);
    if (g.length >= 4) marca('fourNoteChord', m);
    final alturas = [for (final x in g) x.midi!];
    for (var i = 0; i < alturas.length; i++) {
      for (var j = i + 1; j < alturas.length; j++) {
        final d = (alturas[i] - alturas[j]).abs();
        if (d > 0 && d % 12 == 0) marca('octaves', m);
      }
    }
  }

  // Vozes na mesma pauta: duas vozes com ataques, e se os ataques não coincidem.
  final porCompasso = <(int, int), Map<int, Set<double>>>{};
  for (final x in ataques) {
    final mapa = porCompasso[(x.measure, x.staff)] ??= {};
    (mapa[x.layer] ??= {}).add(x.onset);
  }
  porCompasso.forEach((chave, mapa) {
    if (mapa.length < 2) return;
    marca('twoVoicesOneHand', chave.$1);
    final conjuntos = mapa.values.toList();
    final todos = conjuntos.every((c) => c.length == conjuntos.first.length &&
        c.containsAll(conjuntos.first));
    if (!todos) marca('counterpoint', chave.$1);
  });

  // Notas repetidas: quatro ataques seguidos da mesma altura, numa pauta só de
  // uma nota por vez.
  for (final pauta in [1, 2]) {
    final porTempo = <double, List<MusicNote>>{};
    for (final x in ataques) {
      if (x.staff == pauta) (porTempo[x.onset] ??= []).add(x);
    }
    final tempos = porTempo.keys.toList()..sort();
    var corrida = 0;
    int? anterior;
    for (final t in tempos) {
      final g = porTempo[t]!;
      if (g.length != 1) {
        corrida = 0;
        anterior = null;
        continue;
      }
      final midi = g.first.midi!;
      corrida = midi == anterior ? corrida + 1 : 1;
      anterior = midi;
      if (corrida >= 4) marca('repeatedNote', g.first.measure);
    }
  }

  // Compasso composto: 6/8, 9/8, 12/8 (e os de semicolcheia).
  for (var m = 0; m < peca.measures.length; m++) {
    final partes = peca.measures[m].meter.split('/');
    if (partes.length != 2) continue;
    final numerador = int.tryParse(partes[0]);
    final denominador = int.tryParse(partes[1]);
    if (numerador != null && denominador != null &&
        const {6, 9, 12}.contains(numerador) && const {8, 16}.contains(denominador)) {
      marca('compoundMeter', m);
    }
  }

  return {
    for (final e in em.entries) e.key: e.value.toList()..sort(),
  };
}

double _r(double valor) => (valor * 1000).round() / 1000;
