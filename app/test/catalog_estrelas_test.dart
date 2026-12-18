import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Mesmo índice de teste de catalog_test.dart (12 obras inventadas).
// Notas: 4.5 (Humoresque), 4.0, 4.9 (Air), 4.8 (Prelude), 4.2 (Вальс),
// 4.7 (Pathétique), 3.5, 4.1 (Sonata Hob), 3.0; três sem nota.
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

  group('nota mínima (estrelas)', () {
    test('contagem por faixa só com nota igual ou acima do mínimo', () async {
      expect(await cat.countByLevel(1, 100), 10);
      // 4.5, 4.9, 4.8 e 4.7; a obra sem nota fica de fora.
      expect(await cat.countByLevel(1, 100, minRating: 4.5), 4);
    });

    test('obras por nível com mínimo, em ordem de nível', () async {
      final res = await cat.worksByLevel(1, 100, minRating: 4.5);
      expect(res.map((w) => w.level), [20, 30, 35, 75]);
    });

    test('busca com mínimo deixa de fora a nota baixa e a sem nota', () async {
      final res = await cat.search('sonata', minRating: 4.5);
      expect(res.map((w) => w.song), ['Sonata Pathétique']);
      expect(await cat.countSearch('sonata', minRating: 4.5), 1);
    });

    test('obras de um compositor com mínimo', () async {
      const dvorak = 'Antonín Dvořák';
      final res = await cat.worksOfComposer(dvorak, minRating: 4.5);
      expect(res.map((w) => w.song), ['Humoresque Op. 101 No. 7']);
      expect(await cat.countWorksOfComposer(dvorak, minRating: 4.5), 1);
      // Sem o mínimo, as três obras do compositor (inclusive a sem nota).
      expect(await cat.countWorksOfComposer(dvorak), 3);
    });

    test('compositores: só quem tem obra na nota mínima', () async {
      final nomes = (await cat.composers(minRating: 4.5))
          .map((c) => c.name)
          .toSet();
      expect(nomes, {
        'Antonín Dvořák',
        'Johann Sebastian Bach',
        'Ludwig van Beethoven',
      });
    });
  });
}
