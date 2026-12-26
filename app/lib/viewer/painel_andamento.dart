// O painel do andamento (D30): muda em batidas por minuto, na hora (a música
// pode estar tocando), e grava a escolha para esta partitura.

import 'package:flutter/material.dart';
import 'package:zywny_bloc/zywny_bloc.dart';

import '../andamento/marca_andamento.dart';
import '../l10n/gerado/app_localizations.dart';
import 'visualizador_cubit.dart';
import 'visualizador_estado.dart';

/// Abre o painel embaixo, sem escurecer a partitura.
Future<void> abrirPainelAndamento(BuildContext context) {
  final cubit = context.read<VisualizadorCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    barrierColor: Colors.transparent,
    builder: (_) => BlocProvider<VisualizadorCubit>.value(
      value: cubit,
      child: const PainelAndamento(),
    ),
  );
}

class PainelAndamento extends StatelessWidget {
  const PainelAndamento({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    final cubit = context.read<VisualizadorCubit>();
    return BlocBuilder<VisualizadorCubit, VisualizadorEstado>(
      builder: (context, estado) {
        final bpm = estado.batidasPorMinuto;
        final min = estado.batidasMinimas;
        final max = estado.batidasMaximas;
        final gravado =
            estado.andamentoGravado != null && !estado.andamentoPorGravar;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MarcaAndamento(
                  batida: estado.batida,
                  valor: bpm,
                  style: tema.textTheme.headlineMedium,
                ),
                Row(
                  children: [
                    IconButton(
                      tooltip: l.andamentoMenos,
                      icon: const Icon(Icons.remove),
                      onPressed: bpm > min
                          ? () => cubit.mudarAndamento(bpm - 1)
                          : null,
                    ),
                    Expanded(
                      child: Slider(
                        min: min.toDouble(),
                        max: max.toDouble(),
                        value: bpm.toDouble(),
                        semanticFormatterCallback: (v) =>
                            l.andamentoPorMinuto(v.round()),
                        onChanged: (v) => cubit.mudarAndamento(v.round()),
                      ),
                    ),
                    IconButton(
                      tooltip: l.andamentoMais,
                      icon: const Icon(Icons.add),
                      onPressed: bpm < max
                          ? () => cubit.mudarAndamento(bpm + 1)
                          : null,
                    ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: estado.noOriginal
                          ? null
                          : cubit.voltarAndamentoOriginal,
                      child: Text(l.andamentoOriginal(estado.batidasOriginais)),
                    ),
                    FilledButton.icon(
                      icon: Icon(gravado ? Icons.check : Icons.save),
                      label: Text(
                        gravado ? l.andamentoGravado : l.andamentoGravar,
                      ),
                      onPressed: estado.andamentoPorGravar
                          ? () => _gravar(context)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l.andamentoExplica,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _gravar(BuildContext context) async {
    final erro = AppLocalizations.of(context).andamentoErro;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    if (await context.read<VisualizadorCubit>().gravarAndamento()) return;
    // O aviso sai na tela da partitura: atrás do painel não se veria.
    if (context.mounted) nav.pop();
    messenger.showSnackBar(SnackBar(content: Text(erro)));
  }
}
