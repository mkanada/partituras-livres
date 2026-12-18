import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog.dart';
import 'package:partituras_livres/extractor.dart';

Work _w({
  int id = 0,
  String hash = 'QmbbhLwwmuKqA9MC1ULhojEMGxnxDobsZPJEo69N8nbgTw',
  String song = 'Helvic Head',
  String title = 'Helvic Head',
  String composer = 'Misc tunes',
  String artist = '',
}) =>
    Work(
      id: id,
      hash: hash,
      mxlPath: 'mxl/1/11/$hash.mxl',
      pdfPath: 'pdf/1/11/$hash.pdf',
      song: song,
      title: title,
      composer: composer,
      artist: artist,
      genres: '',
      nTracks: 1,
    );

void main() {
  test('friendlyName sanitiza caracteres invalidos', () {
    final name = Extractor.friendlyName(
      composerDisplay: 'J. S. Bach',
      song: 'Air / "Teste"?',
      hash: 'Qmabc1234567890',
      ext: 'mxl',
    );
    expect(name, contains('J. S. Bach'));
    expect(name, isNot(contains('/')));
    expect(name, isNot(contains('"')));
    expect(name.endsWith('.mxl'), true);
  });

  test('baseName inclui hash curto', () {
    final base = Extractor.baseName(
      composerDisplay: '(Desconhecido)',
      song: 'Helvic Head',
      hash: 'QmbbhLwwmuKqA9MC1ULhojEMGxnxDobsZPJEo69N8nbgTw',
    );
    expect(base, contains('QmbbhLww'));
  });

  test('Catalog em memoria: compositores, obras e busca global', () {
    final cat = Catalog.fromWorks([
      _w(id: 0, hash: '${'QmA'}${'a' * 43}', song: 'Air', title: 'Air', composer: 'Bach'),
      _w(id: 1, hash: '${'QmB'}${'b' * 43}', song: 'Ave Maria', title: 'Ave Maria', composer: 'Bach'),
      _w(id: 2, hash: '${'QmC'}${'c' * 43}', song: 'Helvic Head', title: 'Helvic Head', composer: ''),
    ]);

    expect(cat.workCount, 3);
    expect(cat.composerCount, 2);

    final comps = cat.composers();
    expect(comps.map((c) => c.name), contains('(Desconhecido)'));

    final bach = cat.worksOfComposer('Bach');
    expect(bach.length, 2);

    final filtered = cat.worksOfComposer('Bach', filter: 'ave');
    expect(filtered.length, 1);
    expect(cat.countWorksOfComposer('Bach', filter: 'ave'), 1);

    final global = cat.globalSearch('helvic');
    expect(global.length, 1);
    expect(global.first.composerDisplay, '(Desconhecido)');
  });

  test('findCsv detecta PDMX.csv nos ancestrais (sem sqlite)', () {
    // Apenas garante que a API existe e nao lanca sem hint.
    expect(() => Catalog.candidateDirs(''), returnsNormally);
    expect(Catalog.candidateDirs('').isNotEmpty, true);
  });
}
