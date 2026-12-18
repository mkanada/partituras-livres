import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;

/// Um arquivo dentro de uma fatia ZIP "store" (passos 03 e 04): a fatia, o
/// deslocamento dos dados, o tamanho e o CRC32 conferido no fim.
class Trecho {
  const Trecho({
    required this.url,
    required this.inicio,
    required this.tamanho,
    required this.crc,
  });

  final Uri url;
  final int inicio;
  final int tamanho;
  final int crc;
}

class DownloadException implements Exception {
  DownloadException(this.message, {this.retentavel = true});

  final String message;

  /// Se repetir a tentativa pode resolver: queda, tempo esgotado, 5xx e CRC
  /// errado sim. Host que ignora o `Range` e 404 não.
  final bool retentavel;

  @override
  String toString() => message;
}

/// Baixa um [Trecho] com `Range` (D3, D4) e grava o arquivo pronto.
///
/// Só aceita `206` com o tamanho e o CRC32 pedidos. Um `200` quer dizer que o
/// host ignorou o `Range`: a resposta é descartada logo no início, para não
/// baixar a fatia inteira (centenas de MB).
class Fetcher {
  Fetcher({http.Client? client, this.timeout = const Duration(seconds: 60)})
    : _clientePedido = client;

  final http.Client? _clientePedido;
  http.Client? _cliente;
  http.Client get _client => _clientePedido ?? (_cliente ??= http.Client());

  /// Tempo máximo sem receber dados (vale para a resposta e para cada bloco).
  final Duration timeout;

  /// Grava o trecho em [destino]: primeiro em `destino.parte`, depois troca
  /// (rename) pelo nome final. Se falhar, não deixa arquivo pela metade.
  Future<void> baixar(Trecho t, String destino) async {
    final bytes = await _buscar(t);
    final parte = File('$destino.parte');
    try {
      await parte.writeAsBytes(bytes, flush: true);
      await parte.rename(destino);
    } catch (_) {
      if (await parte.exists()) await parte.delete();
      rethrow;
    }
  }

  Future<Uint8List> _buscar(Trecho t) async {
    final nome = t.url.pathSegments.isEmpty ? '' : t.url.pathSegments.last;
    final fim = t.inicio + t.tamanho - 1;
    final req = http.Request('GET', t.url)
      ..headers['range'] = 'bytes=${t.inicio}-$fim';

    final http.StreamedResponse resp;
    try {
      resp = await _client.send(req).timeout(timeout);
    } on Exception catch (e) {
      throw DownloadException('Sem conexão ou tempo esgotado ($nome): $e');
    }

    if (resp.statusCode == 200) {
      await _descartar(resp);
      throw DownloadException(
        'O servidor ignorou o Range de $nome (HTTP 200). Não baixo a fatia inteira.',
        retentavel: false,
      );
    }
    if (resp.statusCode != 206) {
      await _descartar(resp);
      final s = resp.statusCode;
      throw DownloadException(
        'HTTP $s ao baixar $nome.',
        retentavel: s >= 500 || s == 408 || s == 429,
      );
    }
    final faixa = resp.headers['content-range'];
    if (faixa != null && !_faixaCerta(faixa, t.inicio, fim)) {
      await _descartar(resp);
      throw DownloadException(
        'O servidor devolveu outra faixa de $nome ($faixa).',
        retentavel: false,
      );
    }

    final corpo = BytesBuilder(copy: false);
    try {
      // Para ao passar do tamanho pedido: a conexão fecha e nada mais chega.
      await for (final bloco in resp.stream.timeout(timeout)) {
        corpo.add(bloco);
        if (corpo.length > t.tamanho) break;
      }
    } on Exception catch (e) {
      throw DownloadException('Download de $nome interrompido: $e');
    }
    if (corpo.length != t.tamanho) {
      throw DownloadException(
        'Tamanho de $nome: veio ${corpo.length} bytes, esperado ${t.tamanho}.',
      );
    }
    final dados = corpo.takeBytes();
    if (getCrc32(dados) != t.crc) {
      throw DownloadException('CRC32 de $nome não confere.');
    }
    return dados;
  }

  static bool _faixaCerta(String cabecalho, int inicio, int fim) {
    final m = RegExp(r'^bytes (\d+)-(\d+)/').firstMatch(cabecalho.trim());
    if (m == null) return false;
    return int.parse(m.group(1)!) == inicio && int.parse(m.group(2)!) == fim;
  }

  /// Fecha a resposta sem ler o corpo (a conexão cai, sem baixar o resto).
  static Future<void> _descartar(http.StreamedResponse resp) async {
    await resp.stream.listen((_) {}).cancel();
  }

  void fechar() {
    _cliente?.close();
    _cliente = null;
  }
}
