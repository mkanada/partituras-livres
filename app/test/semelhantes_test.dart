import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/ui/estado_app.dart';
import 'package:partituras_livres/ui/tela_detalhe.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Índice de teste: o Prelúdio tem duas semelhantes (tool/gerar_indice_teste.py).
const _fixture = 'test/fixtures/indice_teste.sqlite';
const _preludio = 'Prelude in C BWV 846';
const _copia = 'Piano Sonata No. 1 (cópia)';
const _titulo = 'Partituras semelhantes';

/// Deixa o banco (FFI, I/O real) responder até [achar] aparecer.
Future<void> _esperarAte(WidgetTester tester, Finder achar) async {
  for (var i = 0; i < 40 && achar.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  late Catalog cat;
  late Work preludio;
  late Work semNenhuma;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    cat = await Catalog.open(File(_fixture).absolute.path);
    preludio = (await cat.search(_preludio)).single;
    semNenhuma = (await cat.search('Happy Birthday')).single;
  });

  tearDownAll(() => cat.close());

  test('da mais parecida à menos, nos dois sentidos', () async {
    final lista = await cat.similarTo(preludio.id);
    expect(lista.map((s) => (s.work.song, s.score)), [
      (_copia, 0.97),
      ('Air on the G String', 0.62),
    ]);
    final volta = await cat.similarTo(lista.first.work.id);
    expect(volta.single.work.id, preludio.id);
    expect(await cat.similarTo(semNenhuma.id), isEmpty);
  });

  test('índice antigo, sem a tabela, não tem semelhantes', () async {
    final tmp = await Directory.systemTemp.createTemp('indice_antigo');
    addTearDown(() => tmp.delete(recursive: true));
    final caminho = '${tmp.path}/index.sqlite';
    await File(_fixture).copy(caminho);
    final db = await openDatabase(caminho, singleInstance: false);
    await db.execute('DROP TABLE similar');
    await db.close();
    final antigo = await Catalog.open(caminho);
    addTearDown(antigo.close);
    expect(await antigo.similarTo(preludio.id), isEmpty);
  });

  Future<void> abrir(WidgetTester tester, Work obra) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final estado = EstadoApp()..catalogo = cat;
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
        home: TelaDetalhe(estado: estado, obra: obra),
      ),
    );
    await tester.pump();
  }

  testWidgets('a ficha lista as semelhantes e abre a escolhida', (
    tester,
  ) async {
    await abrir(tester, preludio);
    await _esperarAte(tester, find.text(_titulo));
    expect(find.text('97%'), findsOneWidget);
    expect(find.text('62%'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(_copia));
    await _esperarAte(tester, find.widgetWithText(AppBar, _copia));
    expect(find.widgetWithText(AppBar, _copia), findsOneWidget);
  });

  testWidgets('sem semelhantes, a seção não aparece', (tester) async {
    await abrir(tester, semNenhuma);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    expect(find.text(_titulo), findsNothing);
  });
}
