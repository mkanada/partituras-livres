import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';

/// Os filtros ativos como chips, embaixo da barra do topo (passo 20, R11):
/// quem abre uma lista "faltando" obras vê por quê. O ✕ de cada chip desfaz
/// só aquele filtro. Sem filtro ativo, não ocupa espaço.
class ChipsFiltro extends StatelessWidget {
  const ChipsFiltro({super.key, required this.estado});

  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: estado,
      builder: (context, _) {
        final f = estado.filtro;
        final chips = <Widget>[
          if (f.nivelMin > 1 || f.nivelMax < 100)
            _chip(
              l.chipNivel(f.nivelMin, f.nivelMax),
              () =>
                  estado.definirFiltro(f.copiarCom(nivelMin: 1, nivelMax: 100)),
            ),
          if (f.estrelasMin > 0)
            _chip(
              l.chipAvaliacao(f.estrelasMin.toStringAsFixed(1)),
              () => estado.definirFiltro(f.copiarCom(estrelasMin: 0)),
            ),
          if (f.origem != null)
            _chip(switch (f.origem) {
              kOrigemMutopia => l.filtrosOrigemMutopia,
              kOrigemPianoMidi => l.filtrosOrigemPianoMidi,
              kOrigemInstitutoChopin => l.filtrosOrigemInstitutoChopin,
              _ => l.filtrosOrigemPdmx,
            }, () => estado.definirFiltro(f.copiarCom(todasOrigens: true))),
          if (!f.semDuplicatas)
            _chip(
              l.chipComDuplicatas,
              () => estado.definirFiltro(f.copiarCom(semDuplicatas: true)),
            ),
          if (f.ordem != null)
            _chip(
              '${l.filtrosOrdem}: ${_rotuloOrdem(l, f.ordem!)}',
              () => estado.definirFiltro(f.copiarCom(semOrdem: true)),
            ),
        ];
        if (chips.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          key: const Key('chips-filtro'),
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            itemCount: chips.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => chips[i],
          ),
        );
      },
    );
  }

  static Widget _chip(String rotulo, VoidCallback desfazer) =>
      InputChip(label: Text(rotulo), onDeleted: desfazer, onPressed: desfazer);

  static String _rotuloOrdem(AppLocalizations l, Ordem ordem) =>
      switch (ordem) {
        Ordem.nome => l.ordemNome,
        Ordem.nivel => l.ordemNivel,
        Ordem.popularidade => l.ordemPopularidade,
        Ordem.nota => l.ordemNota,
        Ordem.relevancia => l.ordemPadrao,
      };
}
