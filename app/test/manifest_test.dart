import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:partituras_livres/remote/manifest.dart';
import 'package:path/path.dart' as p;

const _json = '''
{
  "dataset_version": "pdmx-v9-piano-1",
  "index": {"url": "index.sqlite.gz", "sha256": "abc", "size": 1359308},
  "base_urls": ["https://github.com/mkanada/partituras-livres/releases/download/dados-v1/"],
  "shards": {"mxl": ["mxl-000.zip"], "mid": ["mid-000.zip"]},
  "min_app_version": 1
}
''';

http.Client _offline() =>
    MockClient((_) async => throw Exception('sem rede (teste)'));

void main() {
  group('Manifest', () {
    test('lê os campos e monta a URL do índice', () {
      final m = Manifest.fromJson(jsonDecode(_json) as Map<String, Object?>);
      expect(m.datasetVersion, 'pdmx-v9-piano-1');
      expect(m.indexSha256, 'abc');
      expect(m.indexSize, 1359308);
      expect(m.mxlShards, ['mxl-000.zip']);
      expect(m.midShards, ['mid-000.zip']);
      expect(
        m.indexUri.toString(),
        'https://github.com/mkanada/partituras-livres/releases/download/dados-v1/index.sqlite.gz',
      );
    });

    test('recusa dados que pedem um app mais novo', () {
      final m = Manifest.fromJson({
        ...jsonDecode(_json) as Map<String, Object?>,
        'min_app_version': appDataVersion + 1,
      });
      expect(m.checkAppVersion, throwsA(isA<ManifestException>()));
    });

    test('JSON com campo faltando vira ManifestException', () {
      expect(
        () => Manifest.fromJson({'dataset_version': 'x'}),
        throwsA(isA<ManifestException>()),
      );
    });
  });

  group('ManifestService', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('manifest_teste');
    });

    tearDown(() async {
      await tmp.delete(recursive: true);
    });

    test('com rede: lê o manifest e guarda uma cópia', () async {
      final svc = ManifestService(
        dir: tmp.path,
        client: MockClient((_) async => http.Response(_json, 200)),
      );
      final r = await svc.carregar();
      expect(r.daRede, isTrue);
      expect(r.manifest.datasetVersion, 'pdmx-v9-piano-1');
      expect(
        await File(p.join(tmp.path, 'manifest.json')).readAsString(),
        _json,
      );
    });

    test('sem rede: usa a cópia guardada', () async {
      await File(p.join(tmp.path, 'manifest.json')).writeAsString(_json);
      final r = await ManifestService(
        dir: tmp.path,
        client: _offline(),
      ).carregar();
      expect(r.daRede, isFalse);
      expect(r.manifest.datasetVersion, 'pdmx-v9-piano-1');
    });

    test('sem rede e sem cópia: erro com a orientação', () async {
      await expectLater(
        ManifestService(dir: tmp.path, client: _offline()).carregar(),
        throwsA(
          isA<ManifestException>().having(
            (e) => e.message,
            'msg',
            contains('Conecte-se'),
          ),
        ),
      );
    });

    test('HTTP de erro cai na cópia guardada, sem sobrescrevê-la', () async {
      await File(p.join(tmp.path, 'manifest.json')).writeAsString(_json);
      final r = await ManifestService(
        dir: tmp.path,
        client: MockClient((_) async => http.Response('oops', 500)),
      ).carregar();
      expect(r.daRede, isFalse);
      expect(
        await File(p.join(tmp.path, 'manifest.json')).readAsString(),
        _json,
      );
    });
  });
}
