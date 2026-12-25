import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/download/queue.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/ui/casca.dart';
import 'package:partituras_livres/ui/estado_app.dart';
import 'package:partituras_livres/ui/linha_obra.dart';
import 'package:partituras_livres/ui/tela_detalhe.dart';
import 'package:partituras_livres/ui/tela_inicial.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Índice de teste (12 obras inventadas); ver catalog_test.dart.
const _fixture = 'test/fixtures/indice_teste.sqlite';

/// Largura de referência do passo 16: 360 dp, com 1 pixel por dp. Qualquer
/// estouro de layout vira falha do teste.
const _tela = Size(360, 640);

Widget _app(Locale locale, Widget casa) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('en'), Locale('pt')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: casa,
);

Future<void> _pumpEm(
  WidgetTester tester,
  Widget casa, {
  Locale locale = const Locale('pt'),
}) async {
  tester.view.physicalSize = _tela;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(locale, casa));
  await tester.pump();
}

/// Deixa o banco (FFI, I/O real) responder dentro do teste.
Future<void> _esperarBanco(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump();
}

/// Espera o banco até [achar] aparecer na tela (ou desiste em 3 s).
Future<void> _esperarAte(WidgetTester tester, Finder achar) async {
  for (var i = 0; i < 60 && achar.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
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

  /// Obra pelo id, lida do banco de verdade (fora da zona de teste).
  Future<Work> obra(WidgetTester tester, int id) async {
    final todas = await tester.runAsync(() => cat.worksByLevel(1, 100));
    return todas!.firstWhere((w) => w.id == id);
  }

  testWidgets('linha de obra com título longo cabe em 360 dp', (tester) async {
    final w = Work(
      id: 1,
      hash: 'x',
      song: 'Sonata com um título bem comprido para testar a quebra de linha no celular',
      title: 'Uma subtítulo também longo que não cabe numa linha só',
      composer: 'Compositor com nome extremamente comprido de muitas palavras',
      artist: '',
      genres: '',
      rating: 4.5,
      nRatings: 3,
      nViews: 10,
      isDedup: true,
      license: 'publicdomain',
      level: 100,
      levelWhy: 'triplet',
      mxl: null,
      mid: null,
    );
    await _pumpEm(
      tester,
      Scaffold(
        body: LinhaObra(
          obra: w,
          mostrarCompositor: true,
          baixada: true,
          selecionando: false,
          selecionada: false,
          aoAbrir: () {},
          aoSegurar: () {},
          aoBaixar: () {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('ficha da obra mostra o motivo do nível em inglês', (
    tester,
  ) async {
    final w = await obra(tester, 7); // "Sonata Pathétique", nível 75
    await _pumpEm(
      tester,
      TelaDetalhe(estado: EstadoApp(), obra: w),
      locale: const Locale('en'),
    );
    expect(find.text('75'), findsOneWidget);
    expect(find.text('• triplets'), findsOneWidget);
    expect(find.text('• load: leaps'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ficha da obra: Ver e Tocar só com o MXL já baixado', (
    tester,
  ) async {
    final w = await obra(tester, 7);
    late Directory tmp;
    late FilaDownload fila;
    late Database db;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('ficha_teste');
      fila = await FilaDownload.abrir(
        caminhoBanco: '${tmp.path}/d.db',
        dirDestino: '${tmp.path}/b',
      );
      // Mesma conexão da fila (o sqflite guarda uma por caminho).
      db = await openDatabase('${tmp.path}/d.db');
    });
    Future<void> salvar(String tipo) => db.insert('fila', {
      'obra_id': w.id,
      'tipo': tipo,
      'nome': 'x.$tipo',
      'url': 'http://localhost/x',
      'inicio': 0,
      'tamanho': 1,
      'crc': 0,
      'situacao': 'erro',
    });
    // tentarDeNovo avisa a tela, como o fim de um download de verdade.
    Future<void> concluir(String tipo) async {
      await tester.runAsync(() async {
        await salvar(tipo);
        await fila.tentarDeNovo();
        await db.update('fila', {'situacao': 'ok'});
      });
      await _esperarBanco(tester);
    }

    await _pumpEm(
      tester,
      TelaDetalhe(
        estado: EstadoApp(abrirFila: () async => fila),
        obra: w,
      ),
    );
    await _esperarBanco(tester);
    expect(find.text('Baixar MXL'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsNothing);
    expect(find.byIcon(Icons.play_arrow), findsNothing);

    // Um MIDI de uma versão antiga não conta como baixada.
    await concluir('mid');
    expect(find.byIcon(Icons.download_done), findsNothing);
    expect(find.byIcon(Icons.play_arrow), findsNothing);

    await concluir('mxl');
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    await tester.runAsync(() async {
      for (final i in await fila.itens()) {
        await fila.remover(i.id);
      }
    });
    await _esperarBanco(tester);
    expect(find.byIcon(Icons.play_arrow), findsNothing);
    expect(find.byIcon(Icons.download_done), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await fila.fechar();
      await tmp.delete(recursive: true);
    });
  });

  testWidgets('ficha da obra: o último botão fica acima da barra do sistema', (
    tester,
  ) async {
    final w = await obra(tester, 7);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    await _pumpEm(tester, TelaDetalhe(estado: EstadoApp(), obra: w));
    // Rola até o fim da lista.
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final botao = find.ancestor(
      of: find.text('Baixar MXL'),
      matching: find.byWidgetPredicate((w) => w is FilledButton),
    );
    expect(botao, findsOneWidget);
    final limite = _tela.height - 48;
    expect(tester.getRect(botao).bottom, lessThanOrEqualTo(limite));
  });

  testWidgets('tela inicial com erro longo cabe em 360 dp', (tester) async {
    final estado = EstadoApp();
    await _pumpEm(tester, TelaInicial(estado: estado));
    // Sem catálogo, a tela inicial mostra o progresso (fase preparando).
    expect(find.text('Verificando o catálogo...'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('casca: abas, busca e lista sem estouro em 360 dp', (
    tester,
  ) async {
    final estado = EstadoApp()..catalogo = cat;
    addTearDown(() => estado.catalogo = null);
    await _pumpEm(tester, CascaPrincipal(estado: estado));
    await _esperarBanco(tester);

    // Compositores (aba inicial)
    expect(find.text('Compositores'), findsWidgets);
    expect(find.text('Antonín Dvořák'), findsOneWidget);

    // Níveis
    await tester.tap(find.text('Níveis'));
    await _esperarAte(tester, find.text('Fase 1'));
    expect(find.text('Fase 1'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Buscar
    await tester.tap(find.text('Buscar'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'dvorak');
    await _esperarBanco(tester);
    await _esperarAte(tester, find.textContaining('Humoresque'));
    expect(find.textContaining('Humoresque'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
