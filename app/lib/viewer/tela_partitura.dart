// Tela "Ver partitura" (passos 16b e 20): a gravura do MXL baixado, no mesmo
// desenho do zywny. A partitura ocupa quase tudo; em cima, uma faixa fina com
// o ✕ e o título; à direita, a coluna de controles (tocar, voltar ao início,
// página e andamento), em pé e deitado. Os botões de página são os quartos
// de círculo do zywny-comum (`ScorePager`), nos cantos de baixo da partitura,
// e somem enquanto toca (a haste vira a página).
//
// A cola está em `VisualizadorCubit`; aqui só a montagem. A caixa da
// partitura é a área livre, medida no `build` (como no zywny): girar o
// aparelho regrava a partitura na caixa nova.

import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/ui/score_paging.dart';

import '../andamento/marca_andamento.dart';
import '../l10n/gerado/app_localizations.dart';
import 'painel_andamento.dart';
import 'visualizador_cubit.dart';
import 'visualizador_estado.dart';

/// Largura da coluna de controles, à direita.
const larguraColunaControles = 88.0;

/// Altura da faixa do topo (✕ e título).
const alturaFaixaPartitura = 48.0;

class TelaPartitura extends StatelessWidget {
  const TelaPartitura({
    super.key,
    required this.caminho,
    required this.titulo,
    this.tocarAoAbrir = false,
    this.cubit,
  });

  /// O MXL baixado (cópia do app).
  final String caminho;

  /// Nome que aparece na faixa do topo.
  final String titulo;

  /// Começa a tocar ao abrir (ver `VisualizadorCubit.tocarAoAbrir`).
  final bool tocarAoAbrir;

  /// Um Cubit já montado (e que o chamador fecha), em vez de criar um novo.
  /// Só para testes e para o gerador de telas, que gravam a partitura fora do
  /// relógio simulado do `testWidgets`.
  final VisualizadorCubit? cubit;

  @override
  Widget build(BuildContext context) {
    final filho = Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Faixa(titulo: titulo),
                  const Expanded(child: _Corpo()),
                ],
              ),
            ),
            const _ColunaControles(),
          ],
        ),
      ),
    );
    final pronto = cubit;
    if (pronto != null) {
      return BlocProvider<VisualizadorCubit>.value(value: pronto, child: filho);
    }
    return BlocProvider<VisualizadorCubit>(
      create: (_) =>
          VisualizadorCubit(caminho: caminho, tocarAoAbrir: tocarAoAbrir),
      child: filho,
    );
  }
}

/// A faixa fina do topo: ✕ e o título.
class _Faixa extends StatelessWidget {
  const _Faixa({required this.titulo});

  final String titulo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: tema.colorScheme.surfaceContainerLow,
      child: SizedBox(
        height: alturaFaixaPartitura,
        child: Row(
          children: [
            IconButton(
              tooltip: AppLocalizations.of(context).verFechar,
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.maybePop(context),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.titleMedium,
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}

class _Corpo extends StatelessWidget {
  const _Corpo();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cubit = context.read<VisualizadorCubit>();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // A caixa é a área da partitura, em pixels: é ela que define a página
        // gravada. O cubit só anota a medida e regrava depois do respiro.
        cubit.caixa(constraints.biggest * dpr);
        return BlocBuilder<VisualizadorCubit, VisualizadorEstado>(
          buildWhen: (a, b) => a.situacao != b.situacao || a.versao != b.versao,
          builder: (context, estado) => switch (estado.situacao) {
            SituacaoVisualizador.carregando => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(l.verCarregando),
                ],
              ),
            ),
            SituacaoVisualizador.erro => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l.verErro, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: cubit.gravar,
                      child: Text(l.verTentar),
                    ),
                  ],
                ),
              ),
            ),
            SituacaoVisualizador.pronta => _Partitura(
              // Uma gravação nova (outra caixa) refaz a vista na página certa.
              key: ValueKey(estado.versao),
              documento: cubit.documento!,
              paginaInicial: estado.pagina,
            ),
          },
        );
      },
    );
  }
}

class _Partitura extends StatelessWidget {
  const _Partitura({
    super.key,
    required this.documento,
    required this.paginaInicial,
  });

  final VsbDocument documento;
  final int paginaInicial;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<VisualizadorCubit>();
    // A virada de página do zywny: a haste varre a página e a nova entra um
    // pouco fora de foco. Quem a conduz é o player, tocando (`curtain`).
    final virada = ScorePageTurn.of(documento);
    return Stack(
      children: [
        Positioned.fill(
          child: ScoreView(
            document: documento,
            controller: cubit.scoreCubit,
            viewController: cubit.viewCubit,
            initialPage: paginaInicial,
            backgroundColor: Colors.white,
            onPageChanged: cubit.paginaMudou,
            curtain: cubit.cortina,
            barWidth: virada.barWidth,
            revealBlurSigma: virada.revealBlurSigma,
            maxSweepDuration: virada.maxSweepDuration,
          ),
        ),
        // Os quartos de círculo do zywny, nos cantos de baixo. Somem tocando
        // (a haste vira a página) e com uma página só. Viram sem animação.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: BlocBuilder<VisualizadorCubit, VisualizadorEstado>(
            buildWhen: (a, b) =>
                a.paginas != b.paginas || a.tocando != b.tocando,
            builder: (context, estado) => ScorePager(
              controller: cubit.viewCubit,
              pageCount: estado.paginas,
              animated: estado.tocando,
            ),
          ),
        ),
      ],
    );
  }
}

/// A coluna da direita: tocar, voltar ao início, página e andamento.
/// Desligada enquanto a partitura não está pronta ou quando ela não tem
/// música para tocar.
class _ColunaControles extends StatelessWidget {
  const _ColunaControles();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    final cubit = context.read<VisualizadorCubit>();
    return Material(
      key: const Key('coluna-controles'),
      color: tema.colorScheme.surfaceContainerLow,
      child: SizedBox(
        width: larguraColunaControles,
        child: BlocBuilder<VisualizadorCubit, VisualizadorEstado>(
          builder: (context, estado) {
            final podeTocar =
                estado.situacao == SituacaoVisualizador.pronta &&
                estado.temMusica;
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  IconButton.filled(
                    tooltip: estado.tocando ? l.verPausa : l.verPlay,
                    iconSize: 32,
                    icon: Icon(estado.tocando ? Icons.pause : Icons.play_arrow),
                    onPressed: podeTocar ? cubit.alternarTocar : null,
                  ),
                  const SizedBox(height: 16),
                  IconButton(
                    tooltip: l.verVoltarInicio,
                    icon: const Icon(Icons.first_page),
                    onPressed: podeTocar ? cubit.voltarAoInicio : null,
                  ),
                  if (estado.paginas > 1) ...[
                    const SizedBox(height: 16),
                    Tooltip(
                      message: l.verPagina(
                        '${estado.pagina + 1}',
                        '${estado.paginas}',
                      ),
                      child: Text(
                        '${estado.pagina + 1} / ${estado.paginas}',
                        style: tema.textTheme.titleMedium,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Tooltip(
                    message: l.verAndamento,
                    child: TextButton(
                      key: const Key('botao-andamento'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        foregroundColor: tema.colorScheme.onSurface,
                      ),
                      onPressed: podeTocar
                          ? () => abrirPainelAndamento(context)
                          : null,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: MarcaAndamento(
                          batida: estado.batida,
                          valor: estado.batidasPorMinuto,
                        ),
                      ),
                    ),
                  ),
                  if (estado.semSom) ...[
                    const SizedBox(height: 16),
                    Tooltip(
                      message: l.verSemSom,
                      triggerMode: TooltipTriggerMode.tap,
                      child: Icon(
                        Icons.volume_off,
                        color: tema.colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
