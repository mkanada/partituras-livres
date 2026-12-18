import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// Versão do formato de dados que este app sabe ler (`min_app_version`).
const int appDataVersion = 1;

/// Onde o manifest publicado fica (passo 11): branch `main`, sempre atual.
final Uri manifestUri = Uri.parse(
  'https://raw.githubusercontent.com/mkanada/partituras-livres/main/manifest.json',
);

class ManifestException implements Exception {
  final String message;
  ManifestException(this.message);

  @override
  String toString() => message;
}

/// O `manifest.json` (passos 04 e 10): a versão dos dados, o índice e as fatias.
class Manifest {
  final String datasetVersion;

  /// Relativo a [baseUrls]: `index.sqlite.gz`.
  final String indexUrl;
  final String indexSha256;
  final int indexSize;
  final List<String> baseUrls;
  final List<String> mxlShards;
  final List<String> midShards;
  final int minAppVersion;

  const Manifest({
    required this.datasetVersion,
    required this.indexUrl,
    required this.indexSha256,
    required this.indexSize,
    required this.baseUrls,
    required this.mxlShards,
    required this.midShards,
    required this.minAppVersion,
  });

  factory Manifest.fromJson(Map<String, Object?> json) {
    try {
      final index = json['index'] as Map<String, Object?>;
      final shards = json['shards'] as Map<String, Object?>;
      final m = Manifest(
        datasetVersion: json['dataset_version'] as String,
        indexUrl: index['url'] as String,
        indexSha256: index['sha256'] as String,
        indexSize: index['size'] as int,
        baseUrls: [for (final u in json['base_urls'] as List) u as String],
        mxlShards: [for (final s in shards['mxl'] as List) s as String],
        midShards: [for (final s in shards['mid'] as List) s as String],
        minAppVersion: json['min_app_version'] as int,
      );
      if (m.baseUrls.isEmpty) {
        throw ManifestException('manifest.json sem base_urls.');
      }
      return m;
    } on TypeError {
      throw ManifestException('manifest.json com formato inesperado.');
    }
  }

  /// Onde baixar o índice: a primeira base mais o nome relativo.
  Uri get indexUri => Uri.parse(baseUrls.first).resolve(indexUrl);

  /// Recusa dados que exigem um app mais novo.
  void checkAppVersion() {
    if (minAppVersion > appDataVersion) {
      throw ManifestException(
        'Estes dados pedem uma versão mais nova do app. Atualize o app.',
      );
    }
  }
}

/// Lê o manifest da rede e guarda uma cópia; sem rede, usa a cópia guardada.
class ManifestService {
  ManifestService({
    required this.dir,
    http.Client? client,
    this.timeout = const Duration(seconds: 8),
  }) : _clientePedido = client;

  final String dir;
  final http.Client? _clientePedido;
  final Duration timeout;

  /// Criado só quando há rede a usar: a cópia guardada não precisa dele.
  http.Client? _cliente;
  http.Client get _client => _clientePedido ?? (_cliente ??= http.Client());

  File get _cache => File(p.join(dir, 'manifest.json'));

  /// Devolve o manifest e se ele veio da rede (`false` = cópia guardada).
  Future<({Manifest manifest, bool daRede})> carregar() async {
    String? texto;
    try {
      final resp = await _client.get(manifestUri).timeout(timeout);
      if (resp.statusCode == 200) texto = utf8.decode(resp.bodyBytes);
    } catch (_) {
      texto = null; // sem rede ou tempo esgotado: cai na cópia guardada
    }
    if (texto != null) {
      final m = _ler(texto);
      await _gravar(texto);
      return (manifest: m, daRede: true);
    }
    if (!await _cache.exists()) {
      throw ManifestException(
        'Sem conexão e nenhum catálogo baixado ainda. Conecte-se à internet para começar.',
      );
    }
    return (manifest: _ler(await _cache.readAsString()), daRede: false);
  }

  /// A cópia guardada, sem rede; `null` se não há ou se não serve.
  Future<Manifest?> lerCache() async {
    if (!await _cache.exists()) return null;
    try {
      return _ler(await _cache.readAsString());
    } on ManifestException {
      return null;
    }
  }

  Manifest _ler(String texto) {
    final Object? json;
    try {
      json = jsonDecode(texto);
    } on FormatException {
      throw ManifestException('manifest.json não é um JSON válido.');
    }
    if (json is! Map<String, Object?>) {
      throw ManifestException('manifest.json com formato inesperado.');
    }
    final m = Manifest.fromJson(json);
    m.checkAppVersion();
    return m;
  }

  Future<void> _gravar(String texto) async {
    await Directory(dir).create(recursive: true);
    final tmp = File('${_cache.path}.tmp');
    await tmp.writeAsString(texto, flush: true);
    await tmp.rename(_cache.path);
  }
}
