// Tela "Ver partitura" (passo 16b): a gravura do MXL baixado, com a barra de
// tocar. A cola está em `VisualizadorCubit`; aqui só a montagem.

import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_bloc/zywny_bloc.dart';

import '../l10n/gerado/app_localizations.dart';
import 'visualizador_cubit.dart';
import 'visualizador_estado.dart';

class TelaPartitura extends StatelessWidget {
  const TelaPartitura({super.key, required this.caminho, required this.titulo});

  /// O MXL baixado (cópia do app).
  final String caminho;

  /// Nome que aparece na barra do topo.
  final String titulo;

  /// Altura da barra de tocar, somada à do topo, para estimar a caixa da
  /// partitura quando a tela abre.
  static const _alturaBarra = 72.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final dpr = media.devicePixelRatio;
    final altura =
        media.size.height -
        kToolbarHeight -
        _alturaBarra -
        media.padding.vertical;
    return BlocProvider<VisualizadorCubit>(
      create: (_) => VisualizadorCubit(
        caminho: caminho,
        larguraPagina: (media.size.width * dpr).round(),
        alturaPagina: (altura * dpr).round(),
      )..abrir(),
      child: Scaffold(
        appBar: AppBar(title: Text(titulo, overflow: TextOverflow.ellipsis)),
        body: const _Corpo(),
        bottomNavigationBar: const _BarraTocar(),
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
    return BlocBuilder<VisualizadorCubit, VisualizadorEstado>(
      buildWhen: (a, b) => a.situacao != b.situacao,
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
                FilledButton(onPressed: cubit.abrir, child: Text(l.verTentar)),
              ],
            ),
          ),
        ),
        SituacaoVisualizador.pronta => _Partitura(documento: cubit.documento!),
      },
    );
  }
}

class _Partitura extends StatelessWidget {
  const _Partitura({required this.documento});

  final VsbDocument documento;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<VisualizadorCubit>();
    return ScoreView(
      document: documento,
      controller: cubit.scoreCubit,
      viewController: cubit.viewCubit,
      backgroundColor: Colors.white,
    );
  }
}

/// Altura da linha de botões da barra de tocar.
const _alturaBotoes = 64.0;

/// Tocar, voltar ao início e velocidade. Desligada enquanto a partitura não
/// está pronta ou quando ela não tem música para tocar.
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
