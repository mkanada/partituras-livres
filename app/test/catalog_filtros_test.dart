import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Mesmo índice de teste de catalog_test.dart (12 obras inventadas).
const _fixture = 'test/fixtures/indice_teste.sqlite';

void main() {
  late Catalog cat;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    cat = await Catalog.open(File(_fixture).absolute.path);
  });

  tearDownAll(() async {
    await cat.close();
  });

  group('faixas de nível (passo 16)', () {
    test('contagem por fase', () async {
      expect(await cat.countByLevel(1, 20), 2); // 5 e 20
      expect(await cat.countByLevel(21, 40), 2); // 30 e 35
      expect(await cat.countByLevel(41, 60), 3); // 45, 55 e 60
      expect(await cat.countByLevel(61, 80), 1); // 75
      expect(await cat.countByLevel(81, 100), 2); // 88 e 100
    });

    test('lista por faixa, ordenada por nível', () async {
      final obras = await cat.worksByLevel(81, 100);
      expect(obras.map((w) => w.level), [88, 100]);
    });

    test('compositores só com obras com nível na faixa', () async {
      final lista = await cat.composers(minLevel: 81, maxLevel: 100);
      expect(lista.map((c) => c.name), ['Franz Liszt']);
      expect(lista.single.count, 2);
    });
  });

  group('origem (PDMX e Mutopia)', () {
    test('a obra sem a coluna preenchida conta como PDMX', () async {
      final obras = await cat.worksOfComposer('Johann Sebastian Bach');
      expect(
        obras.map((w) => (w.song, w.origem)),
        containsAll([
          ('Air on the G String', kOrigemPdmx),
          ('Prelude in C BWV 846', kOrigemMutopia),
        ]),
      );
    });

    test('compositor: só as obras da origem', () async {
      final mutopia = await cat.worksOfComposer(
        'Johann Sebastian Bach',
        origin: kOrigemMutopia,
      );
      expect(mutopia.map((w) => w.song), ['Prelude in C BWV 846']);
      final pdmx = await cat.worksOfComposer(
        'Johann Sebastian Bach',
        origin: kOrigemPdmx,
      );
      expect(pdmx.map((w) => w.song), ['Air on the G String']);
      expect(
        await cat.countWorksOfComposer(
          'Johann Sebastian Bach',
          origin: kOrigemMutopia,
        ),
        1,
      );
    });

    test('lista de compositores só com obras da origem', () async {
      final lista = await cat.composers(origin: kOrigemMutopia);
      expect(lista.map((c) => c.name), ['Johann Sebastian Bach']);
      expect(lista.single.count, 1);
      final todos = await cat.composers();
      expect(todos.length, greaterThan(1));
    });

    test('busca e faixa de nível respeitam a origem', () async {
      expect(await cat.countSearch('prelude', origin: kOrigemMutopia), 1);
      expect(await cat.countSearch('prelude', origin: kOrigemPdmx), 0);
      expect(
        (await cat.search('bach', origin: kOrigemMutopia)).map((w) => w.song),
        ['Prelude in C BWV 846'],
      );
      // nível 30 é a obra do Mutopia; a faixa 21 a 40 tem outra do PDMX (35)
      expect(await cat.countByLevel(21, 40), 2);
      expect(await cat.countByLevel(21, 40, origin: kOrigemMutopia), 1);
      expect(await cat.countByLevel(21, 40, origin: kOrigemPdmx), 1);
      final obras = await cat.worksByLevel(1, 100, origin: kOrigemMutopia);
      expect(obras.map((w) => w.song), ['Prelude in C BWV 846']);
    });
  });

  group('sem duplicatas (passo 16)', () {
    test('compositor: só as obras marcadas como não duplicadas', () async {
      // as duas de Dvořák com nível; a terceira não tem nível e é cópia
      expect(
        (await cat.worksOfComposer('Antonín Dvořák', onlyDedup: true)).length,
        2,
      );
      expect(
        await cat.countWorksOfComposer('Antonín Dvořák', onlyDedup: true),
        2,
      );
      expect(await cat.countWorksOfComposer('Antonín Dvořák'), 3);
    });

    test('faixa de nível respeita o filtro', () async {
      expect(await cat.countByLevel(1, 100, onlyDedup: true), 10);
      final copias = await cat.worksOfComposer('', onlyDedup: true);
      // as duas obras sem compositor: "Happy Birthday" (dedup) e a cópia (não)
      expect(copias.map((w) => w.song), ['Happy Birthday to You']);
    });

    test('lista de compositores com sem duplicatas', () async {
      final lista = await cat.composers(onlyDedup: true);
      final dvorak = lista.firstWhere((c) => c.name == 'Antonín Dvořák');
      expect(dvorak.count, 2);
    });
  });
}
