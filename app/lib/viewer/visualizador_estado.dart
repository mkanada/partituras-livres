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
    this.pagina = 0,
    this.paginas = 0,
    this.versao = 0,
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

  /// Página em que a partitura está (0-based) e quantas ela tem.
  final int pagina;
  final int paginas;

  /// Sobe a cada gravação nova (abrir, girar o aparelho). A tela usa para
  /// refazer a `ScoreView` com a página nova.
  final int versao;

  VisualizadorEstado copyWith({
    SituacaoVisualizador? situacao,
    bool? temMusica,
    bool? tocando,
    double? velocidade,
    bool? semSom,
    int? pagina,
    int? paginas,
    int? versao,
  }) => VisualizadorEstado(
    situacao: situacao ?? this.situacao,
    temMusica: temMusica ?? this.temMusica,
    tocando: tocando ?? this.tocando,
    velocidade: velocidade ?? this.velocidade,
    semSom: semSom ?? this.semSom,
    pagina: pagina ?? this.pagina,
    paginas: paginas ?? this.paginas,
    versao: versao ?? this.versao,
  );

  @override
  List<Object?> get props => [
    situacao,
    temMusica,
    tocando,
    velocidade,
    semSom,
    pagina,
    paginas,
    versao,
  ];
}
