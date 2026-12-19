// Tela de Ajustes: a pasta onde os downloads são copiados e a SoundFont do
// motor de som. A lógica está em `AjustesCubit`; aqui só a montagem.

import 'package:flutter/material.dart';
import 'package:zywny_bloc/zywny_bloc.dart';

import '../l10n/gerado/app_localizations.dart';
import 'ajustes_cubit.dart';
import 'ajustes_estado.dart';
import 'armazenamento_ajustes.dart';
import 'seletor_ajustes.dart';
import 'soundfont_ajustes.dart';

class TelaAjustes extends StatelessWidget {
  const TelaAjustes({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AjustesCubit>(
      create: (_) => AjustesCubit(
        seletor: CanalSeletorAjustes(),
        pastas: ArmazenamentoAjustes(),
        soundFonts: const SoundFontDoApp(),
      )..carregar(),
      child: const _Corpo(),
    );
  }
}

class _Corpo extends StatelessWidget {
  const _Corpo();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    final cubit = context.read<AjustesCubit>();
    return Scaffold(
      appBar: AppBar(title: Text(l.ajustesTitulo)),
      body: BlocBuilder<AjustesCubit, AjustesEstado>(
        builder: (context, estado) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(l.ajustesPasta, style: tema.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                estado.pasta?.nome ?? l.ajustesPastaPadrao,
                style: tema.textTheme.bodyLarge,
              ),
              const SizedBox(height: 4),
              Text(l.ajustesPastaExplica, style: tema.textTheme.bodySmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: estado.ocupado ? null : cubit.escolherPasta,
                    child: Text(l.ajustesEscolher),
                  ),
                  TextButton(
                    onPressed: estado.ocupado || estado.pasta == null
                        ? null
                        : cubit.voltarPadraoPasta,
                    child: Text(l.ajustesUsarPadrao),
                  ),
                ],
              ),
              const Divider(height: 40),
              Text(l.ajustesSoundFont, style: tema.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                estado.temSoundFont
                    ? l.ajustesSoundFontPropria
                    : l.ajustesSoundFontPadrao,
                style: tema.textTheme.bodyLarge,
              ),
              const SizedBox(height: 4),
              Text(l.ajustesSoundFontExplica, style: tema.textTheme.bodySmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: estado.ocupado ? null : cubit.escolherSoundFont,
                    child: Text(l.ajustesEscolher),
                  ),
                  TextButton(
                    onPressed: estado.ocupado || !estado.temSoundFont
                        ? null
                        : cubit.voltarPadraoSoundFont,
                    child: Text(l.ajustesUsarPadrao),
                  ),
                ],
              ),
              if (estado.erro != null) ...[
                const SizedBox(height: 24),
                Text(
                  _textoErro(l, estado.erro!),
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _textoErro(AppLocalizations l, ErroAjustes erro) =>
      switch (erro) {
        ErroAjustes.escolha => l.ajustesErroEscolha,
        ErroAjustes.soundFontInvalida => l.ajustesErroSoundFont,
        ErroAjustes.gravar => l.ajustesErroGravar,
      };
}
