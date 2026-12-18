// Estado da tela da partitura (passo 16b). O Cubit guarda o que a tela mostra;
// o documento, o player e o motor de som ficam no Cubit, não aqui (são objetos
// com ciclo de vida próprio).

import 'package:zywny_bloc/zywny_bloc.dart';

enum SituacaoVisualizador { carregando, pronta, erro }

/// Velocidades que a barra oferece (1 = o andamento do MXL).
const kVelocidades = <double>[0.5, 0.75, 1.0, 1.25];

class VisualizadorEstado extends Equatable {
  const VisualizadorEstado({
    this.situacao = SituacaoVisualizador.carregando,
    this.temMusica = false,
    this.tocando = false,
    this.velocidade = 1.0,
    this.semSom = false,
  });

  final SituacaoVisualizador situacao;

  /// A partitura tem o timemap de que o player precisa para tocar. Sem ele
  /// ela ainda aparece na tela, só não toca.
  final bool temMusica;

  final bool tocando;

  /// Andamento escolhido na barra (ver [kVelocidades]).
  final double velocidade;

  /// O motor de som não abriu neste aparelho: a partitura anda sem áudio.
  final bool semSom;

  VisualizadorEstado copyWith({
    SituacaoVisualizador? situacao,
    bool? temMusica,
    bool? tocando,
    double? velocidade,
    bool? semSom,
  }) => VisualizadorEstado(
    situacao: situacao ?? this.situacao,
    temMusica: temMusica ?? this.temMusica,
    tocando: tocando ?? this.tocando,
    velocidade: velocidade ?? this.velocidade,
    semSom: semSom ?? this.semSom,
  );

  @override
  List<Object?> get props => [situacao, temMusica, tocando, velocidade, semSom];
}
