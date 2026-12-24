import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:partituras_livres/catalog/abrir_catalogo.dart';
import 'package:partituras_livres/catalog/index_store.dart';
import 'package:partituras_livres/remote/manifest.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _fixture = 'test/fixtures/indice_teste.sqlite';
const _base = 'https://example.test/dados-v1/';

/// Um "servidor" com o manifest (na URL do GitHub) e o índice (em [_base]).
class _Servidor {
  _Servidor({required this.datasetVersion, required this.gz});

  String datasetVersion;
  final Uint8List gz;
  int pedidos = 0;

  String get sha => sha256.convert(gz).toString();

  String get manifestoJson => jsonEncode({
    'dataset_version': datasetVersion,
    'index': {'url': 'index.sqlite.gz', 'sha256': sha, 'size': gz.length},
    'base_urls': [_base],
    'shards': {'mxl': <String>[], 'mid': <String>[]},
    'min_app_version': 1,
  });

  http.Client get client => MockClient.streaming((req, _) async {
    pedidos++;
    if (req.url == manifestUri) {
      return http.StreamedResponse(
        Stream.value(utf8.encode(manifestoJson)),
        200,
      );
    }
    return http.StreamedResponse(
      Stream.value(gz),
      200,
      contentLength: gz.length,
    );
  });
}

/// Cliente que falha se alguém tentar usar a rede.
http.Client _semRede() => MockClient.streaming((req, _) async {
  throw StateError('a rede não devia ser usada: ${req.url}');
});

void main() {
  late Uint8List gz;
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    gz = Uint8List.fromList(gzip.encode(await File(_fixture).readAsBytes()));
  });

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('abrir_teste');
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  test('primeira abertura baixa, e as seguintes abrem sem rede', () async {
    final servidor = _Servidor(datasetVersion: 'teste-1', gz: gz);
    var progresso = 0;

    final primeira = await abrirCatalogoEm(
      tmp.path,
      onStatus: (_) {},
      onProgresso: (r, _) => progresso = r,
      client: servidor.client,
    );
    expect((await primeira.meta())['dataset_version'], 'teste-1');
    expect(progresso, gz.length);
    final pedidosAntes = servidor.pedidos;
    expect(pedidosAntes, greaterThan(0));

    // Agora sem rede nenhuma: tem de abrir só com o que está no disco.
    final segunda = await abrirCatalogoEm(
      tmp.path,
      onStatus: (_) {},
      onProgresso: (_, _) {},
      client: _semRede(),
    );
    expect((await segunda.meta())['works'], '12');
    expect((await segunda.search('dvorak')).length, 3);
  });

  test('primeira abertura sem rede: erro com a orientação', () async {
    await expectLater(
      abrirCatalogoEm(
        tmp.path,
        onStatus: (_) {},
        onProgresso: (_, _) {},
        client: MockClient.streaming(
          (_, _) async => throw Exception('sem rede (teste)'),
        ),
      ),
      throwsA(isA<CatalogoException>()),
    );
  });

  test('atualização: versão nova na rede é instalada e devolvida', () async {
    final servidor = _Servidor(datasetVersion: 'teste-1', gz: gz);
    await abrirCatalogoEm(
      tmp.path,
      onStatus: (_) {},
      onProgresso: (_, _) {},
      client: servidor.client,
    );

    servidor.datasetVersion = 'teste-2';
    final nova = await atualizarEm(
      tmp.path,
      onProgresso: (_, _) {},
      client: servidor.client,
    );

    expect(nova, isNotNull);
    expect((await nova!.meta())['works'], '12');
    // o índice instalado agora é o da versão nova do manifest
    final store = IndexStore(dir: tmp.path);
    final m = Manifest.fromJson(
      jsonDecode(servidor.manifestoJson) as Map<String, Object?>,
    );
    expect(await store.estaAtualizado(m), isTrue);
  });

  test('atualização com o catálogo antigo aberto: o novo é lido, e continua '
      'valendo depois de fechar o antigo', () async {
    final servidor = _Servidor(datasetVersion: 'teste-1', gz: gz);
    final antigo = await abrirCatalogoEm(
      tmp.path,
      onStatus: (_) {},
      onProgresso: (_, _) {},
      client: servidor.client,
    );

    // O índice da versão nova tem outro conteúdo.
    final outro = p.join(tmp.path, 'outro.sqlite');
    await File(_fixture).copy(outro);
    final db = await openDatabase(outro);
    await db.update(
      'meta',
      {'value': 'teste-2'},
      where: 'key = ?',
      whereArgs: ['dataset_version'],
    );
    await db.update('works', {'mxl_crc': 42}, where: 'id = 1');
    await db.close();
    final novo = _Servidor(
      datasetVersion: 'teste-2',
      gz: Uint8List.fromList(gzip.encode(await File(outro).readAsBytes())),
    );

    final cat = await atualizarEm(
      tmp.path,
      onProgresso: (_, _) {},
      client: novo.client,
    );
    expect((await cat!.meta())['dataset_version'], 'teste-2');
    await antigo.close(); // o app fecha o antigo ao trocar
    expect((await cat.worksByIds([1])).single.mxl!.crc, 42);
    await cat.close();
  });

  test('atualização: sem versão nova não faz nada', () async {
    final servidor = _Servidor(datasetVersion: 'teste-1', gz: gz);
    await abrirCatalogoEm(
      tmp.path,
      onStatus: (_) {},
      onProgresso: (_, _) {},
      client: servidor.client,
    );
    final pedidos = servidor.pedidos;

    final nova = await atualizarEm(
      tmp.path,
      onProgresso: (_, _) {},
      client: servidor.client,
    );

    expect(nova, isNull);
    expect(servidor.pedidos - pedidos, 1); // só o manifest
  });

  test('atualização offline: devolve null e a versão atual continua', () async {
    final servidor = _Servidor(datasetVersion: 'teste-1', gz: gz);
    await abrirCatalogoEm(
      tmp.path,
      onStatus: (_) {},
      onProgresso: (_, _) {},
      client: servidor.client,
    );

    final nova = await atualizarEm(
      tmp.path,
      onProgresso: (_, _) {},
      client: MockClient.streaming(
        (_, _) async => throw Exception('sem rede (teste)'),
      ),
    );

    expect(nova, isNull);
    final cat = await abrirCatalogoEm(
      tmp.path,
      onStatus: (_) {},
      onProgresso: (_, _) {},
      client: _semRede(),
    );
    expect((await cat.meta())['dataset_version'], 'teste-1');
  });

  test(
    'atualização que falha no download não estraga o índice instalado',
    () async {
      final servidor = _Servidor(datasetVersion: 'teste-1', gz: gz);
      await abrirCatalogoEm(
        tmp.path,
        onStatus: (_) {},
        onProgresso: (_, _) {},
        client: servidor.client,
      );
      final antigo = await File(p.join(tmp.path, 'index.sqlite')).readAsBytes();

      // Manifest novo, mas o índice responde 503.
      final quebrado = MockClient.streaming((req, _) async {
        if (req.url == manifestUri) {
          final j = jsonDecode(servidor.manifestoJson) as Map<String, Object?>;
          return http.StreamedResponse(
            Stream.value(
              utf8.encode(jsonEncode({...j, 'dataset_version': 'teste-9'})),
            ),
            200,
          );
        }
        return http.StreamedResponse(Stream.empty(), 503);
      });

      final nova = await atualizarEm(
        tmp.path,
        onProgresso: (_, _) {},
        client: quebrado,
      );

      expect(nova, isNull);
      expect(
        await File(p.join(tmp.path, 'index.sqlite')).readAsBytes(),
        antigo,
      );
    },
  );
}
