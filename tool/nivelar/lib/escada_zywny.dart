// Passo 08: a escada do zywny-aprendizado, lida pelo próprio código dele. Nada
// aqui é copiado à mão: a tabela de recursos sai de `sightSteps` (o `unlocked`
// de cada passo), as figuras, armaduras e fórmulas das receitas, e os limites
// da mão de `SightHandLimits`. A curva de carga sai de exercícios gerados por
// `generateSight`, com sementes fixas.
//
// Quando a escada muda (um ingrediente novo, um limite diferente), basta gerar
// de novo (`bin/gerar_escada.dart`): o `escada.json` grava a versão do zywny.
import 'dart:math';

import 'package:zywny_aprendizado/course/score/key_signature.dart';
import 'package:zywny_aprendizado/sight_reading/sight_difficulty.dart';
import 'package:zywny_aprendizado/sight_reading/sight_features.dart';
import 'package:zywny_aprendizado/sight_reading/sight_generator.dart';
import 'package:zywny_aprendizado/sight_reading/sight_steps.dart';

import 'nivel_piano.dart';

/// Exercícios por subnível na curva de carga.
const int kAmostraPadrao = 30;

/// O percentil da pontuação de cada nível que vai para a curva de carga. É o
/// alto de propósito: o piso de carga é o menor nível que *consegue* exigir
/// aquela pontuação, e um nível exige o que a maioria dos seus exercícios não
/// passa (o percentil 50 deixava exercícios do topo de cada nível subirem).
const double kPercentilCarga = 0.9;

/// Tiques por unidade de `SightStep.durations`: a figura de 16 unidades é a
/// semibreve, 192 tiques (48 por semínima), então uma unidade vale 12.
const int kTiquesPorUnidade = 12;

/// A escada inteira, como o `escada.json` a grava. [escadaVersao] é a versão
/// do zywny (o hash do git), para o resultado dizer de qual escada veio.
/// [semente] desloca as sementes da curva: a verificação usa outra.
Map<String, Object?> construirEscada({
  required String escadaVersao,
  int amostra = kAmostraPadrao,
  int semente = 0,
  Map<String, Object?>? calibracao,
}) {
  final recursos = <String, int>{};
  final figuras = <int, int>{};
  final armaduras = <int, int>{};
  final formulas = <String, int>{};
  final abertura = <int, int>{};
  final polifonia = <int, int>{};

  // `sightSteps` vem em ordem de nível: a primeira vez que um valor aparece é o
  // nível em que ele é liberado.
  for (final step in sightSteps) {
    final lv = step.level;
    for (final f in step.unlocked) {
      recursos.putIfAbsent(f.name, () => lv);
    }
    final recipe = step.recipe;
    final tiques = recipe != null
        ? recipe.figures
        : {for (final d in step.durations) d * kTiquesPorUnidade};
    for (final t in tiques) {
      figuras.putIfAbsent(t, () => lv);
    }
    for (final k in recipe?.keys ?? [step.tonic]) {
      armaduras.putIfAbsent(KeySignature.parse(k).fifths.abs(), () => lv);
    }
    for (final m in recipe?.meters ?? [step.timeSignature]) {
      formulas.putIfAbsent(m, () => lv);
    }
    abertura.putIfAbsent(step.hand.maxSpan, () => lv);
    polifonia.putIfAbsent(step.hand.maxTones, () => lv);
  }

  // Passo 09: sem calibração valem os pesos do zywny, o percentil padrão e os
  // dois limites da mão ligados.
  final pesos = <String, double>{
    ..._pesosDoZywny(),
    if (calibracao != null)
      for (final e in (calibracao['pesos'] as Map).entries)
        e.key as String: (e.value as num).toDouble(),
  };
  final percentil =
      (calibracao?['percentil_carga'] as num?)?.toDouble() ?? kPercentilCarga;
  final saltoChave = (calibracao?['salto'] as String?) ?? 'salto';
  final carga = _curvaDeCarga(
    amostra: amostra,
    semente: semente,
    pesos: pesos,
    percentil: percentil,
    saltoChave: saltoChave,
  );

  return {
    'versao': {
      'escada': escadaVersao,
      'regra': kRegraNivel,
      'amostra': amostra,
      'semente': semente,
      'calibracao': calibracao != null,
      'percentil_carga': percentil,
    },
    'recursos': recursos,
    'figuras': {for (final e in figuras.entries) '${e.key}': e.value},
    'armaduras': {for (final e in armaduras.entries) '${e.key}': e.value},
    'formulas': formulas,
    'abertura': {for (final e in abertura.entries) '${e.key}': e.value},
    'polifonia': {for (final e in polifonia.entries) '${e.key}': e.value},
    'carga': [for (final c in carga) double.parse(c.toStringAsFixed(3))],
    'pesos': pesos,
    'salto': saltoChave,
    'limites': {
      'abertura': calibracao?['limite_abertura'] ?? true,
      'polifonia': calibracao?['limite_polifonia'] ?? true,
    },
  };
}

/// A curva de carga: para cada nível, um percentil da pontuação dos exercícios
/// gerados (todos os subníveis do nível), em ordem crescente (o máximo até
/// aqui), para que a inversa seja uma função.
List<double> _curvaDeCarga({
  required int amostra,
  required int semente,
  required Map<String, double> pesos,
  required double percentil,
  required String saltoChave,
}) {
  final curva = <double>[];
  var acumulado = 0.0;
  for (var lv = 1; lv <= kNivelMaximo; lv++) {
    final pontos = <double>[];
    for (final sub in sightSubsOf(lv)) {
      final step = sightStep(lv, sub);
      for (var s = 0; s < amostra; s++) {
        final rng = Random(semente + lv * 1000 + sub * 100 + s);
        pontos.add(
          pontosDosComponentes(
            pecaDeExercicio(generateSight(step, rng)).janelas.single.componentes,
            pesos,
            saltoChave: saltoChave,
          ),
        );
      }
    }
    acumulado = max(acumulado, _percentil(pontos, percentil));
    curva.add(acumulado);
  }
  return curva;
}

double _percentil(List<double> valores, double p) {
  final ordenados = [...valores]..sort();
  final posto = (p * ordenados.length).ceil() - 1;
  return ordenados[posto.clamp(0, ordenados.length - 1)];
}

/// Um exercício gerado, como uma peça de uma janela só: o mesmo formato de uma
/// peça medida. Todo recurso que o exercício usa conta em todos os compassos
/// (o exercício não tem compasso a compasso), e as figuras saem das notas.
Peca pecaDeExercicio(SightExercise ex) {
  final n = ex.measures;
  final recursos = {
    for (final f in sightFeaturesOf(ex))
      f.name: [for (var m = 1; m <= n; m++) m],
  };
  // Como no medidor (só ataques): a nota que continua uma ligadura não conta, e
  // as quiálteras ficam para o recurso `triplet`.
  final figuras = <int, int>{};
  var notas = 0;
  for (final voices in [ex.right, ex.left]) {
    for (final voz in voices) {
      var ligada = false;
      for (final compasso in voz) {
        for (final nota in compasso) {
          final ataca = nota.tones.isNotEmpty && !ligada;
          ligada = nota.tie;
          if (!ataca) continue;
          notas++;
          if (nota.tuplet != null) continue;
          figuras[nota.ticks] = (figuras[nota.ticks] ?? 0) + 1;
        }
      }
    }
  }

  final d = sightDifficulty(ex);
  return Peca(
    compassos: n,
    recursos: recursos,
    figuras: figuras,
    notas: notas,
    armaduras: [
      for (final k in [ex.tonic, ...ex.keyChanges.values])
        KeySignature.parse(k).fifths.abs(),
    ],
    formulas: [ex.meter],
    andamentoEscrito: true,
    janelas: [
      Janela(
        de: 1,
        ate: n,
        componentes: {
          'notas_s': d.notesPerSecond,
          'polifonia': d.maxPolyphony,
          'densidade': d.density,
          'abertura': d.maxSpan,
          'salto': d.leapRate,
          ..._saltosPorPercentil(ex),
          'acidentes': d.accidentalsPerBar,
          'armadura': d.keyAccidentals,
          'linhas': d.maxLedgerLines,
          'ritmos': d.rhythmKinds,
          'independencia': d.independence,
          'vozes': d.voices,
          'partes': d.parts,
        },
        pontos: d.score,
      ),
    ],
  );
}

/// Os pesos do `SightDifficulty.score` do zywny, por componente das medidas.
Map<String, double> _pesosDoZywny() {
  final p = sightWeights;
  return {
    'notas_s': p.notesPerSecond,
    'polifonia': p.maxPolyphony,
    'densidade': p.density,
    'abertura': p.maxSpan,
    'salto': p.leapRate,
    'acidentes': p.accidentalsPerBar,
    'armadura': p.keyAccidentals,
    'linhas': p.maxLedgerLines,
    'ritmos': p.rhythmKinds,
    'independencia': p.independence,
    'vozes': p.voices,
    'partes': p.parts,
  };
}

/// O salto do exercício em percentis das taxas (semitons por segundo) entre
/// começos seguidos de uma mão, como o medidor faz nas janelas da música.
Map<String, double> _saltosPorPercentil(SightExercise ex) {
  final events = sightSoundingEvents(ex);
  final msPorTique = 60000 / ex.step.bpm / sightTicksPerQuarter;
  (int, int) extremos(int pauta, num em) {
    var baixo = 1000;
    var alto = -1000;
    for (final e in events) {
      if (e.staff != pauta || e.start != em) continue;
      if (e.midi < baixo) baixo = e.midi;
      if (e.midi > alto) alto = e.midi;
    }
    return (baixo, alto);
  }

  final taxas = <double>[];
  for (final pauta in [1, 2]) {
    final tiques = sightOnsetsOf(events, pauta);
    for (var i = 1; i < tiques.length; i++) {
      final a = extremos(pauta, tiques[i - 1]);
      final b = extremos(pauta, tiques[i]);
      final salto = max((a.$1 - b.$1).abs(), (a.$2 - b.$2).abs());
      final segundos = (tiques[i] - tiques[i - 1]) * msPorTique / 1000;
      if (segundos > 0) taxas.add(salto / segundos);
    }
  }
  double perc(double p) {
    if (taxas.isEmpty) return 0.0;
    final o = [...taxas]..sort();
    return o[max(0, (p * o.length).ceil() - 1)];
  }

  return {
    'salto_p90': perc(0.9),
    'salto_p75': perc(0.75),
    'salto_p50': perc(0.5),
  };
}
