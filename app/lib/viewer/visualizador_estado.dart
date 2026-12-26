// Estado da tela da partitura (passo 16b). O Cubit guarda o que a tela mostra;
// o documento, o player e o motor de som ficam no Cubit, não aqui (são objetos
// com ciclo de vida próprio).

import 'dart:math' as math;

import 'package:zywny_bloc/zywny_bloc.dart';

import '../andamento/andamento_mxl.dart';

enum SituacaoVisualizador { carregando, pronta, erro }

/// O andamento de uma partitura sem marca nenhuma (o que o Verovio usa).
const kAndamentoPadrao = 120.0;

/// Os limites do controle, em batidas por minuto. Abrem para caber o andamento
/// da própria partitura.
const kBatidasMinimas = 20;
const kBatidasMaximas = 300;

class VisualizadorEstado extends Equatable {
  const VisualizadorEstado({
    this.situacao = SituacaoVisualizador.carregando,
    this.temMusica = false,
    this.tocando = false,
    this.batida = Batida.seminima,
    this.andamentoOriginal = kAndamentoPadrao,
    this.andamento = kAndamentoPadrao,
    this.andamentoGravado,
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

  /// A figura em que o andamento é mostrado (a da marca da partitura).
  final Batida batida;

  /// O andamento inicial da partitura, o que está valendo e o gravado no
  /// celular (`null` = nenhum), em semínimas por minuto. As mudanças de
  /// andamento no meio da música acompanham na mesma proporção.
  final double andamentoOriginal;
  final double andamento;
  final double? andamentoGravado;

  /// O motor de som não abriu neste aparelho: a partitura anda sem áudio.
  final bool semSom;

  /// Página em que a partitura está (0-based) e quantas ela tem.
  final int pagina;
  final int paginas;

  /// Sobe a cada gravação nova (abrir, girar o aparelho). A tela usa para
  /// refazer a `ScoreView` com a página nova.
  final int versao;

  /// Por quanto o player multiplica o tempo da partitura (1 = o do MXL).
  double get velocidade => andamento / andamentoOriginal;

  int _batidas(double seminimas) =>
      math.max(1, (seminimas / batida.seminimas).round());

  int get batidasPorMinuto => _batidas(andamento);
  int get batidasOriginais => _batidas(andamentoOriginal);
  int get batidasMinimas =>
      [kBatidasMinimas, batidasOriginais, batidasPorMinuto].reduce(math.min);
  int get batidasMaximas =>
      [kBatidasMaximas, batidasOriginais, batidasPorMinuto].reduce(math.max);

  bool get noOriginal => andamento == andamentoOriginal;

  /// O andamento na tela difere do que esta partitura terá ao reabrir.
  bool get andamentoPorGravar =>
      andamento != (andamentoGravado ?? andamentoOriginal);

  VisualizadorEstado copyWith({
    SituacaoVisualizador? situacao,
    bool? temMusica,
    bool? tocando,
    Batida? batida,
    double? andamentoOriginal,
    double? andamento,
    double? Function()? andamentoGravado,
    bool? semSom,
    int? pagina,
    int? paginas,
    int? versao,
  }) => VisualizadorEstado(
    situacao: situacao ?? this.situacao,
    temMusica: temMusica ?? this.temMusica,
    tocando: tocando ?? this.tocando,
    batida: batida ?? this.batida,
    andamentoOriginal: andamentoOriginal ?? this.andamentoOriginal,
    andamento: andamento ?? this.andamento,
    andamentoGravado: andamentoGravado == null
        ? this.andamentoGravado
        : andamentoGravado(),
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
    batida,
    andamentoOriginal,
    andamento,
    andamentoGravado,
    semSom,
    pagina,
    paginas,
    versao,
  ];
}
