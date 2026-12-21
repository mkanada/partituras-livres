import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:partituras_livres/catalog/index_store.dart';
import 'package:partituras_livres/remote/manifest.dart';
import 'package:path/path.dart' as p;

const _fixture = 'test/fixtures/indice_teste.sqlite';
const _base = 'https://example.test/dados-v1/';

Manifest _manifesto({required Uint8List gz, String? sha}) => Manifest(
  datasetVersion: 'teste-1',
  indexUrl: 'index.sqlite.gz',
  indexSha256: sha ?? sha256.convert(gz).toString(),
  indexSize: gz.length,
  baseUrls: const [_base],
  mxlShards: const ['mxl-000.zip'],
  midShards: const ['mid-000.zip'],
  minAppVersion: 1,
);

/// Servidor falso: responde `Range` com 206 (ou ignora, com 200 se [ignorarRange]).
http.Client _servidor(
  Uint8List gz, {
  bool ignorarRange = false,
  List<String>? pedidos,
}) {
  return MockClient.streaming((req, _) async {
    pedidos?.add(req.headers['range'] ?? '-');
    final range = req.headers['range'];
    if (range != null && !ignorarRange) {
      final inicio = int.parse(
        RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!,
      );
      return http.StreamedResponse(
        Stream.value(gz.sublist(inicio)),
        206,
        contentLength: gz.length - inicio,
      );
    }
    return http.StreamedResponse(
      Stream.value(gz),
      200,
      contentLength: gz.length,
    );
  });
}

void main() {
  late Directory tmp;
  late Uint8List gz;
  late Uint8List sqlite;

  setUpAll(() async {
    sqlite = await File(_fixture).readAsBytes();
    gz = Uint8List.fromList(gzip.encode(sqlite));
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('indice_teste');
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  test(
    'instalação do zero: baixa, confere, descompacta e marca como atual',
    () async {
      final m = _manifesto(gz: gz);
      final store = IndexStore(dir: tmp.path, client: _servidor(gz));
      expect(await store.estaAtualizado(m), isFalse);

      int ultimo = -1;
      await store.instalar(m, onProgresso: (r, t) => ultimo = r);

      expect(ultimo, gz.length);
      expect(await File(store.caminho).readAsBytes(), sqlite);
      expect(await store.estaAtualizado(m), isTrue);
      expect(
        await File(p.join(tmp.path, 'index.sqlite.gz.parte')).exists(),
        isFalse,
      );
    },
  );

  test('retoma de onde parou com Range', () async {
    final m = _manifesto(gz: gz);
    final metade = gz.length ~/ 2;
    await File(p.join(tmp.path, 'index.sqlite.gz.parte'))
        .writeAsBytes(gz.sublist(0, metade));
    final pedidos = <String>[];
    final store = IndexStore(
      dir: tmp.path,
      client: _servidor(gz, pedidos: pedidos),
    );

    await store.instalar(m);

    expect(pedidos, ['bytes=$metade-']);
    expect(await File(store.caminho).readAsBytes(), sqlite);
  });

  test('servidor que ignora Range: recomeça do zero, sem corromper', () async {
    final m = _manifesto(gz: gz);
    await File(p.join(tmp.path, 'index.sqlite.gz.parte'))
        .writeAsBytes(gz.sublist(0, gz.length ~/ 3));
    final store = IndexStore(
      dir: tmp.path,
      client: _servidor(gz, ignorarRange: true),
    );

    await store.instalar(m);

    expect(await File(store.caminho).readAsBytes(), sqlite);
  });

  test('sha256 errado: falha, não instala e apaga o parcial', () async {
    final m = _manifesto(gz: gz, sha: '0' * 64);
    final store = IndexStore(dir: tmp.path, client: _servidor(gz));

    await expectLater(store.instalar(m), throwsA(isA<IndexException>()));

    expect(await File(store.caminho).exists(), isFalse);
    expect(
      await File(p.join(tmp.path, 'index.sqlite.gz.parte')).exists(),
      isFalse,
    );
    expect(await store.estaAtualizado(m), isFalse);
  });

  test(
    'erro HTTP: falha com a mensagem do status e mantém o índice antigo',
    () async {
      // Instala uma versão "antiga" primeiro.
      final antigo = _manifesto(gz: gz);
      final ok = IndexStore(dir: tmp.path, client: _servidor(gz));
      await ok.instalar(antigo);

      final novo = Manifest(
        datasetVersion: 'teste-2',
        indexUrl: 'index.sqlite.gz',
        indexSha256: antigo.indexSha256,
        indexSize: gz.length,
        baseUrls: const [_base],
        mxlShards: const [],
        midShards: const [],
        minAppVersion: 1,
      );
      final quebrado = IndexStore(
        dir: tmp.path,
        client: MockClient.streaming(
          (_, _) async => http.StreamedResponse(Stream.empty(), 503),
        ),
      );

      await expectLater(
        quebrado.instalar(novo),
        throwsA(
          isA<IndexException>().having(
            (e) => e.message,
            'msg',
            contains('503'),
          ),
        ),
      );
      // O índice antigo continua no lugar.
      expect(await File(ok.caminho).readAsBytes(), sqlite);
      expect(await ok.estaAtualizado(antigo), isTrue);
      expect(await ok.estaAtualizado(novo), isFalse);
    },
  );

  test('estado corrompido não quebra: trata como não instalado', () async {
    final m = _manifesto(gz: gz);
    final store = IndexStore(dir: tmp.path, client: _servidor(gz));
    await store.instalar(m);
    await File(p.join(tmp.path, 'index_estado.json')).writeAsString('{ruim');
    expect(await store.estaAtualizado(m), isFalse);
  });
}
