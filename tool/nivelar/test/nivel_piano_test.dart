import 'dart:math';

import 'package:nivelar_piano/nivel_piano.dart';
import 'package:test/test.dart';

/// Uma escada pequena, escrita à mão, para testar só a regra (o `escada.json`
/// de verdade vem do zywny, em `escada_zywny_test.dart`).
Escada escadaDeTeste() => Escada(
  versao: const {'escada': 'teste', 'regra': kRegraNivel},
  recursos: const {
    'triplet': 33,
    'ledgerLines': 11,
    'tie': 27,
    'thirtySecond': 53,
  },
  figuras: const {12: 9, 24: 8, 36: 9, 48: 1, 96: 4, 144: 7, 192: 4, 72: 15},
  armaduras: const {0: 1, 5: 19},
  formulas: const {'4/4': 1, '6/8': 28},
  abertura: const {12: 1, 14: 61, 16: 81},
  polifonia: const {4: 1, 5: 61},
  // Carga linear: o nível n pede 0,2·n pontos (o nível 100 pede 20).
  carga: [for (var n = 1; n <= kNivelMaximo; n++) 0.2 * n],
  pesos: kPesosTeste,
);

/// Pesos de teste: só a velocidade (notas_s) e a independência valem um ponto
/// por unidade; os outros componentes não pesam (a pontuação fica previsível).
final kPesosTeste = <String, double>{
  for (final k in kPesosPadrao.keys) k: 0.0,
  'notas_s': 1.0,
  'independencia': 1.0,
};

/// Uma janela de 8 compassos, com a pontuação que a carga pede (`pontos`): até
/// 2 pontos vêm da velocidade e o resto da independência das mãos.
Janela janela(int de, double pontos, {int abertura = 12, int polifonia = 1}) =>
    Janela(
      de: de,
      ate: de + 7,
      componentes: {
        'notas_s': min(2.0, pontos),
        'polifonia': polifonia,
        'densidade': 1.0,
        'abertura': abertura,
        'salto': 0.0,
        'acidentes': 0.0,
        'armadura': 0,
        'linhas': 0,
        'ritmos': 1,
        'independencia': max(0.0, pontos - 2.0),
        'vozes': 1,
        'partes': 2,
      },
      pontos: pontos,
    );

/// Uma peça de [compassos] compassos, com [janelas] e os recursos dados.
Peca peca({
  required int compassos,
  required List<Janela> janelas,
  Map<String, List<int>> recursos = const {},
  Map<int, int> figuras = const {},
  int notas = 100,
  List<int> armaduras = const [0],
  List<String> formulas = const ['4/4'],
  bool escrito = true,
}) => Peca(
  compassos: compassos,
  recursos: recursos,
  figuras: figuras,
  notas: notas,
  armaduras: armaduras,
  formulas: formulas,
  andamentoEscrito: escrito,
  janelas: janelas,
);

void main() {
  group('figuras do medidor', () {
    test('valor, pontuada e duplamente pontuada, em tiques', () {
      expect(tiquesDaFigura('1'), 192);
      expect(tiquesDaFigura('4'), 48);
      expect(tiquesDaFigura('8.'), 36);
      expect(tiquesDaFigura('4..'), 84);
      expect(tiquesDaFigura('16'), 12);
      expect(tiquesDaFigura('32'), 6);
    });

    test('quiáltera e formato que não se lê não têm tiques', () {
      expect(tiquesDaFigura('8t'), isNull);
      expect(tiquesDaFigura('0'), isNull);
      expect(tiquesDaFigura('x'), isNull);
    });
  });

  group('escada', () {
    test(
      'a carga é a inversa crescente: o menor nível que chega à pontuação',
      () {
        final e = escadaDeTeste();
        expect(e.pisoCarga(0.1), 1);
        expect(e.pisoCarga(0.2), 1);
        expect(e.pisoCarga(0.21), 2);
        expect(e.pisoCarga(6.6), 33);
        expect(e.pisoCarga(99), kNivelMaximo);
      },
    );

    test('um limite da mão cabe no primeiro nível que o libera', () {
      final e = escadaDeTeste();
      expect(e.pisoLimite(e.abertura, 9), 1);
      expect(e.pisoLimite(e.abertura, 12), 1);
      expect(e.pisoLimite(e.abertura, 13), 61);
      expect(e.pisoLimite(e.abertura, 16), 81);
      expect(e.pisoLimite(e.abertura, 17), kNivelMaximo);
      expect(e.pisoLimite(e.polifonia, 5), 61);
    });

    test('figura fora da escada herda a vizinha de até o dobro; a fusa é o recurso', () {
      final e = escadaDeTeste();
      expect(e.pisoFigura(24), 8); // na escada
      expect(e.pisoFigura(18), 9); // semicolcheia pontuada: vizinhas 12, 24, 36
      expect(e.pisoFigura(6), e.pisoRecurso('thirtySecond'));
      expect(e.pisoFigura(1000), kNivelMaximo);
    });

    test('fórmula fora da escada herda da família; a irregular vale a mais difícil', () {
      final e = Escada(
        versao: const {},
        recursos: const {},
        figuras: const {},
        armaduras: const {0: 1},
        formulas: const {'4/4': 1, '3/4': 6, '2/4': 27, '6/8': 28, '12/8': 62},
        abertura: const {12: 1},
        polifonia: const {4: 1},
        carga: [for (var n = 1; n <= kNivelMaximo; n++) 0.2 * n],
        pesos: kPesosPadrao,
      );
      expect(e.pisoFormula('4/4'), 1);
      expect(e.pisoFormula('2/2'), 27);
      expect(e.pisoFormula('3/8'), 6);
      expect(e.pisoFormula('6/4'), 28);
      expect(e.pisoFormula('9/8'), 28);
      expect(e.pisoFormula('5/4'), 62);
      expect(e.pisoFormula('7/8'), 62);
      expect(e.pisoFormula('13/8'), kNivelMaximo);
    });

    test('o JSON lê de volta com as mesmas chaves numéricas', () {
      final json = {
        'versao': {'escada': 'x', 'regra': 1},
        'recursos': {'triplet': 33},
        'figuras': {'12': 9},
        'armaduras': {'0': 1},
        'formulas': {'4/4': 1},
        'abertura': {'12': 1},
        'polifonia': {'4': 1},
        'carga': [for (var n = 1; n <= kNivelMaximo; n++) 0.2 * n],
        'pesos': {'notas_s': 1.0},
      };
      final e = Escada.deJson(json);
      expect(e.pisoRecurso('triplet'), 33);
      expect(e.pisoFigura(12), 9);
      expect(e.pisoArmadura(0), 1);
    });
  });

  group('janelas e o percentil 75', () {
    test(
      'o percentil 75 é um valor que existe na lista (posto mais próximo)',
      () {
        final e = escadaDeTeste();
        // Quatro janelas: três no 1 e uma no 33. O percentil 75 é a terceira, no 1.
        final baixas = peca(
          compassos: 32,
          janelas: [
            janela(1, 0.1),
            janela(9, 0.1),
            janela(17, 0.1),
            janela(25, 6.6),
          ],
        );
        expect(nivelarPeca(baixas, e).nivel, 1);

        // Duas janelas: o percentil 75 é a de cima (posto 2 de 2).
        final duas = peca(
          compassos: 16,
          janelas: [janela(1, 0.1), janela(9, 6.6)],
        );
        expect(nivelarPeca(duas, e).nivel, 33);
      },
    );

    test(
      'os trechos guardam o nível de cada janela, para os níveis baixos',
      () {
        final e = escadaDeTeste();
        final r = nivelarPeca(
          peca(compassos: 16, janelas: [janela(1, 0.1), janela(9, 6.6)]),
          e,
        );
        expect(r.trechos, [
          [1, 8, 1],
          [9, 16, 33],
        ]);
      },
    );
  });

  group('recursos', () {
    test('um recurso presente em todos os compassos manda pelo nível dele', () {
      final e = escadaDeTeste();
      final r = nivelarPeca(
        peca(
          compassos: 16,
          janelas: [janela(1, 0.1), janela(9, 0.1)],
          recursos: {
            'triplet': [for (var m = 1; m <= 16; m++) m],
          },
        ),
        e,
      );
      expect(r.nivel, 33);
      expect(r.pisos['recursos'], 33);
      expect(r.motivo, 'tercinas');
      expect(r.codigos, ['triplet']);
      expect(r.observacoes, isEmpty);
    });

    test(
      'recurso raro (menos de 5% dos compassos) vira observação e não manda',
      () {
        final e = escadaDeTeste();
        final compassos = 40;
        final r = nivelarPeca(
          peca(
            compassos: compassos,
            janelas: [
              for (var de = 1; de <= compassos; de += 8) janela(de, 0.1),
            ],
            recursos: {
              'triplet': [12],
            }, // 1 de 40 compassos: 2,5%
          ),
          e,
        );
        expect(r.nivel, 1);
        expect(r.observacoes, [
          {
            'recurso': 'triplet',
            'nivel': 33,
            'compassos': [12],
          },
        ]);
      },
    );

    test('o recurso só sobe a janela em que aparece', () {
      final e = escadaDeTeste();
      // A tercina está nos compassos 20 e 21 de 32: 6,25%, então conta. Só a
      // janela 17 a 24 a tem. O percentil 75 das quatro janelas (1, 1, 33, 1)
      // é 1, e o trecho da janela 17 é que guarda o 33.
      final r = nivelarPeca(
        peca(
          compassos: 32,
          janelas: [
            janela(1, 0.1),
            janela(9, 0.1),
            janela(17, 0.1),
            janela(25, 0.1),
          ],
          recursos: {
            'triplet': [20, 21],
          },
        ),
        e,
      );
      expect(r.nivel, 1);
      expect(r.trechos[2][2], 33);
    });
  });

  group('constantes da peça inteira', () {
    test('armadura, fórmula e figura frequente valem para a peça toda', () {
      final e = escadaDeTeste();
      final r = nivelarPeca(
        peca(
          compassos: 16,
          janelas: [janela(1, 0.1), janela(9, 0.1)],
          armaduras: [5],
          figuras: {12: 50}, // 50 de 100 notas: 50%
          notas: 100,
        ),
        e,
      );
      expect(r.constantes, 19);
      expect(r.nivel, 19);
      expect(r.motivo, startsWith('armadura de 5 alterações'));
      expect(r.codigos.first, 'key:5');
    });

    test('figura rara (menos de 5% das notas) não sobe o nível', () {
      final e = escadaDeTeste();
      final r = nivelarPeca(
        peca(
          compassos: 16,
          janelas: [janela(1, 0.1), janela(9, 0.1)],
          figuras: {144: 2}, // 2% das notas
          notas: 100,
        ),
        e,
      );
      expect(r.constantes, 1);
    });
  });

  group('confiança e motivo', () {
    test('andamento padrão: a confiança é baixa', () {
      final e = escadaDeTeste();
      final r = nivelarPeca(
        peca(compassos: 8, janelas: [janela(1, 6.6)], escrito: false),
        e,
      );
      expect(r.confianca, 'baixa');
    });

    test('sem andamento escrito, a velocidade não entra na carga', () {
      final e = escadaDeTeste();
      // 6,6 pontos: 2,0 vêm de notas_s. Sem a velocidade sobram 4,6 (nível 23).
      final escrito = nivelarPeca(
        peca(compassos: 8, janelas: [janela(1, 6.6)]),
        e,
      );
      final padrao = nivelarPeca(
        peca(compassos: 8, janelas: [janela(1, 6.6)], escrito: false),
        e,
      );
      expect(escrito.pisos['carga'], 33);
      expect(padrao.pisos['carga'], 23);
      expect(padrao.motivo, isNot(contains('notas por segundo')));
    });

    test('os dois pisos a mais de 30 de distância: a confiança é baixa', () {
      final e = escadaDeTeste();
      final r = nivelarPeca(
        peca(
          compassos: 8,
          janelas: [janela(1, 0.1)],
          recursos: {
            'thirtySecond': [1, 2, 3, 4, 5, 6, 7, 8],
          },
        ),
        e,
      );
      // Recurso no 53, carga no 1: a diferença de 52 passa de 30.
      expect(r.pisos['recursos'], 53);
      expect(r.pisos['carga'], 1);
      expect(r.confianca, 'baixa');
    });

    test('pisos próximos e andamento escrito: a confiança é alta', () {
      final e = escadaDeTeste();
      final r = nivelarPeca(
        peca(
          compassos: 8,
          janelas: [janela(1, 6.6)],
          recursos: {
            'triplet': [1, 2, 3, 4, 5, 6, 7, 8],
          },
        ),
        e,
      );
      expect(r.confianca, 'alta');
    });

    test('um limite da mão que puxa o nível aparece no motivo', () {
      final e = escadaDeTeste();
      // Abertura de 17 semitons: a escada só a libera no 100 (acima de 16).
      final r = nivelarPeca(
        peca(compassos: 8, janelas: [janela(1, 0.1, abertura: 17)]),
        e,
      );
      expect(r.nivel, kNivelMaximo);
      expect(r.motivo, startsWith('abertura de 17 semitons'));
      expect(r.codigos.first, 'span:17');
      expect(r.motivo, isNot(contains('sem recurso novo')));
    });

    test('nível acima de 1 nunca fica com o motivo "sem recurso novo"', () {
      final e = escadaDeTeste();
      final r = nivelarPeca(
        peca(compassos: 8, janelas: [janela(1, 6.6)], armaduras: [0]),
        e,
      );
      expect(r.nivel, greaterThan(1));
      expect(r.motivo, isNot('sem recurso novo'));
    });

    test(
      'sem recurso e com carga baixa, o motivo diz que não há recurso novo',
      () {
        final e = escadaDeTeste();
        final r = nivelarPeca(peca(compassos: 8, janelas: [janela(1, 0.1)]), e);
        expect(r.nivel, 1);
        expect(r.motivo, 'sem recurso novo');
        expect(r.codigos, ['none']);
        expect(r.fase, 1);
      },
    );

    test('a carga pede o componente de maior peso no motivo', () {
      final e = escadaDeTeste();
      final j = janela(1, 6.6); // notas_s = 2 → 2,0 pontos; independência 4,6
      final r = nivelarPeca(peca(compassos: 8, janelas: [j]), e);
      expect(r.motivo, startsWith('carga: '));
      expect(r.motivo, contains('mãos independentes'));
      expect(r.codigos, contains('load:independence'));
    });
  });

  group('leitura de uma linha de medidas', () {
    test('uma linha ok vira peça; uma com erro não', () {
      final linha = <String, Object?>{
        'hash': 'h',
        'ok': true,
        'compassos': 8,
        'notas': 40,
        'andamento': 'escrito',
        'armadura': -3,
        'formulas': ['3/4'],
        'figuras': {'8.': 4, '8t': 3},
        'recursos': {
          'triplet': [2, 3],
        },
        'janelas': [
          {
            'de': 1,
            'ate': 8,
            'componentes': {'abertura': 12, 'polifonia': 3},
            'pontos': 6.6,
          },
        ],
      };
      final p = Peca.deMedidas(linha)!;
      expect(p.armaduras, [3]);
      expect(p.formulas, ['3/4']);
      expect(p.figuras, {36: 4}); // a quiáltera ('8t') não entra
      expect(p.janelas.single.abertura, 12);
      expect(Peca.deMedidas({'hash': 'h', 'ok': false, 'erro': 'x'}), isNull);
    });
  });
}
