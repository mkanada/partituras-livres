// Passo 07: mede cada obra de dist/piano.csv e grava dist/medidas.jsonl, uma
// linha por obra (`lib/medida_piano.dart`). Lê o MusicXML que o
// `tool/extrai_xml.py` descompactou, e o Verovio o abre (`loadMusic`).
//
//   cd tool/medir && dart run bin/medir_piano.dart [--csv ../../dist/piano.csv]
//       [--xml ../../dist/medir/musicxml] [--out ../../dist/medidas.jsonl] [--limite N]
//
// - Retomável: as obras que já estão no `--out` (ok ou erro) não são medidas de
//   novo. Para refazer, apague o arquivo.
// - Um erro numa obra vai para a linha dela (`"ok": false, "erro": …`), e a
//   passada segue.
// - `--limite N` mede só as N primeiras (para testar).
// - Precisa da `libverovio.so` do checkout ao lado (verovio_flutter_bridge,
//   bindings/dart) e dos dados do Verovio (verovio/data). Sem Flutter. Os
//   caminhos são relativos a tool/medir, onde o pubspec mora.
import 'dart:convert';
import 'dart:io';

import 'package:medir_piano/medida_piano.dart';
import 'package:verovio/verovio.dart';
import 'package:zywny_aprendizado/music_reading/music_toolkit.dart';

const _bridge = '../../../verovio_flutter_bridge/verovio';

Future<void> main(List<String> args) async {
  var csv = '../../dist/piano.csv';
  var xmlDir = '../../dist/medir/musicxml';
  var out = '../../dist/medidas.jsonl';
  int? limite;
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    String valor() {
      if (i + 1 >= args.length) _falha('`$a` pede um valor.');
      return args[++i];
    }
    switch (a) {
      case '--csv':
        csv = valor();
      case '--xml':
        xmlDir = valor();
      case '--out':
        out = valor();
      case '--limite':
        limite = int.tryParse(valor()) ?? _falha('`--limite` pede um número.');
      default:
        _falha('Argumento desconhecido: $a.');
    }
  }

  final hashes = <String>[];
  for (final linha in File(csv).readAsLinesSync().skip(1)) {
    if (linha.isEmpty) continue;
    hashes.add(linha.split(',').first);
  }
  final feitas = _jaFeitas(out);
  final fila = [for (final h in hashes) if (!feitas.contains(h)) h];
  final alvo = limite == null ? fila : fila.take(limite).toList();
  stdout.writeln('${hashes.length} obras em $csv; ${feitas.length} já medidas; '
      'medindo ${alvo.length}.');
  if (alvo.isEmpty) return;

  final tk = VerovioToolkit.withResourcePath(
    '$_bridge/data',
    libraryPath: '$_bridge/bindings/dart/libverovio.so',
  );
  final sink = File(out).openWrite(mode: FileMode.append);
  final inicio = DateTime.now();
  var ok = 0;
  var erros = 0;
  try {
    for (var i = 0; i < alvo.length; i++) {
      final h = alvo[i];
      final registro = _medirArquivo(tk, h, '$xmlDir/$h.musicxml');
      if (registro['ok'] == true) {
        ok++;
      } else {
        erros++;
      }
      sink.writeln(jsonEncode(registro));
      if ((i + 1) % 100 == 0) {
        await sink.flush();
        final s = DateTime.now().difference(inicio).inSeconds;
        stdout.writeln('${i + 1}/${alvo.length} em ${s}s (erros: $erros)');
      }
    }
  } finally {
    await sink.close();
    tk.dispose();
  }
  final s = DateTime.now().difference(inicio).inSeconds;
  stdout.writeln('Medidas: $ok; erros: $erros; tempo: ${s}s. Gravado em $out.');
}

/// Mede uma obra. Uma falha (o Verovio recusa, a leitura não fecha) vira o
/// registro de erro, e não para a passada.
Map<String, Object?> _medirArquivo(VerovioToolkit tk, String hash, String caminho) {
  try {
    final xml = File(caminho).readAsStringSync();
    final lida = loadMusic(tk, xml);
    // O andamento está escrito quando a partitura traz um `<tempo>` com `mm`
    // (metrônomo); sem ele, o Verovio usa o padrão e a velocidade não vale.
    final escrito = RegExp(r'<tempo\b[^>]*\bmm="').hasMatch(tk.getMEI()) &&
        lida.piece.tempoBpm != null;
    final medida = medirPeca(
      lida.piece,
      bpm: lida.piece.tempoBpm ?? kAndamentoPadrao,
      escrito: escrito,
    );
    return {'hash': hash, 'ok': true, ...medida};
  } on Object catch (e) {
    return {'hash': hash, 'ok': false, 'erro': '$e'};
  }
}

Set<String> _jaFeitas(String caminho) {
  final arquivo = File(caminho);
  if (!arquivo.existsSync()) return {};
  final feitas = <String>{};
  for (final linha in arquivo.readAsLinesSync()) {
    if (linha.isEmpty) continue;
    final m = RegExp(r'^\{"hash":"([^"]+)"').firstMatch(linha);
    if (m != null) feitas.add(m.group(1)!);
  }
  return feitas;
}

Never _falha(String mensagem) {
  stderr.writeln(mensagem);
  exit(2);
}
