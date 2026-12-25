import 'package:medir_piano/medida_piano.dart';
import 'package:test/test.dart';
import 'package:zywny_aprendizado/music_reading/music_piece.dart';

/// Uma nota (ou pausa) de teste; o `onset` e o `length` em semínimas.
MusicNote nota({
  required String id,
  required int medida,
  required double onset,
  double length = 1,
  int staff = 1,
  int layer = 1,
  int? step = 0,
  int? octave = 4,
  int dur = 4,
  bool rest = false,
  bool tuplet = false,
}) => MusicNote(
  id: id,
  measure: medida,
  staff: staff,
  layer: layer,
  onset: onset,
  length: length,
  dur: dur,
  rest: rest,
  step: rest ? null : step,
  octave: rest ? null : octave,
  tuplet: tuplet,
);

MusicPiece peca(List<MusicNote> notas, {int compassos = 2, int fifths = 0}) =>
    MusicPiece(
      measures: [
        for (var m = 0; m < compassos; m++)
          MusicMeasure(
            label: '${m + 1}',
            start: m * 4.0,
            length: 4,
            meter: '4/4',
          ),
      ],
      notes: notas,
      keyFifths: fifths,
      meters: const ['4/4'],
    );

void main() {
  group('linhas suplementares', () {
    test('dentro da pauta não pedem linha', () {
      expect(linhasSuplementares(30, 1), 0); // mi4, linha de baixo da pauta 1
      expect(linhasSuplementares(38, 1), 0); // fá5, linha de cima
      expect(linhasSuplementares(18, 2), 0); // sol2, linha de baixo da pauta 2
    });

    test('dó4 pede uma; lá3 pede duas (pauta 1)', () {
      expect(linhasSuplementares(28, 1), 1);
      expect(linhasSuplementares(26, 1), 2);
    });

    test('lá5 pede uma acima da pauta 1', () {
      expect(linhasSuplementares(40, 1), 1);
    });
  });

  test('uma janela por oito compassos, a última pode ser curta', () {
    final notas = [
      for (var m = 0; m < 10; m++) nota(id: 'n$m', medida: m, onset: m * 4.0),
    ];
    final r = medirPeca(peca(notas, compassos: 10), bpm: 120, escrito: true);
    final janelas = r['janelas'] as List;
    expect(janelas.length, 2);
    expect((janelas[0] as Map)['de'], 1);
    expect((janelas[0] as Map)['ate'], 8);
    expect((janelas[1] as Map)['de'], 9);
    expect((janelas[1] as Map)['ate'], 10);
  });

  test('começos por segundo: 4 semínimas por compasso a 120 bpm dão 2 por segundo', () {
    // 8 compassos de 4/4 a 120 bpm: 16 segundos com 1 nota por semínima (32 notas).
    final notas = [
      for (var m = 0; m < 8; m++)
        for (var t = 0; t < 4; t++) nota(id: 'n$m$t', medida: m, onset: m * 4.0 + t),
    ];
    final r = medirPeca(peca(notas, compassos: 8), bpm: 120, escrito: true);
    final comp = ((r['janelas'] as List).first as Map)['componentes'] as Map;
    expect(comp['notas_s'], 2.0);
    expect(comp['polifonia'], 1);
  });

  test('o tom de uma nota fora da armadura é acidente', () {
    // Dó sustenido (alter 1) numa armadura sem sustenido.
    final sustenido = MusicNote(
      id: 'x', measure: 0, staff: 1, layer: 1, onset: 0, length: 1, dur: 4,
      step: 0, octave: 4, alter: 1,
    );
    final r = medirPeca(peca([sustenido], compassos: 1), bpm: 120, escrito: true);
    final comp = ((r['janelas'] as List).first as Map)['componentes'] as Map;
    expect(comp['acidentes'], 1.0);
  });

  test('quiáltera de tercina sai como triplet, e não como irregular', () {
    // Semínima de tercina: a semínima vale 2/3 da semínima normal.
    final t = MusicNote(
      id: 'x', measure: 0, staff: 1, layer: 1, onset: 0, length: 2 / 3, dur: 4,
      step: 0, octave: 4, tuplet: true,
    );
    final quintina = MusicNote(
      id: 'y', measure: 1, staff: 1, layer: 1, onset: 4, length: 0.8, dur: 4,
      step: 0, octave: 4, tuplet: true,
    );
    final r = medirPeca(peca([t, quintina]), bpm: 120, escrito: true);
    final recursos = r['recursos'] as Map;
    expect(recursos['triplet'], [1]);
    expect(recursos['irregularTuplet'], [2]);
  });

  test('andamento sem marcação: o flag vai para padrao e o bpm é o que foi dado', () {
    final r = medirPeca(peca([nota(id: 'a', medida: 0, onset: 0)]), bpm: 120, escrito: false);
    expect(r['andamento'], 'padrao');
    expect(r['bpm'], 120);
  });

  test('sem fórmula, o primeiro compasso ganha 4/4 antes dos atributos', () {
    const xml = '<score-partwise><part-list/><part id="P1"><measure number="0">'
        '<attributes><divisions>1</divisions></attributes></measure></part></score-partwise>';
    final novo = comFormulaPadrao(xml);
    expect(novo, contains('<measure number="0"><attributes><time><beats>4</beats>'
        '<beat-type>4</beat-type></time></attributes><attributes><divisions>1'));
  });

  test('sem arpejos, o resto da notação fica', () {
    const xml = '<notations><arpeggiate /><slur type="start" />'
        '<arpeggiate number="2" direction="up"/></notations>';
    expect(semArpejos(xml), '<notations><slur type="start" /></notations>');
  });
}
