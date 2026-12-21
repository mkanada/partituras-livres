// Tela "Ver partitura" (passo 16b): a gravura do MXL baixado, com as setas de
// página e a barra de tocar. A cola está em `VisualizadorCubit`; aqui só a
// montagem. A caixa da partitura é a área da tela, medida no `build` (como no
// zywny): girar o aparelho regrava a partitura na caixa nova.

import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/ui/score_paging.dart';

import '../l10n/gerado/app_localizations.dart';
import 'visualizador_cubit.dart';
import 'visualizador_estado.dart';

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

  /// Nome que aparece na barra do topo.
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
      appBar: AppBar(title: Text(titulo, overflow: TextOverflow.ellipsis)),
      body: const _Corpo(),
      bottomNavigationBar: const _BarraTocar(),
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
        ScoreView(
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
        // As setas de página só aparecem parado e com mais de uma página
        // (como no zywny): tocando, a própria música vira as páginas, com a
        // haste animada. As setas, essas, viram sem animação.
        BlocBuilder<VisualizadorCubit, VisualizadorEstado>(
          buildWhen: (a, b) =>
              a.pagina != b.pagina ||
              a.paginas != b.paginas ||
              a.tocando != b.tocando,
          builder: (context, estado) {
            if (estado.tocando || estado.paginas < 2) {
              return const SizedBox.shrink();
            }
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: _SetaPagina(
                    icone: Icons.chevron_left,
                    dica: AppLocalizations.of(context).verPaginaAnterior,
                    onPressed: estado.pagina > 0 ? cubit.paginaAnterior : null,
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: _SetaPagina(
                    icone: Icons.chevron_right,
                    dica: AppLocalizations.of(context).verProximaPagina,
                    onPressed: estado.pagina < estado.paginas - 1
                        ? cubit.proximaPagina
                        : null,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SetaPagina extends StatelessWidget {
  const _SetaPagina({
    required this.icone,
    required this.dica,
    required this.onPressed,
  });

  final IconData icone;
  final String dica;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(tooltip: dica, icon: Icon(icone), onPressed: onPressed),
    );
  }
}

/// Altura da linha de botões da barra de tocar.
const _alturaBotoes = 64.0;

/// Tocar, voltar ao início e velocidade, e a página. Desligada enquanto a
/// partitura não está pronta ou quando ela não tem música para tocar.
class _BarraTocar extends StatelessWidget {
  const _BarraTocar();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cubit = context.read<VisualizadorCubit>();
    return SafeArea(
      child: BlocBuilder<VisualizadorCubit, VisualizadorEstado>(
        builder: (context, estado) {
          final podeTocar =
              estado.situacao == SituacaoVisualizador.pronta &&
              estado.temMusica;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (estado.paginas > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l.verPagina('${estado.pagina + 1}', '${estado.paginas}'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (estado.semSom)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l.verSemSom,
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ),
              SizedBox(
                height: _alturaBotoes,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: l.verVoltarInicio,
                      icon: const Icon(Icons.first_page),
                      onPressed: podeTocar ? cubit.voltarAoInicio : null,
                    ),
                    IconButton.filled(
                      tooltip: estado.tocando ? l.verPausa : l.verPlay,
                      iconSize: 32,
                      icon: Icon(
                        estado.tocando ? Icons.pause : Icons.play_arrow,
                      ),
                      onPressed: podeTocar ? cubit.alternarTocar : null,
                    ),
                    PopupMenuButton<double>(
                      tooltip: l.verVelocidade,
                      enabled: podeTocar,
                      onSelected: cubit.mudarVelocidade,
                      itemBuilder: (_) => [
                        for (final v in kVelocidades)
                          PopupMenuItem(
                            value: v,
                            child: Text(_rotuloVelocidade(v)),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(_rotuloVelocidade(estado.velocidade)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _rotuloVelocidade(double v) =>
      '${v == v.roundToDouble() ? v.toInt().toString() : v.toString()}×';
}
