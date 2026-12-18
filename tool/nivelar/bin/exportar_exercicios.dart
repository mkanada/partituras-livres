// Passo 09: grava os componentes de cada exercício que a escada gera
// (`dist/nivelar/exercicios.jsonl`), para recalcular a curva de carga com
// outros pesos sem gerar tudo de novo (`calibrar.py`).
//
//   cd tool/nivelar && dart run bin/exportar_exercicios.dart [--saida ...]
//       [--amostra 30] [--semente 0]
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:nivelar_piano/escada_zywny.dart';
import 'package:nivelar_piano/nivel_piano.dart';
import 'package:zywny_aprendizado/sight_reading/sight_generator.dart';
import 'package:zywny_aprendizado/sight_reading/sight_steps.dart';

Future<void> main(List<String> args) async {
  var saida = '../../dist/nivelar/exercicios.jsonl';
  var amostra = kAmostraPadrao;
  var semente = 0;
  for (var i = 0; i < args.length; i += 2) {
    if (i + 1 >= args.length) _falha('`${args[i]}` pede um valor.');
    switch (args[i]) {
      case '--saida':
        saida = args[i + 1];
      case '--amostra':
        amostra = int.parse(args[i + 1]);
      case '--semente':
        semente = int.parse(args[i + 1]);
      default:
        _falha('Argumento desconhecido: ${args[i]}.');
    }
  }
  final linhas = <String>[];
  for (var lv = 1; lv <= kNivelMaximo; lv++) {
    for (final sub in sightSubsOf(lv)) {
      final step = sightStep(lv, sub);
      for (var s = 0; s < amostra; s++) {
        final ex = generateSight(step, Random(semente + lv * 1000 + sub * 100 + s));
        final j = pecaDeExercicio(ex).janelas.single;
        linhas.add(jsonEncode({'n': lv, 's': sub, 'c': j.componentes}));
      }
    }
  }
  File(saida)
    ..createSync(recursive: true)
    ..writeAsStringSync('${linhas.join('\n')}\n');
  stdout.writeln('${linhas.length} exercícios em $saida.');
}

Never _falha(String mensagem) {
  stderr.writeln(mensagem);
  exit(2);
}
