// Passo 08, "Pronto quando": todo exercício que a escada gera para o nível N
// tem de sair nivelado em N ± 5. Gera os exercícios de cada nível com sementes
// que não são as da curva (que usa 0 a 29 por subnível), e nivela cada um com o
// mesmo código das músicas (`lib/nivel_piano.dart`).
//
//   cd tool/nivelar && dart run bin/verificar_escada.dart [--escada ../../dist/nivelar/escada.json]
//       [--amostra 30] [--tolerancia 5] [--tolerancia-alta 10]
//
// A tolerância é de ±5 até o nível 60 e de ±10 acima (decisão do passo 08: nos
// níveis 79 a 89 e 91 a 100 a escada não tem recurso medível novo).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:nivelar_piano/escada_zywny.dart';
import 'package:nivelar_piano/nivel_piano.dart';
import 'package:zywny_aprendizado/sight_reading/sight_generator.dart';
import 'package:zywny_aprendizado/sight_reading/sight_steps.dart';

/// As sementes de verificação começam aqui: longe das de 0 a 29 da curva.
const int _semente = 500000;

Future<void> main(List<String> args) async {
  var escadaPath = '../../dist/nivelar/escada.json';
  var amostra = kAmostraPadrao;
  var tolerancia = 5;
  var toleranciaAlta = 10;
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    String valor() {
      if (i + 1 >= args.length) _falha('`$a` pede um valor.');
      return args[++i];
    }

    switch (a) {
      case '--escada':
        escadaPath = valor();
      case '--amostra':
        amostra =
            int.tryParse(valor()) ?? _falha('`--amostra` pede um número.');
      case '--tolerancia':
        tolerancia =
            int.tryParse(valor()) ?? _falha('`--tolerancia` pede um número.');
      case '--tolerancia-alta':
        toleranciaAlta =
            int.tryParse(valor()) ??
            _falha('`--tolerancia-alta` pede um número.');
      default:
        _falha('Argumento desconhecido: $a.');
    }
  }

  final json =
      jsonDecode(File(escadaPath).readAsStringSync()) as Map<String, Object?>;
  final escada = Escada.deJson(json);
  final versao = json['versao'] as Map;
  stdout.writeln(
    'Escada ${versao['escada']}, regra ${versao['regra']}; '
    '$amostra exercícios por subnível, sementes a partir de $_semente.',
  );

  var total = 0;
  var dentro = 0;
  final fora = <String>[];
  final desvios = <int>[];
  for (var lv = 1; lv <= kNivelMaximo; lv++) {
    var dentroDoNivel = 0;
    var totalDoNivel = 0;
    var minimo = kNivelMaximo;
    var maximo = 1;
    for (final sub in sightSubsOf(lv)) {
      final step = sightStep(lv, sub);
      for (var s = 0; s < amostra; s++) {
        final ex = generateSight(
          step,
          Random(_semente + lv * 1000 + sub * 100 + s),
        );
        final r = nivelarPeca(pecaDeExercicio(ex), escada);
        final nivel = r.nivel;
        totalDoNivel++;
        final desvio = nivel - lv;
        desvios.add(desvio);
        if (desvio.abs() <= (lv <= 60 ? tolerancia : toleranciaAlta)) {
          dentroDoNivel++;
        } else if (fora.length < 60) {
          fora.add(
            '${step.name} semente $s: nivelado em $nivel '
            '(${r.motivo}; pisos ${r.pisos}; constantes ${r.constantes})',
          );
        }
        minimo = min(minimo, nivel);
        maximo = max(maximo, nivel);
      }
    }
    total += totalDoNivel;
    dentro += dentroDoNivel;
    if (dentroDoNivel < totalDoNivel) {
      stdout.writeln(
        'nível $lv: $dentroDoNivel de $totalDoNivel dentro '
        '(saíram entre $minimo e $maximo)',
      );
    }
  }

  desvios.sort();
  final pct = (100 * dentro / total).toStringAsFixed(1);
  stdout.writeln(
    '\nDentro de ±$tolerancia (até o 60) e ±$toleranciaAlta (acima): $dentro de $total ($pct%).',
  );
  stdout.writeln(
    'Desvio (nível nivelado − nível do exercício): '
    'mediana ${desvios[desvios.length ~/ 2]}, '
    'p5 ${desvios[(desvios.length * 0.05).floor()]}, '
    'p95 ${desvios[(desvios.length * 0.95).floor()]}.',
  );
  if (fora.isNotEmpty) {
    stdout.writeln('\nPrimeiros fora da faixa:');
    for (final f in fora.take(20)) {
      stdout.writeln('  $f');
    }
  }
  exitCode = dentro == total ? 0 : 1;
}

Never _falha(String mensagem) {
  stderr.writeln(mensagem);
  exit(2);
}
