import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/download/compartilhar.dart';
import 'package:partituras_livres/download/fetcher.dart';
import 'package:partituras_livres/download/queue.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/remote/manifest.dart';
import 'package:partituras_livres/ui/estado_app.dart';
import 'package:partituras_livres/ui/tela_detalhe.dart';
import 'package:partituras_livres/ui/tela_metodo.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Índice de teste: o "Método de Teste" tem duas peças (lições 1 e 2).
const _fixture = 'test/fixtures/indice_teste.sqlite';
const _metodo = 'Método de Teste';

const _manifesto = Manifest(
  datasetVersion: 'teste-1',
  indexUrl: 'index.sqlite.gz',
  indexSha256: 'x',
  indexSize: 1,
  baseUrls: ['http://teste/'],
  mxlShards: ['mxl-000.zip'],
  midShards: ['mid-000.zip'],
  minAppVersion: 1,
);

/// A obra com o MXL e o MIDI apontando para o trecho [off] da fatia de mentira.
Work _naFatia(Work w, int off, Uint8List bytes) {
  final arquivo = Arquivo(
    shard: 0,
    off: off,
    len: bytes.length,
    crc: getCrc32(bytes),
  );
  return Work(
    id: w.id,
    hash: w.hash,
    song: w.song,
    title: w.title,
    composer: w.composer,
    artist: w.artist,
    genres: w.genres,
    rating: w.rating,
    nRatings: w.nRatings,
    nViews: w.nViews,
    isDedup: w.isDedup,
    license: w.license,
    level: w.level,
    levelWhy: w.levelWhy,
    mxl: arquivo,
    mid: arquivo,
  );
}

void main() {
  late Catalog cat;
  late Metodo metodo;

  /// As peças do método, na ordem do livro, e a fatia que as contém.
  late List<Work> pecas;
  late Uint8List fatia;

  /// Os arquivos entregues ao "Compartilhar" do sistema, um item por toque.
  late List<List<ItemDownload>> enviados;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    cat = await Catalog.open(File(_fixture).absolute.path);
    metodo = (await cat.methods()).single;
    final bytes = <int>[];
    pecas = [
      for (final w in await cat.worksOfMethod(_metodo))
        () {
          final dela = Uint8List.fromList(List.filled(40, w.id));
          final obra = _naFatia(w, bytes.length, dela);
          bytes.addAll(dela);
          return obra;
        }(),
    ];
    fatia = Uint8List.fromList(bytes);
  });

  tearDownAll(() async {
    await cat.close();
  });

  setUp(() => enviados = []);

  /// Uma fila de verdade, num diretório temporário, com um servidor de mentira
  /// que entrega a [fatia] (com Range).
  Future<(FilaDownload, Directory)> abrirFila(WidgetTester tester) async {
    final cliente = MockClient((req) async {
      final m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(req.headers['range']!)!;
      final ini = int.parse(m.group(1)!), fim = int.parse(m.group(2)!);
      return http.Response.bytes(
        fatia.sublist(ini, fim + 1),
        206,
        headers: {'content-range': 'bytes $ini-$fim/${fatia.length}'},
      );
    });
    return (await tester.runAsync(() async {
      final tmp = await Directory.systemTemp.createTemp('compartilhar_teste');
      final fila = await FilaDownload.abrir(
        caminhoBanco: '${tmp.path}/d.db',
        dirDestino: '${tmp.path}/b',
        fetcher: Fetcher(client: cliente),
      );
      return (fila, tmp);
    }))!;
  }

  EstadoApp estadoCom(FilaDownload fila) => EstadoApp(
    abrirFila: () async => fila,
    lerManifest: () async => _manifesto,
    compartilhar: (itens) async => enviados.add(itens),
  );

  Future<void> fechar(
    WidgetTester tester,
    FilaDownload fila,
    Directory tmp,
  ) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await fila.fechar();
      await tmp.delete(recursive: true);
    });
  }

  Future<void> pumpEm(WidgetTester tester, Widget casa, Size tela) async {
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

  /// Deixa o banco e os arquivos (I/O real) andarem.
  Future<void> assentar(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> esperar(WidgetTester tester, Finder achar) async {
    for (var i = 0; i < 100 && achar.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(achar, findsOneWidget);
  }

  Future<void> baixar(
    WidgetTester tester,
    FilaDownload fila,
    Work obra, {
    bool mxl = true,
    bool mid = false,
  }) async {
    await tester.runAsync(() async {
      await fila.adicionar([obra], manifest: _manifesto, mxl: mxl, mid: mid);
      await fila.iniciar();
    });
    await assentar(tester);
  }

  Future<void> apagarTudo(WidgetTester tester, FilaDownload fila) async {
    await tester.runAsync(() async {
      for (final i in await fila.itens()) {
        await fila.remover(i.id);
      }
    });
    await assentar(tester);
  }

  for (final (nome, tela) in [
    ('em pé', const Size(360, 640)),
    ('deitado', const Size(640, 360)),
  ]) {
    testWidgets('ficha $nome: Compartilhar só com o MXL baixado', (
      tester,
    ) async {
      final (fila, tmp) = await abrirFila(tester);
      await pumpEm(
        tester,
        TelaDetalhe(estado: estadoCom(fila), obra: pecas.first),
        tela,
      );
      // `skipOffstage: false`: vale também para o que está abaixo da dobra.
      final botao = find.text('Compartilhar', skipOffstage: false);
      await assentar(tester);
      expect(botao, findsNothing);

      await baixar(tester, fila, pecas.first, mxl: false, mid: true);
      expect(botao, findsNothing);

      await baixar(tester, fila, pecas.first);
      expect(botao, findsOneWidget);
      await tester.ensureVisible(botao);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compartilhar'));
      await tester.pump();
      expect(enviados.single.map((i) => (i.obraId, i.tipo)), [
        (pecas.first.id, 'mxl'),
      ]);

      await apagarTudo(tester, fila);
      expect(botao, findsNothing);
      expect(tester.takeException(), isNull);
      await fechar(tester, fila, tmp);
    });
  }

  test('pela tela Baixados sai só o MXL, ou o que houver', () {
    ItemDownload item(String tipo) => ItemDownload(
      id: 1,
      obraId: 1,
      tipo: tipo,
      caminho: 'x.$tipo',
      situacao: Situacao.ok,
      tentativas: 1,
      erro: null,
      destino: null,
    );
    final mxl = item('mxl'), mid = item('mid');
    expect(paraCompartilhar([mxl, mid]), [mxl]);
    expect(paraCompartilhar([mid]), [mid]);
  });

  testWidgets('método: baixar, depois compartilhar; seleção só com baixadas', (
    tester,
  ) async {
    final (fila, tmp) = await abrirFila(tester);
    // O botão do método lê as peças do catálogo de teste, cujo MXL não está na
    // fatia de mentira: aqui o catálogo devolve as peças apontando para ela.
    final estado = estadoCom(fila)..catalogo = _CatalogoNaFatia(cat, pecas);
    addTearDown(() => estado.catalogo = null);
    await baixar(tester, fila, pecas.last);
    await pumpEm(
      tester,
      TelaMetodo(estado: estado, metodo: metodo),
      const Size(360, 640),
    );
    final compartilhar = find.text('Compartilhar');
    final compartilharMetodo = find.text('Compartilhar método');

    // Falta a primeira peça: o método só oferece baixar.
    await esperar(tester, find.text('Baixar método'));
    expect(compartilharMetodo, findsNothing);

    // Marcada uma peça não baixada, não há "Compartilhar".
    await esperar(tester, find.textContaining('Prelude in C'));
    await tester.longPress(find.textContaining('Prelude in C'));
    await assentar(tester);
    expect(compartilhar, findsNothing);
    // Com a baixada junto, continua sem: falta uma das marcadas.
    await tester.tap(find.textContaining('Happy Birthday'));
    await assentar(tester);
    expect(compartilhar, findsNothing);
    // Só a baixada: aparece, envia e desmarca.
    await tester.tap(find.textContaining('Prelude in C'));
    await esperar(tester, compartilhar);
    await tester.tap(compartilhar);
    await assentar(tester);
    expect(enviados.single.map((i) => i.obraId), [pecas.last.id]);
    expect(compartilhar, findsNothing);

    enviados.clear();
    await tester.tap(find.text('Baixar método'));
    await esperar(tester, compartilharMetodo);
    // O app só baixa o MXL (D27).
    final itens = (await tester.runAsync(fila.itens))!;
    expect(itens.map((i) => i.tipo), ['mxl', 'mxl']);
    expect(find.text('Baixar método'), findsNothing);
    await tester.tap(compartilharMetodo);
    await tester.pump();
    // Na ordem do livro, só o MXL, mesmo tendo a segunda chegado primeiro.
    expect(enviados.single.map((i) => (i.obraId, i.tipo)), [
      for (final w in pecas) (w.id, 'mxl'),
    ]);

    // Apagadas, o método volta a oferecer baixar.
    await apagarTudo(tester, fila);
    expect(find.text('Baixar método'), findsOneWidget);
    expect(compartilharMetodo, findsNothing);
    expect(tester.takeException(), isNull);
    await fechar(tester, fila, tmp);
  });
}

/// O catálogo de teste, com as peças do método apontando para a fatia de mentira.
class _CatalogoNaFatia implements Catalog {
  _CatalogoNaFatia(this._real, this._pecas);

  final Catalog _real;
  final List<Work> _pecas;

  @override
  Future<List<Work>> worksOfMethod(
    String method, {
    int limit = 300,
    int offset = 0,
  }) async => _pecas.skip(offset).take(limit).toList();

  @override
  Future<List<Work>> worksByIds(Iterable<int> ids) async => [
    for (final w in _pecas)
      if (ids.contains(w.id)) w,
  ];

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} em $_real');
}
