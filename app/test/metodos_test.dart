import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/ui/casca.dart';
import 'package:partituras_livres/ui/estado_app.dart';
import 'package:partituras_livres/ui/tela_detalhe.dart';
import 'package:partituras_livres/ui/tela_metodo.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Índice de teste: um "Método de Teste" com duas lições (passo 23).
const _fixture = 'test/fixtures/indice_teste.sqlite';
const _metodo = 'Método de Teste';

Future<void> _pumpEm(
  WidgetTester tester,
  Widget casa, {
  Size tela = const Size(360, 640),
}) async {
  tester.view.physicalSize = tela;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('pt'),
      supportedLocales: const [Locale('en'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: casa,
    ),
  );
  await tester.pump();
}

/// Espera o banco (FFI, I/O real) até [achar] aparecer na tela.
Future<void> _esperarAte(WidgetTester tester, Finder achar) async {
  for (var i = 0; i < 60 && achar.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }
}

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

  test('métodos e peças na ordem do livro', () async {
    final metodos = await cat.methods();
    expect(metodos.map((m) => (m.name, m.pieces, m.lessons)), [
      (_metodo, 2, 2),
    ]);

    final pecas = await cat.worksOfMethod(_metodo);
    expect(pecas.map((w) => (w.song, w.lesson, w.methodPos)), [
      ('Prelude in C BWV 846', 1, 1),
      ('Happy Birthday to You', 2, 2),
    ]);
    expect((await cat.worksOfMethod(_metodo, offset: 1)).single.lesson, 2);
    expect(await cat.worksOfMethod('outro'), isEmpty);
  });

  test('índice sem as colunas do método não tem métodos', () async {
    final tmp = await Directory.systemTemp.createTemp('indice_antigo');
    addTearDown(() => tmp.delete(recursive: true));
    final caminho = '${tmp.path}/index.sqlite';
    await File(_fixture).copy(caminho);
    final db = await openDatabase(caminho, singleInstance: false);
    for (final coluna in ['method', 'lesson', 'method_pos']) {
      await db.execute('ALTER TABLE works DROP COLUMN $coluna');
    }
    await db.close();

    final antigo = await Catalog.open(caminho);
    addTearDown(antigo.close);
    expect(await antigo.methods(), isEmpty);
    expect(await antigo.worksOfMethod(_metodo), isEmpty);
    expect((await antigo.worksByLevel(1, 100)), isNotEmpty);
  });

  testWidgets('aba Métodos abre as lições do método em 360 dp', (tester) async {
    final estado = EstadoApp()..catalogo = cat;
    addTearDown(() => estado.catalogo = null);
    await _pumpEm(tester, CascaPrincipal(estado: estado));

    await tester.tap(find.text('Métodos'));
    await _esperarAte(tester, find.text(_metodo));
    expect(find.text('2 lições • 2 peças'), findsOneWidget);
    // Os filtros não valem para os métodos: o botão some.
    expect(find.byTooltip('Filtros'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(_metodo));
    await _esperarAte(tester, find.textContaining('Lição 2'));
    expect(find.byType(TelaMetodo), findsOneWidget);
    expect(find.textContaining('Lição 1 • '), findsOneWidget);
    expect(
      tester.getTopLeft(find.textContaining('Prelude in C')).dy,
      lessThan(tester.getTopLeft(find.textContaining('Happy Birthday')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('deitado, as 5 abas cabem na barra lateral', (tester) async {
    final estado = EstadoApp()..catalogo = cat;
    addTearDown(() => estado.catalogo = null);
    // 640×360 dp com a barra de status: um celular pequeno deitado.
    tester.view.padding = const FakeViewPadding(top: 24);
    await _pumpEm(
      tester,
      CascaPrincipal(estado: estado),
      tela: const Size(640, 360),
    );
    expect(tester.takeException(), isNull);
    for (final aba in [
      'Autores',
      'Níveis',
      'Métodos',
      'Buscar',
      'Baixados',
    ]) {
      final rotulo = find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text(aba),
      );
      expect(rotulo, findsOneWidget);
      expect(tester.getRect(rotulo).bottom, lessThanOrEqualTo(360));
    }
  });

  testWidgets('ficha da peça diz o método e a lição', (tester) async {
    final pecas = await tester.runAsync(() => cat.worksOfMethod(_metodo));
    await _pumpEm(tester, TelaDetalhe(estado: EstadoApp(), obra: pecas!.last));
    final linha = find.textContaining('$_metodo, lição 2');
    await tester.scrollUntilVisible(linha, 200);
    expect(linha, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
