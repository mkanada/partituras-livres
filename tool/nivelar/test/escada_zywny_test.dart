// A escada do zywny-aprendizado de ponta a ponta: a tabela sai do próprio código
// dele, e cada recurso medido numa peça mínima chega ao nível da tabela.
import 'dart:convert';

import 'package:medir_piano/medida_piano.dart';
import 'package:nivelar_piano/escada_zywny.dart';
import 'package:nivelar_piano/nivel_piano.dart';
import 'package:test/test.dart';
import 'package:zywny_aprendizado/music_reading/music_piece.dart';

/// Uma nota de teste; `onset` e `length` em seminimas (um compasso 4/4 tem 4).
MusicNote nota({
  required String id,
  required int medida,
  required double onset,
  double length = 1,
  int staff = 1,
  int layer = 1,
  int step = 0,
  int octave = 4,
  int dur = 4,
  bool tuplet = false,
  bool tieStart = false,
  int alter = 0,
}) => MusicNote(
  id: id,
  measure: medida,
  staff: staff,
  layer: layer,
  onset: onset,
  length: length,
  dur: dur,
  step: step,
  octave: octave,
  tuplet: tuplet,
  tieStart: tieStart,
  alter: alter,
);

/// Uma peça de [compassos] compassos 4/4 (ou [meter]) com as notas dadas.
MusicPiece peca(
  List<MusicNote> notas, {
  int compassos = 4,
  String meter = '4/4',
}) => MusicPiece(
  measures: [
    for (var m = 0; m < compassos; m++)
      MusicMeasure(label: '${m + 1}', start: m * 4.0, length: 4, meter: meter),
  ],
  notes: notas,
  keyFifths: 0,
  meters: [meter],
);

/// Notas de semínima, uma por tempo, em cada compasso, com as alturas dadas
/// (ciclando). Cada nota tem [dur] e [octave] próprios.
List<MusicNote> seminimas({
  required List<int> passos,
  int octave = 4,
  int alter = 0,
  bool tieStart = false,
  int compassos = 4,
}) => [
  for (var m = 0; m < compassos; m++)
    for (var t = 0; t < 4; t++)
      nota(
        id: 'n$m$t',
        medida: m,
        onset: m * 4.0 + t,
        step: passos[(m * 4 + t) % passos.length],
        octave: octave,
        alter: alter,
        tieStart: tieStart,
      ),
];

/// As peças mínimas: cada uma põe um recurso na música e nada mais que mude o
/// nível (a figura e a armadura de dó, a carga baixa). O nome é o do recurso.
Map<String, MusicPiece Function()> pecasMinimas() => {
  // Duas alturas alternadas: sem repetição, que mudaria o recurso.
  'triplet': () => peca([
    for (var m = 0; m < 4; m++)
      for (var k = 0; k < 12; k++)
        nota(
          id: 't$m$k',
          medida: m,
          onset: m * 4.0 + k / 3,
          length: 1 / 3,
          dur: 8,
          tuplet: true,
          step: k.isEven ? 0 : 1,
        ),
  ]),
  'thirtySecond': () => peca([
    for (var m = 0; m < 4; m++)
      for (var k = 0; k < 32; k++)
        nota(
          id: 'f$m$k',
          medida: m,
          onset: m * 4.0 + k / 8,
          length: 1 / 8,
          dur: 32,
          step: k.isEven ? 0 : 1,
        ),
  ]),
  'tie': () => peca(seminimas(passos: [0, 1], tieStart: true)),
  'ledgerLines': () => peca(seminimas(passos: [0, 1], octave: 3)),
  'doubleNotes': () => peca([
    for (var m = 0; m < 4; m++)
      for (var t = 0; t < 4; t++) ...[
        nota(id: 'd$m$t', medida: m, onset: m * 4.0 + t, step: 0),
        nota(id: 'e$m$t', medida: m, onset: m * 4.0 + t, step: 2),
      ],
  ]),
  'octaves': () => peca([
    for (var m = 0; m < 4; m++)
      for (var t = 0; t < 4; t++) ...[
        nota(id: 'o$m$t', medida: m, onset: m * 4.0 + t, step: 0, octave: 4),
        nota(id: 'p$m$t', medida: m, onset: m * 4.0 + t, step: 0, octave: 5),
      ],
  ]),
  'repeatedNote': () => peca(seminimas(passos: [0])),
  'accidental': () => peca(seminimas(passos: [0], alter: 1)),
  'compoundMeter': () => peca(seminimas(passos: [0, 1]), meter: '6/8'),
};

void main() {
  late Escada escada;

  setUpAll(() {
    // A escada inteira, com 3 exercícios por subnível: a curva de carga não
    // importa para as peças mínimas (a carga delas é baixa).
    final json = construirEscada(escadaVersao: 'teste', amostra: 3);
    escada = Escada.deJson(
      jsonDecode(jsonEncode(json)) as Map<String, Object?>,
    );
  });

  test('a tabela tem um rótulo em português para cada recurso', () {
    final semRotulo = [
      for (final r in escada.recursos.keys)
        if (!kRotulosRecursos.containsKey(r)) r,
    ];
    expect(semRotulo, isEmpty);
  });

  test('a tabela e a escada batem: fusa aparece no 53 e fastLeap no 90', () {
    expect(escada.pisoRecurso('thirtySecond'), 53);
    expect(escada.pisoRecurso('fastLeap'), 90);
    expect(escada.pisoRecurso('repeatedNote'), 8);
    expect(escada.versao['regra'], kRegraNivel);
  });

  group('peças mínimas, uma por recurso', () {
    for (final entrada in pecasMinimas().entries) {
      test(entrada.key, () {
        final recurso = entrada.key;
        final medida = medirPeca(entrada.value(), bpm: 120, escrito: true);
        final linha = <String, Object?>{'hash': recurso, 'ok': true, ...medida};
        final p = Peca.deMedidas(linha)!;
        expect(
          p.recursos.containsKey(recurso),
          isTrue,
          reason: 'o medidor não viu `$recurso`: ${p.recursos.keys}',
        );

        final r = nivelarPeca(p, escada);
        // Só esse recurso: o piso dos recursos é o nível dele, e a carga
        // (baixa numa peça de seminimas) não manda.
        expect(r.pisos['recursos'], escada.pisoRecurso(recurso));
        expect(r.observacoes, isEmpty);
        expect(
          r.motivo,
          contains(kRotulosRecursos[recurso]!),
          reason: 'motivo: ${r.motivo}',
        );
      });
    }
  });
}
