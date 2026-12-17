// Passo 08: nivela cada obra de `dist/medidas.jsonl` e grava `dist/niveis.jsonl`,
// uma linha por obra (`lib/nivel_piano.dart`). Precisa de `dist/nivelar/escada.json`
// (rode `bin/gerar_escada.dart` antes).
//
//   cd tool/nivelar && dart run bin/nivelar.dart [--medidas ../../dist/medidas.jsonl]
//       [--escada ../../dist/nivelar/escada.json] [--saida ../../dist/niveis.jsonl]
//
// Uma obra com erro de medida vai para a saída com `"ok": false`, para que toda
// obra do passo 07 tenha uma linha aqui.
import 'dart:convert';
import 'dart:io';

import 'package:nivelar_piano/nivel_piano.dart';

Future<void> main(List<String> args) async {
  var medidas = '../../dist/medidas.jsonl';
  var escadaPath = '../../dist/nivelar/escada.json';
  var saida = '../../dist/niveis.jsonl';
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    String valor() {
      if (i + 1 >= args.length) _falha('`$a` pede um valor.');
      return args[++i];
    }

    switch (a) {
      case '--medidas':
        medidas = valor();
      case '--escada':
        escadaPath = valor();
      case '--saida':
        saida = valor();
      default:
        _falha('Argumento desconhecido: $a.');
    }
  }

  final json =
      jsonDecode(File(escadaPath).readAsStringSync()) as Map<String, Object?>;
  final escada = Escada.deJson(json);
  final v = json['versao'] as Map;
  final versao = 'escada ${v['escada']} · regra ${v['regra']}';

  final linhas = <String>[];
  final niveis = <int>[];
  var baixa = 0;
  var erros = 0;
  for (final l in File(medidas).readAsLinesSync()) {
    if (l.isEmpty) continue;
    final m = jsonDecode(l) as Map<String, Object?>;
    final peca = Peca.deMedidas(m);
    if (peca == null) {
      erros++;
      linhas.add(jsonEncode({'hash': m['hash'], 'ok': false}));
      continue;
    }
    final r = nivelarPeca(peca, escada);
    niveis.add(r.nivel);
    if (r.confianca == 'baixa') baixa++;
    linhas.add(
      jsonEncode({
        'hash': m['hash'],
        'ok': true,
        ...r.toJson(),
        'versao': versao,
      }),
    );
  }
  File(saida)
    ..createSync(recursive: true)
    ..writeAsStringSync('${linhas.join('\n')}\n');

  _resumo(niveis, baixa, erros, saida);
}

void _resumo(List<int> niveis, int baixa, int erros, String saida) {
  final ordenados = [...niveis]..sort();
  int pct(int x) => (100 * x / niveis.length).round();
  final faixas = <String>[];
  for (var ini = 1; ini <= 100; ini += 20) {
    final n = niveis.where((x) => x >= ini && x < ini + 20).length;
    faixas.add('$ini-${ini + 19}: $n (${pct(n)}%)');
  }
  stdout.writeln(
    'Niveis: ${niveis.length}; sem medida: $erros; confiança baixa: $baixa.',
  );
  stdout.writeln(
    'Mediana ${ordenados[ordenados.length ~/ 2]}; '
    'p90 ${ordenados[(ordenados.length * 0.9).floor()]}; '
    'no 91-100: ${niveis.where((x) => x >= 91).length} '
    '(${pct(niveis.where((x) => x >= 91).length)}%).',
  );
  stdout.writeln('Faixas: ${faixas.join(' | ')}.');
  stdout.writeln('Gravado em $saida.');
}

Never _falha(String mensagem) {
  stderr.writeln(mensagem);
  exit(2);
}
