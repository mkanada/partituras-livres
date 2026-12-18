import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/download/fetcher.dart';
import 'package:partituras_livres/download/queue.dart';
import 'package:partituras_livres/remote/manifest.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/servidor_falso.dart';

const _mxlShard = '/dados/mxl-000.zip';
const _midShard = '/dados/mid-000.zip';

/// Obras de teste com um MXL e um MIDI cada, em duas fatias "store".
class _Catalogo {
  _Catalogo(int n) {
    final mxl = <int>[];
    final mid = <int>[];
    for (var i = 1; i <= n; i++) {
      final a = bytesDeTeste(300 + i, i);
      final b = bytesDeTeste(200 + i, i + 500);
      obras.add(
        Work(
          id: i,
          hash: 'Qm${i.toString().padLeft(6, '0')}abc',
          song: 'Música $i',
          title: '',
          composer: 'Compositor ${i % 3}',
          artist: '',
          genres: '',
          rating: null,
          nRatings: null,
          nViews: null,
          isDedup: false,
          license: '',
          level: 10 + i,
          levelWhy: '',
          mxl: Arquivo(
            shard: 0,
            off: mxl.length,
            len: a.length,
            crc: getCrc32(a),
          ),
          mid: Arquivo(
            shard: 0,
            off: mid.length,
            len: b.length,
            crc: getCrc32(b),
          ),
        ),
      );
      mxl.addAll(a);
      mid.addAll(b);
      conteudo[i] = (a, b);
    }
    arquivos = {
      _mxlShard: Uint8List.fromList(mxl),
      _midShard: Uint8List.fromList(mid),
    };
  }

  final List<Work> obras = [];
  final Map<int, (Uint8List, Uint8List)> conteudo = {};
  late final Map<String, Uint8List> arquivos;

  Manifest manifesto(Uri base) => Manifest(
    datasetVersion: 'teste-1',
    indexUrl: 'index.sqlite.gz',
    indexSha256: 'x',
    indexSize: 1,
    baseUrls: [base.resolve('dados/').toString()],
    mxlShards: const ['mxl-000.zip'],
    midShards: const ['mid-000.zip'],
    minAppVersion: 1,
  );
}

void main() {
  late Directory tmp;
  late ServidorFalso servidor;
  late String banco;
  late String pastaBaixados;
  late _Catalogo catalogo;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('fila_teste');
    banco = p.join(tmp.path, 'downloads.db');
    pastaBaixados = p.join(tmp.path, 'baixados');
    catalogo = _Catalogo(12);
    servidor = ServidorFalso(catalogo.arquivos);
    await servidor.iniciar();
  });

  tearDown(() async {
    await servidor.fechar();
    await tmp.delete(recursive: true);
  });

  Future<FilaDownload> abrir({int paralelos = 3, int tentativas = 3}) =>
      FilaDownload.abrir(
        caminhoBanco: banco,
        dirDestino: pastaBaixados,
        fetcher: Fetcher(timeout: const Duration(seconds: 5)),
        paralelos: paralelos,
        tentativas: tentativas,
        esperaBase: const Duration(milliseconds: 5),
      );

  Manifest manifesto() => catalogo.manifesto(servidor.base);

  test('baixa MXL e MIDI, com nomes legíveis e conteúdo conferido', () async {
    final fila = await abrir();
    expect(await fila.adicionar(catalogo.obras, manifest: manifesto()), 24);

    await fila.iniciar();

    final c = await fila.contagem();
    expect(c[Situacao.ok], 24);
    expect(c[Situacao.erro], 0);
    final itens = await fila.itens();
    final mxl = itens.firstWhere((i) => i.obraId == 3 && i.tipo == 'mxl');
    expect(p.basename(mxl.caminho), 'Compositor 0 - Música 3__Qm000003.mxl');
    expect(await File(mxl.caminho).readAsBytes(), catalogo.conteudo[3]!.$1);
    final mid = itens.firstWhere((i) => i.obraId == 3 && i.tipo == 'mid');
    expect(await File(mid.caminho).readAsBytes(), catalogo.conteudo[3]!.$2);
    await fila.fechar();
  });

  test('obra já na fila não entra de novo; sem MIDI, só o MXL', () async {
    final fila = await abrir();
    expect(await fila.adicionar(catalogo.obras, manifest: manifesto()), 24);
    expect(await fila.adicionar(catalogo.obras, manifest: manifesto()), 0);
    await fila.fechar();

    final outra = await abrir();
    final sem = [
      Work(
        id: 99,
        hash: 'Qmzz00000099',
        song: 'Só MXL',
        title: '',
        composer: '',
        artist: '',
        genres: '',
        rating: null,
        nRatings: null,
        nViews: null,
        isDedup: false,
        license: '',
        level: null,
        levelWhy: '',
        mxl: const Arquivo(shard: 0, off: 0, len: 1, crc: 0),
        mid: null,
      ),
    ];
    expect(await outra.adicionar(sem, manifest: manifesto(), mid: false), 1);
    expect(await outra.adicionar(sem, manifest: manifesto(), mid: true), 0);
    await outra.fechar();
  });

  test('erro passageiro (503) é refeito e acaba em ok', () async {
    servidor.regra = (req, n) async {
      if (n > 2) return false;
      req.response.statusCode = 503;
      await req.response.close();
      return true;
    };
    final fila = await abrir(paralelos: 1);
    await fila.adicionar(
      catalogo.obras.take(1),
      manifest: manifesto(),
      mid: false,
    );

    await fila.iniciar();

    final item = (await fila.itens()).single;
    expect(item.situacao, Situacao.ok);
    expect(item.tentativas, 3);
    expect(item.erro, isNull);
    expect(servidor.porCaminho[_mxlShard], 3);
    await fila.fechar();
  });

  test('erro definitivo (404) vira erro; tentarDeNovo recupera', () async {
    var faltando = true;
    servidor.regra = (req, n) async {
      if (!faltando) return false;
      req.response.statusCode = 404;
      await req.response.close();
      return true;
    };
    final fila = await abrir(paralelos: 1);
    await fila.adicionar(
      catalogo.obras.take(1),
      manifest: manifesto(),
      mid: false,
    );

    await fila.iniciar();

    final falha = (await fila.itens()).single;
    expect(falha.situacao, Situacao.erro);
    expect(falha.erro, contains('404'));
    expect(servidor.porCaminho[_mxlShard], 1, reason: '404 não repete');

    faltando = false;
    expect(await fila.tentarDeNovo(), 1);
    await fila.iniciar();
    expect((await fila.itens()).single.situacao, Situacao.ok);
    await fila.fechar();
  });

  test('fechar no meio do lote e reabrir: retoma sem baixar de novo', () async {
    servidor.atraso = const Duration(milliseconds: 30);
    final fila = await abrir(paralelos: 1);
    await fila.adicionar(
      catalogo.obras.take(6),
      manifest: manifesto(),
      mid: false,
    );

    final rodada = fila.iniciar();
    while ((await fila.contagem())[Situacao.ok]! < 3) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await fila.fechar(); // espera o arquivo em andamento terminar
    await rodada;

    final reaberta = await abrir(paralelos: 1);
    final antes = await reaberta.contagem();
    expect(antes[Situacao.ok], greaterThanOrEqualTo(3));
    expect(antes[Situacao.erro], 0);
    await reaberta.iniciar();

    expect((await reaberta.contagem())[Situacao.ok], 6);
    expect(
      servidor.pedidos.length,
      6,
      reason: 'cada arquivo pedido uma vez, nenhum refeito',
    );
    await reaberta.fechar();
  });

  test(
    'item que estava "baixando" quando o app fechou volta para a fila',
    () async {
      final fila = await abrir();
      await fila.adicionar(
        catalogo.obras.take(2),
        manifest: manifesto(),
        mid: false,
      );
      await fila.fechar();

      // Simula queda no meio de um download: a linha ficou "baixando".
      final db = await openDatabase(banco);
      await db.update('fila', {'situacao': 'baixando'});
      await db.close();

      final reaberta = await abrir();
      expect((await reaberta.contagem())[Situacao.aguardando], 2);
      await reaberta.iniciar();
      expect((await reaberta.contagem())[Situacao.ok], 2);
      await reaberta.fechar();
    },
  );

  test(
    'no máximo [paralelos] downloads ao mesmo tempo, e mais de um',
    () async {
      servidor.atraso = const Duration(milliseconds: 40);
      final fila = await abrir(paralelos: 3);
      await fila.adicionar(catalogo.obras, manifest: manifesto(), mid: false);

      await fila.iniciar();

      expect(servidor.pico, 3);
      expect((await fila.contagem())[Situacao.ok], 12);
      await fila.fechar();
    },
  );

  test('fila vazia: iniciar volta na hora', () async {
    final fila = await abrir();
    await fila.iniciar();
    expect((await fila.contagem())[Situacao.ok], 0);
    await fila.fechar();
  });
}
