import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../diag/diag_log.dart';
import '../remote/manifest.dart';

/// Progresso do download: bytes recebidos e total.
typedef ProgressoIndice = void Function(int recebidos, int total);

class IndexException implements Exception {
  final String message;
  IndexException(this.message);

  @override
  String toString() => message;
}

/// Guarda o `index.sqlite` (D5) na pasta do app.
///
/// O download do `.gz` retoma de onde parou (`Range`), é conferido por sha256 e
/// descompactado para um arquivo novo; só então troca o índice antigo (rename,
/// atômico). Se algo falhar, o índice que já estava instalado continua valendo.
class IndexStore {
  IndexStore({required this.dir, http.Client? client})
    : _clientePedido = client;

  final String dir;
  final http.Client? _clientePedido;
  http.Client? _cliente;
  http.Client get _client => _clientePedido ?? (_cliente ??= http.Client());

  /// O banco pronto para abrir.
  String get caminho => p.join(dir, 'index.sqlite');

  File get _parcial => File(p.join(dir, 'index.sqlite.gz.parte'));
  File get _descompactado => File(p.join(dir, 'index.sqlite.novo'));
  File get _estado => File(p.join(dir, 'index_estado.json'));

  /// Já há um índice instalado desta versão dos dados? Não usa a rede.
  Future<bool> estaAtualizado(Manifest m) async {
    if (!await File(caminho).exists() || !await _estado.exists()) return false;
    final Object? e;
    try {
      e = jsonDecode(await _estado.readAsString());
    } on FormatException {
      return false;
    }
    return e is Map &&
        e['sha256'] == m.indexSha256 &&
        e['dataset_version'] == m.datasetVersion;
  }

  /// Baixa, confere e instala o índice do [m]. Lança [IndexException] ou erro de rede.
  Future<void> instalar(Manifest m, {ProgressoIndice? onProgresso}) async {
    await Directory(dir).create(recursive: true);
    await DiagLog.medir(
      'baixar índice (${m.indexSize} bytes)',
      () => _baixar(m, onProgresso),
    );
    await DiagLog.medir('conferir índice (sha256)', () => _conferir(m));
    await DiagLog.medir('descompactar índice', _descompactar);
    await _descompactado.rename(caminho);
    await _estado.writeAsString(
      jsonEncode({
        'dataset_version': m.datasetVersion,
        'sha256': m.indexSha256,
      }),
    );
    await _parcial.delete();
  }

  Future<void> _baixar(Manifest m, ProgressoIndice? onProgresso) async {
    var feitos = await _parcial.exists() ? await _parcial.length() : 0;
    if (feitos > m.indexSize) {
      await _parcial.delete();
      feitos = 0;
    }
    if (feitos == m.indexSize) {
      onProgresso?.call(feitos, m.indexSize);
      return;
    }

    final req = http.Request('GET', m.indexUri);
    if (feitos > 0) req.headers['range'] = 'bytes=$feitos-';
    final resp = await _client.send(req);
    DiagLog.log(
      'download',
      'índice: HTTP ${resp.statusCode}, '
          '${feitos > 0 ? 'pedido a partir de $feitos' : 'do começo'}',
    );

    // 206: o servidor atendeu o Range, então continua do ponto. 200: mandou tudo
    // de novo (ignorou o Range), então recomeça do zero.
    final FileMode modo;
    if (resp.statusCode == 206 && feitos > 0) {
      modo = FileMode.append;
    } else if (resp.statusCode == 200) {
      if (feitos > 0) {
        DiagLog.log('download', 'servidor ignorou o Range; recomeçando');
      }
      feitos = 0;
      modo = FileMode.write;
    } else {
      await resp.stream.drain<void>();
      throw IndexException(
        'Não foi possível baixar o catálogo (HTTP ${resp.statusCode}).',
      );
    }

    final saida = _parcial.openWrite(mode: modo);
    try {
      await for (final bloco in resp.stream) {
        saida.add(bloco);
        feitos += bloco.length;
        onProgresso?.call(feitos, m.indexSize);
      }
    } finally {
      // Se a conexão cair no meio, o parcial fica e a próxima tentativa retoma.
      await saida.close();
      DiagLog.log(
        'download',
        'índice: parou em $feitos de ${m.indexSize} bytes',
      );
    }
  }

  Future<void> _conferir(Manifest m) async {
    final tamanho = await _parcial.length();
    final digest = await sha256.bind(_parcial.openRead()).first;
    if (tamanho != m.indexSize || digest.toString() != m.indexSha256) {
      await _parcial.delete();
      throw IndexException(
        'O catálogo baixado não confere (tamanho ou sha256). Tente de novo.',
      );
    }
  }

  Future<void> _descompactar() async {
    await _parcial
        .openRead()
        .transform(gzip.decoder)
        .pipe(_descompactado.openWrite());
    final raf = await _descompactado.open();
    final cabecalho = await raf.read(16);
    await raf.close();
    if (ascii.decode(cabecalho, allowInvalid: true) !=
        'SQLite format 3\u0000') {
      await _descompactado.delete();
      throw IndexException('O catálogo descompactado não é um banco SQLite.');
    }
  }
}
