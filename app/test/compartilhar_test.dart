import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:partituras_livres/catalog/catalog.dart';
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

/// Obra inventada cujo MXL é o trecho [off] de `mxl-000.zip`.
Work _obra(int id, int off, Uint8List bytes) => Work(
  id: id,
  hash: 'Qm${id.toString().padLeft(6, '0')}abc',
  song: 'Música $id',
  title: '',
  composer: 'Compositor',
  artist: '',
  genres: '',
  rating: null,
  nRatings: null,
  nViews: null,
  isDedup: false,
  license: '',
  level: 10,
  levelWhy: '',
  mxl: Arquivo(shard: 0, off: off, len: bytes.length, crc: getCrc32(bytes)),
  mid: Arquivo(shard: 0, off: 0, len: 4, crc: 0),
);

void main() {
  late Catalog cat;
  late List<Work> pecas;

  /// Os arquivos entregues ao "Compartilhar" do sistema, um item por toque.
  late List<List<ItemDownload>> enviados;

  /// Os trechos pedidos ao servidor.
  late List<String> pedidos;
  late bool servidorFora;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    cat = await Catalog.open(File(_fixture).absolute.path);
    pecas = await cat.worksOfMethod(_metodo);
  });

  tearDownAll(() async {
    await cat.close();
  });

  setUp(() {
    enviados = [];
    pedidos = [];
    servidorFora = false;
  });

  /// Uma fila de verdade, num diretório temporário, com um servidor de mentira
  /// que entrega a fatia [fatia] (com Range).
  Future<(FilaDownload, Directory)> abrirFila(Uint8List fatia) async {
    final tmp = await Directory.systemTemp.createTemp('compartilhar_teste');
    final cliente = MockClient((req) async {
      final m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(req.headers['range']!)!;
      final ini = int.parse(m.group(1)!), fim = int.parse(m.group(2)!);
      pedidos.add('${req.url.path} $ini-$fim');
      if (servidorFora) return http.Response('', 404);
      return http.Response.bytes(
        fatia.sublist(ini, fim + 1),
        206,
        headers: {'content-range': 'bytes $ini-$fim/${fatia.length}'},
      );
    });
    final fila = await FilaDownload.abrir(
      caminhoBanco: '${tmp.path}/d.db',
      dirDestino: '${tmp.path}/b',
      fetcher: Fetcher(client: cliente),
      esperaBase: const Duration(milliseconds: 1),
    );
    return (fila, tmp);
  }

  EstadoApp estadoCom(FilaDownload fila) => EstadoApp(
    abrirFila: () async => fila,
    lerManifest: () async => _manifesto,
    compartilhar: (itens) async => enviados.add(itens),
  );

  test('baixa só o que falta, só o MXL, e mantém a ordem pedida', () async {
    final a = Uint8List.fromList(List.filled(50, 1));
    final b = Uint8List.fromList(List.filled(60, 2));
    final (fila, tmp) = await abrirFila(Uint8List.fromList([...a, ...b]));
    final obras = [_obra(1, 0, a), _obra(2, 50, b)];
    final estado = estadoCom(fila);

    await estado.mxlDasObras([obras[1]]);
    expect(pedidos, ['/mxl-000.zip 50-109']);

    final itens = await estado.mxlDasObras(obras);
    expect(itens.map((i) => (i.obraId, i.tipo)), [(1, 'mxl'), (2, 'mxl')]);
    expect(pedidos.length, 2);
    expect(await File(itens.first.caminho).readAsBytes(), a);

    await fila.fechar();
    await tmp.delete(recursive: true);
  });

  test('o que deu erro tenta de novo no próximo compartilhar', () async {
    final a = Uint8List.fromList(List.filled(50, 1));
    final (fila, tmp) = await abrirFila(a);
    final obras = [_obra(1, 0, a)];
    final estado = estadoCom(fila);

    servidorFora = true;
    expect(await estado.mxlDasObras(obras), isEmpty);

    servidorFora = false;
    expect((await estado.mxlDasObras(obras)).single.obraId, 1);

    await fila.fechar();
    await tmp.delete(recursive: true);
  });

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

  /// Deixa o banco e os arquivos (I/O real) andarem até [pronto].
  Future<void> esperar(WidgetTester tester, bool Function() pronto) async {
    for (var i = 0; i < 100 && !pronto(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(pronto(), isTrue);
  }

  /// As peças do método com o MXL apontando para uma fatia de mentira.
  (List<Work>, Uint8List) comFatia() {
    final fatia = <int>[];
    final obras = <Work>[];
    for (final w in pecas) {
      final bytes = Uint8List.fromList(List.filled(40, w.id));
      obras.add(
        Work(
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
          mxl: Arquivo(
            shard: 0,
            off: fatia.length,
            len: bytes.length,
            crc: getCrc32(bytes),
          ),
          mid: w.mid,
        ),
      );
      fatia.addAll(bytes);
    }
    return (obras, Uint8List.fromList(fatia));
  }

  Future<(FilaDownload, Directory)> abrirNoTeste(
    WidgetTester tester,
    Uint8List fatia,
  ) async => (await tester.runAsync(() => abrirFila(fatia)))!;

  Future<void> fecharNoTeste(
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

  for (final (nome, tela) in [
    ('em pé', const Size(360, 640)),
    ('deitado', const Size(640, 360)),
  ]) {
    testWidgets('ficha $nome: Compartilhar baixa o MXL e o envia', (
      tester,
    ) async {
      final (obras, fatia) = comFatia();
      final (fila, tmp) = await abrirNoTeste(tester, fatia);
      await pumpEm(
        tester,
        TelaDetalhe(estado: estadoCom(fila), obra: obras.first),
        tela,
      );
      final botao = find.text('Compartilhar');
      await tester.scrollUntilVisible(
        botao,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(botao);
      await esperar(tester, () => enviados.isNotEmpty);
      expect(enviados.single.map((i) => (i.obraId, i.tipo)), [
        (obras.first.id, 'mxl'),
      ]);
      expect(tester.takeException(), isNull);
      await fecharNoTeste(tester, fila, tmp);
    });
  }

  testWidgets('falha no download: avisa e não compartilha', (tester) async {
    final (obras, fatia) = comFatia();
    final (fila, tmp) = await abrirNoTeste(tester, fatia);
    servidorFora = true;
    await pumpEm(
      tester,
      TelaDetalhe(estado: estadoCom(fila), obra: obras.first),
      const Size(360, 640),
    );
    await tester.tap(find.text('Compartilhar'));
    final aviso = find.textContaining('Não foi possível baixar 1 partitura');
    await esperar(tester, () => aviso.evaluate().isNotEmpty);
    expect(enviados, isEmpty);
    await fecharNoTeste(tester, fila, tmp);
  });

  testWidgets('método: Compartilhar método envia as peças na ordem do livro', (
    tester,
  ) async {
    // O botão lê as peças do catálogo de teste; o MXL delas não existe aqui,
    // então os arquivos já são postos como salvos na fila.
    final (fila, tmp) = await abrirNoTeste(tester, Uint8List(0));
    await tester.runAsync(() async {
      final db = await openDatabase('${tmp.path}/d.db');
      for (final w in pecas.reversed) {
        await db.insert('fila', {
          'obra_id': w.id,
          'tipo': 'mxl',
          'nome': 'peca-${w.lesson}.mxl',
          'url': 'http://teste/x',
          'inicio': 0,
          'tamanho': 1,
          'crc': 0,
          'situacao': 'ok',
        });
      }
    });
    final estado = estadoCom(fila)..catalogo = cat;
    addTearDown(() => estado.catalogo = null);
    await pumpEm(
      tester,
      TelaMetodo(estado: estado, metodo: (await _metodos(tester, cat)).single),
      const Size(360, 640),
    );
    await tester.tap(find.text('Compartilhar método'));
    await esperar(tester, () => enviados.isNotEmpty);
    expect(enviados.single.map((i) => i.caminho.split('/').last), [
      'peca-1.mxl',
      'peca-2.mxl',
    ]);
    expect(tester.takeException(), isNull);

    // Com peças marcadas, o "Compartilhar" da barra envia só elas.
    enviados.clear();
    final segunda = find.textContaining('Happy Birthday');
    await esperar(tester, () => segunda.evaluate().isNotEmpty);
    await tester.longPress(segunda);
    await tester.pump();
    await tester.tap(find.text('Compartilhar'));
    await esperar(tester, () => enviados.isNotEmpty);
    expect(enviados.single.single.caminho.split('/').last, 'peca-2.mxl');
    // Depois de compartilhar, a seleção some.
    await tester.pump();
    expect(find.text('Compartilhar'), findsNothing);
    expect(tester.takeException(), isNull);
    await fecharNoTeste(tester, fila, tmp);
  });
}

Future<List<Metodo>> _metodos(WidgetTester tester, Catalog cat) async =>
    (await tester.runAsync(cat.methods))!;
