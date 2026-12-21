import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Índice de teste gerado por tool/gerar_indice_teste.py (12 obras inventadas).
const _fixture = 'test/fixtures/indice_teste.sqlite';

void main() {
  late Catalog cat;

  setUpAll(() async {
    sqfliteFfiInit(); // no PC, o sqflite usa o SQLite do sistema
    databaseFactory = databaseFactoryFfi;
    cat = await Catalog.open(File(_fixture).absolute.path);
  });

  tearDownAll(() async {
    await cat.close();
  });

  group('meta', () {
    test('versão dos dados e contagens', () async {
      final meta = await cat.meta();
      expect(meta['dataset_version'], 'teste-1');
      expect(meta['works'], '12');
    });
  });

  group('origem, licença e crédito (passo 19)', () {
    test('obra do PDMX: origem e licença, sem link nem crédito', () async {
      final air = (await cat.search('Air on the G String')).single;
      expect(air.license, 'cc-zero');
      expect(air.source, 'PDMX');
      expect(air.sourceUrl, '');
      expect(air.attribution, '');
    });

    test('obra do Mutopia: link da peça e crédito vêm do índice', () async {
      final bach = (await cat.search('Prelude in C BWV 846'))
          .where((w) => w.source == 'Mutopia Project')
          .single;
      expect(bach.license, 'cc-by-sa-4.0');
      expect(
        bach.sourceUrl,
        'https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=5',
      );
      expect(bach.attribution, startsWith('Typeset in LilyPond by'));
    });
  });

  group('compositores', () {
    test('inclui o grupo desconhecido com a contagem certa', () async {
      final lista = await cat.composers();
      final desc = lista.firstWhere((c) => c.name.isEmpty);
      expect(desc.displayName, 'Desconhecido');
      expect(desc.count, 2); // "Happy Birthday" e "Piano Sonata No. 1 (cópia)"
    });

    test('filtro ignora acento e maiúsculas', () async {
      final nomes = (await cat.composers(filter: 'DVORAK')).map((c) => c.name);
      expect(nomes, ['Antonín Dvořák']);
    });

    test('filtro ignora acento e maiúsculas em cirílico', () async {
      final nomes = (await cat.composers(filter: 'пётр')).map((c) => c.name);
      expect(nomes, ['Пётр Ильич Чайковский']);
      final minusc = (await cat.composers(filter: 'ильич')).map((c) => c.name);
      expect(minusc, ['Пётр Ильич Чайковский']);
    });

    test('ordem por nº de obras', () async {
      final lista = await cat.composers(sortByCount: true);
      expect(lista.first.name, 'Antonín Dvořák');
      expect(lista.first.count, 3);
    });

    test('com faixa de nível, conta só as obras nela', () async {
      final lista = await cat.composers(minLevel: 30, maxLevel: 60);
      final mapa = {for (final c in lista) c.name: c.count};
      expect(mapa, {
        'Antonín Dvořák': 2, // 35 e 60
        'Johann Sebastian Bach': 1, // 30
        'Пётр Ильич Чайковский': 1, // 45
        'Joseph Haydn': 1, // 55
      });
    });
  });

  group('obras de um compositor', () {
    test('ordenadas por nome, sem diferença de maiúsculas', () async {
      final obras = await cat.worksOfComposer('Antonín Dvořák');
      expect(obras.map((w) => w.song), [
        'Humoresque Op. 101 No. 7',
        'Poetic Tone Pictures Op. 85',
        'Slavonic Dance Op. 46 No. 8',
      ]);
    });

    test('filtro acha por título sem acento', () async {
      final obras = await cat.worksOfComposer(
        'Ludwig van Beethoven',
        filter: 'pathetique',
      );
      expect(obras.map((w) => w.song), ['Sonata Pathétique']);
    });

    test('filtro não acha o que está só no compositor', () async {
      final obras = await cat.worksOfComposer(
        'Antonín Dvořák',
        filter: 'dvorak',
      );
      expect(obras, isEmpty);
      expect(
        await cat.countWorksOfComposer('Antonín Dvořák', filter: 'dvorak'),
        0,
      );
    });

    test('compositor vazio = obras desconhecidas', () async {
      final obras = await cat.worksOfComposer('');
      expect(obras.length, 2);
      expect(obras.every((w) => w.composer.isEmpty), isTrue);
    });

    test('paginação', () async {
      final primeira = await cat.worksOfComposer(
        'Antonín Dvořák',
        limit: 2,
        offset: 0,
      );
      final segunda = await cat.worksOfComposer(
        'Antonín Dvořák',
        limit: 2,
        offset: 2,
      );
      expect(primeira.length, 2);
      expect(segunda.map((w) => w.song), ['Slavonic Dance Op. 46 No. 8']);
      expect(await cat.countWorksOfComposer('Antonín Dvořák'), 3);
    });

    test('arquivos: sem MXL ou sem MIDI ficam null', () async {
      final beethoven = (await cat.worksOfComposer('Ludwig van Beethoven'))
          .single;
      expect(beethoven.mxl, isNull);
      expect(beethoven.mid, isNotNull);
      expect(beethoven.mid!.off, greaterThan(0));
      final bach = (await cat.worksOfComposer('Johann Sebastian Bach')).first;
      expect(bach.mxl, isNotNull);
      expect(bach.mxl!.crc, greaterThan(0));
    });
  });

  group('busca global', () {
    test('acha "dvorak" em "Dvořák" (acento e prefixo)', () async {
      final res = await cat.search('dvorak');
      expect(res.map((w) => w.composer).toSet(), {'Antonín Dvořák'});
      expect(res.length, 3);
    });

    test('acha título em cirílico, em minúsculas e em maiúsculas', () async {
      expect((await cat.search('вальс')).map((w) => w.song), ['Вальс']);
      expect((await cat.search('ВАЛЬС')).map((w) => w.song), ['Вальс']);
    });

    test('prefixo: "pathe" acha "Pathétique"', () async {
      expect((await cat.search('pathe')).single.song, 'Sonata Pathétique');
    });

    test('termos são AND', () async {
      final res = await cat.search('sonata haydn');
      expect(res.map((w) => w.song), ['Sonata in C Hob XVI:35']);
      expect(await cat.search('sonata bach'), isEmpty);
    });

    test('entrada com aspas e pontuação não quebra a consulta', () async {
      expect(await cat.search('"'), isEmpty);
      expect(await cat.search('" OR *'), isEmpty);
      expect(await cat.search('   '), isEmpty);
      // "OR" e "haydn" viram termos; "OR" não é operador, então nada casa.
      expect(await cat.search('"Sonata"* OR (haydn)'), isEmpty);
    });

    test('só duplicatas tira as cópias', () async {
      final todas = await cat.search('sonata');
      final sem = await cat.search('sonata', onlyDedup: true);
      expect(todas.length, 3);
      expect(sem.map((w) => w.song).toSet(), {
        'Sonata Pathétique',
        'Sonata in C Hob XVI:35',
      });
    });

    test('faixa de nível deixa de fora obras sem nível', () async {
      final sem = await cat.search('sonata');
      expect(sem.any((w) => w.level == null), isTrue);
      final res = await cat.search('sonata', minLevel: 1, maxLevel: 100);
      expect(res.length, 2);
      expect(res.every((w) => w.level != null), isTrue);
    });

    test('paginação dá páginas disjuntas', () async {
      final a = await cat.search('sonata', limit: 2, offset: 0);
      final b = await cat.search('sonata', limit: 2, offset: 2);
      expect(a.length, 2);
      expect(b.length, 1);
      expect(
        a.map((w) => w.id).toSet().intersection(b.map((w) => w.id).toSet()),
        isEmpty,
      );
      expect(await cat.countSearch('sonata'), 3);
    });

    test('ordem por nível: do mais fácil, sem nível por último', () async {
      final res = await cat.search('sonata', order: Ordem.nivel);
      final niveis = res.map((w) => w.level).toList();
      expect(niveis.last, isNull);
      final comNivel = niveis.where((n) => n != null).toList();
      expect(comNivel, [...comNivel]..sort());
    });
  });

  group('obras por faixa de nível', () {
    test('entre 20 e 45, em ordem de nível', () async {
      final res = await cat.worksByLevel(20, 45);
      expect(res.map((w) => w.level), [20, 30, 35, 45]);
    });

    test('ordem por popularidade e por nota', () async {
      final pop = await cat.worksByLevel(1, 100, order: Ordem.popularidade);
      expect(pop.first.nViews, 1000);
      final nota = await cat.worksByLevel(1, 100, order: Ordem.nota);
      expect(nota.first.rating, 4.9);
      expect(nota.last.rating, isNull);
    });
  });
}
