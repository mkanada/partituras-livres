import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// Servidor HTTP de verdade, em localhost, para os testes de download.
///
/// Serve [arquivos] (caminho → bytes) e responde `Range` com `206` e
/// `Content-Range`, como o GitHub Releases. [ignorarRange] faz ele responder
/// `200` com o arquivo inteiro. [regra] roda antes de tudo: se devolver `true`,
/// ela mesma respondeu (para simular erro, queda ou outra faixa).
class ServidorFalso {
  ServidorFalso(this.arquivos);

  final Map<String, Uint8List> arquivos;

  /// Cada pedido como `caminho bytes=…` (ou `-` sem Range).
  final List<String> pedidos = [];

  /// Quantos pedidos cada caminho recebeu.
  final Map<String, int> porCaminho = {};

  /// Pico de pedidos atendidos ao mesmo tempo.
  int pico = 0;

  Duration atraso = Duration.zero;
  bool ignorarRange = false;

  /// Recebe o pedido e o número dele para o caminho (1 = primeiro).
  Future<bool> Function(HttpRequest req, int n)? regra;

  late HttpServer _servidor;
  int _ativos = 0;

  /// Base para montar URLs: `http://127.0.0.1:porta/`.
  Uri get base => Uri.parse('http://127.0.0.1:${_servidor.port}/');

  Future<void> iniciar() async {
    _servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _servidor.listen(_tratar);
  }

  Future<void> fechar() => _servidor.close(force: true);

  Future<void> _tratar(HttpRequest req) async {
    _ativos++;
    if (_ativos > pico) pico = _ativos;
    final caminho = req.uri.path;
    final n = porCaminho[caminho] = (porCaminho[caminho] ?? 0) + 1;
    final range = req.headers.value('range');
    pedidos.add('$caminho ${range ?? '-'}');
    try {
      if (atraso > Duration.zero) await Future<void>.delayed(atraso);
      if (regra != null && await regra!(req, n)) return;

      final dados = arquivos[caminho];
      if (dados == null) {
        req.response.statusCode = 404;
        await req.response.close();
        return;
      }
      final m = range == null || ignorarRange
          ? null
          : RegExp(r'bytes=(\d+)-(\d+)').firstMatch(range);
      if (m == null) {
        req.response
          ..statusCode = 200
          ..contentLength = dados.length
          ..add(dados);
      } else {
        final ini = int.parse(m.group(1)!);
        final fim = int.parse(m.group(2)!);
        req.response
          ..statusCode = 206
          ..headers.set('content-range', 'bytes $ini-$fim/${dados.length}')
          ..contentLength = fim - ini + 1
          ..add(dados.sublist(ini, fim + 1));
      }
      await req.response.close();
    } finally {
      _ativos--;
    }
  }
}

/// Bytes determinísticos de tamanho [n] (diferentes para cada [semente]).
Uint8List bytesDeTeste(int n, int semente) =>
    Uint8List.fromList(List.generate(n, (i) => (i * 31 + semente * 7) & 0xff));
