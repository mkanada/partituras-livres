// Passo 08: gera `dist/nivelar/escada.json` a partir da escada do zywny-aprendizado
// (`lib/escada_zywny.dart`). Rode de novo quando a escada mudar.
//
//   cd tool/nivelar && dart run bin/gerar_escada.dart [--saida ../../dist/nivelar/escada.json]
//       [--amostra 30] [--semente 0] [--pesos pesos.json | --pesos zywny]
//
// `pesos.json` (passo 09) traz os pesos da carga calibrados com a referência;
// `--pesos zywny` usa os pesos originais do zywny.
import 'dart:convert';
import 'dart:io';

import 'package:nivelar_piano/escada_zywny.dart';

const _zywny = '../../../zywny-aprendizado';

Future<void> main(List<String> args) async {
  var saida = '../../dist/nivelar/escada.json';
  var amostra = kAmostraPadrao;
  var semente = 0;
  var pesos = 'pesos.json';
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    String valor() {
      if (i + 1 >= args.length) _falha('`$a` pede um valor.');
      return args[++i];
    }

    switch (a) {
      case '--saida':
        saida = valor();
      case '--amostra':
        amostra =
            int.tryParse(valor()) ?? _falha('`--amostra` pede um número.');
      case '--semente':
        semente =
            int.tryParse(valor()) ?? _falha('`--semente` pede um número.');
      case '--pesos':
        pesos = valor();
      default:
        _falha('Argumento desconhecido: $a.');
    }
  }

  final inicio = DateTime.now();
  final versao = _versaoDoZywny();
  stdout.writeln(
    'Escada do zywny: $versao. Gerando a curva ($amostra por subnível)…',
  );
  final calibracao = pesos == 'zywny'
      ? null
      : Map<String, Object?>.from(
          jsonDecode(File(pesos).readAsStringSync()) as Map,
        );
  final escada = construirEscada(
    escadaVersao: versao,
    amostra: amostra,
    semente: semente,
    calibracao: calibracao,
  );
  File(saida)
    ..createSync(recursive: true)
    ..writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(escada)}\n',
    );

  final recursos = escada['recursos'] as Map;
  final carga = escada['carga'] as List;
  stdout.writeln(
    '${recursos.length} recursos; ${(escada['figuras'] as Map).length} figuras; '
    '${(escada['armaduras'] as Map).length} armaduras; ${(escada['formulas'] as Map).length} fórmulas.',
  );
  stdout.writeln(
    'Carga (nível: pontuação): '
    '${[
      for (final l in [1, 20, 40, 60, 80, 100]) '$l: ${(carga[l - 1] as num).toStringAsFixed(1)}',
    ].join(', ')}.',
  );
  stdout.writeln(
    'Gravado em $saida (${DateTime.now().difference(inicio).inSeconds} s).',
  );
}

/// O hash curto do HEAD do zywny-aprendizado; `desconhecida` fora de um git.
String _versaoDoZywny() {
  final r = Process.runSync('git', [
    '-C',
    _zywny,
    'rev-parse',
    '--short',
    'HEAD',
  ]);
  return r.exitCode == 0 ? (r.stdout as String).trim() : 'desconhecida';
}

Never _falha(String mensagem) {
  stderr.writeln(mensagem);
  exit(2);
}
