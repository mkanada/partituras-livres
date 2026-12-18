import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/download/fetcher.dart';
import 'package:path/path.dart' as p;

import 'support/servidor_falso.dart';

/// Roda [f] e devolve o erro que ela lançou (ou `null` se não lançou).
Future<Object?> _erroDe(Future<void> Function() f) async {
  try {
    await f();
    return null;
  } catch (e) {
    return e;
  }
}

void main() {
  late Directory tmp;
  late ServidorFalso servidor;
  late Uint8List dados;
  late Fetcher fetcher;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('fetcher_teste');
    dados = bytesDeTeste(1000, 1);
    servidor = ServidorFalso({'/f.zip': dados});
    await servidor.iniciar();
    fetcher = Fetcher(timeout: const Duration(seconds: 5));
  });

  tearDown(() async {
    fetcher.fechar();
    await servidor.fechar();
    await tmp.delete(recursive: true);
  });

  Trecho trecho({int inicio = 100, int tamanho = 200, int? crc}) => Trecho(
    url: servidor.base.resolve('f.zip'),
    inicio: inicio,
    tamanho: tamanho,
    crc: crc ?? getCrc32(dados.sublist(inicio, inicio + tamanho)),
  );

  String destino() => p.join(tmp.path, 'saida.bin');

  test(
    '206: pede só o trecho, confere o CRC e deixa o arquivo final',
    () async {
      await fetcher.baixar(trecho(), destino());

      expect(await File(destino()).readAsBytes(), dados.sublist(100, 300));
      expect(await File('${destino()}.parte').exists(), isFalse);
      expect(servidor.pedidos.single, '/f.zip bytes=100-299');
    },
  );

  test('200 (host ignorou o Range): aborta, não grava e não repete', () async {
    servidor.ignorarRange = true;
    final e = await _erroDe(() => fetcher.baixar(trecho(), destino()));

    expect(e, isA<DownloadException>());
    expect((e! as DownloadException).retentavel, isFalse);
    expect(await File(destino()).exists(), isFalse);
  });

  test('CRC errado: não grava e pode repetir', () async {
    final e = await _erroDe(() => fetcher.baixar(trecho(crc: 123), destino()));

    expect(e, isA<DownloadException>());
    expect((e! as DownloadException).retentavel, isTrue);
    expect(e.toString(), contains('CRC32'));
    expect(await File(destino()).exists(), isFalse);
    expect(await File('${destino()}.parte').exists(), isFalse);
  });

  test(
    'queda no meio do corpo: erro que pode repetir, sem arquivo pela metade',
    () async {
      servidor.regra = (req, n) async {
        req.response
          ..statusCode = 206
          ..headers.set('content-range', 'bytes 100-299/1000')
          ..contentLength = 200;
        // Escreve os cabeçalhos e metade do corpo, depois derruba a conexão.
        final socket = await req.response.detachSocket(writeHeaders: true);
        socket.add(dados.sublist(100, 150));
        await socket.flush();
        socket.destroy();
        return true;
      };
      final e = await _erroDe(() => fetcher.baixar(trecho(), destino()));

      expect(e, isA<DownloadException>());
      expect((e! as DownloadException).retentavel, isTrue);
      expect(await File(destino()).exists(), isFalse);
      expect(await File('${destino()}.parte').exists(), isFalse);
    },
  );

  test('503 pode repetir; 404 não', () async {
    servidor.regra = (req, n) async {
      req.response.statusCode = 503;
      await req.response.close();
      return true;
    };
    final e503 = await _erroDe(() => fetcher.baixar(trecho(), destino()));
    expect((e503! as DownloadException).retentavel, isTrue);

    servidor.regra = (req, n) async {
      req.response.statusCode = 404;
      await req.response.close();
      return true;
    };
    final e404 = await _erroDe(() => fetcher.baixar(trecho(), destino()));
    expect((e404! as DownloadException).retentavel, isFalse);
  });

  test('206 com outra faixa (Content-Range diferente): não repete', () async {
    servidor.regra = (req, n) async {
      req.response
        ..statusCode = 206
        ..headers.set('content-range', 'bytes 0-199/1000')
        ..contentLength = 200
        ..add(dados.sublist(0, 200));
      await req.response.close();
      return true;
    };
    final e = await _erroDe(() => fetcher.baixar(trecho(), destino()));

    expect((e! as DownloadException).retentavel, isFalse);
    expect(await File(destino()).exists(), isFalse);
  });
}
