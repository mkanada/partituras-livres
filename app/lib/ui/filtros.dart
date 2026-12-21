import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';

/// Folha de filtros (passo 16): faixa de nível, nota, origem, sem duplicatas e
/// ordem. Vale para compositores, níveis e busca.
Future<void> mostrarFiltros(BuildContext context, EstadoApp estado) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _FolhaFiltros(estado: estado),
  );
}

class _FolhaFiltros extends StatefulWidget {
  const _FolhaFiltros({required this.estado});

  final EstadoApp estado;

  @override
  State<_FolhaFiltros> createState() => _FolhaFiltrosState();
}

class _FolhaFiltrosState extends State<_FolhaFiltros> {
  late FiltroObras _f = widget.estado.filtro;

  static const _ordens = <(Ordem?, String Function(AppLocalizations))>[
    (null, _padrao),
    (Ordem.nome, _nome),
    (Ordem.nivel, _nivel),
    (Ordem.popularidade, _popularidade),
    (Ordem.nota, _nota),
  ];

  /// Origem: `null` = todas; os outros são os valores da coluna `source`.
  static const _origens = <(String?, String Function(AppLocalizations))>[
    (null, _todas),
    (kOrigemPdmx, _pdmx),
    (kOrigemMutopia, _mutopia),
  ];

  static String _todas(AppLocalizations l) => l.filtrosOrigemTodas;
  static String _pdmx(AppLocalizations l) => l.filtrosOrigemPdmx;
  static String _mutopia(AppLocalizations l) => l.filtrosOrigemMutopia;

  static String _padrao(AppLocalizations l) => l.ordemPadrao;
  static String _nome(AppLocalizations l) => l.ordemNome;
  static String _nivel(AppLocalizations l) => l.ordemNivel;
  static String _popularidade(AppLocalizations l) => l.ordemPopularidade;
  static String _nota(AppLocalizations l) => l.ordemNota;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        // Só os filtros rolam; Limpar e Pronto ficam sempre à vista, mesmo em
        // tela pequena (a folha tem a altura do conteúdo, até o limite da tela).
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l.filtrosTitulo, style: tema.textTheme.titleLarge),
                    const SizedBox(height: 16),
                    Text(l.filtrosNivel, style: tema.textTheme.labelLarge),
                    RangeSlider(
                      values: RangeValues(
                        _f.nivelMin.toDouble(),
                        _f.nivelMax.toDouble(),
                      ),
                      min: 1,
                      max: 100,
                      divisions: 99,
                      labels: RangeLabels('${_f.nivelMin}', '${_f.nivelMax}'),
                      onChanged: (v) => setState(() {
                        _f = _f.copiarCom(
                          nivelMin: v.start.round(),
                          nivelMax: v.end.round(),
                        );
                      }),
                    ),
                    Text(l.filtrosFaixa(_f.nivelMin, _f.nivelMax)),
                    const SizedBox(height: 16),
                    Text(l.filtrosEstrelas, style: tema.textTheme.labelLarge),
                    Slider(
                      value: _f.estrelasMin,
                      min: 0,
                      max: 5,
                      divisions: 10,
                      label: _f.estrelasMin > 0
                          ? _f.estrelasMin.toStringAsFixed(1)
                          : l.filtrosEstrelasQualquer,
                      onChanged: (v) =>
                          setState(() => _f = _f.copiarCom(estrelasMin: v)),
                    ),
                    Text(
                      _f.estrelasMin > 0
                          ? l.filtrosEstrelasMin(
                              _f.estrelasMin.toStringAsFixed(1),
                            )
                          : l.filtrosEstrelasQualquer,
                    ),
                    if (_f.estrelasMin > 0)
                      Text(
                        l.filtrosEstrelasDica,
                        style: tema.textTheme.bodySmall,
                      ),
                    const SizedBox(height: 8),
                    Text(l.filtrosOrigem, style: tema.textTheme.labelLarge),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (origem, rotulo) in _origens)
                          ChoiceChip(
                            label: Text(rotulo(l)),
                            selected: _f.origem == origem,
                            onSelected: (_) => setState(
                              () => _f = _f.copiarCom(
                                origem: origem,
                                todasOrigens: origem == null,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.filtrosSemDuplicatas),
                      subtitle: Text(l.filtrosSemDuplicatasDica),
                      value: _f.semDuplicatas,
                      onChanged: (v) =>
                          setState(() => _f = _f.copiarCom(semDuplicatas: v)),
                    ),
                    const SizedBox(height: 8),
                    Text(l.filtrosOrdem, style: tema.textTheme.labelLarge),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (ordem, rotulo) in _ordens)
                          ChoiceChip(
                            label: Text(rotulo(l)),
                            selected: _f.ordem == ordem,
                            onSelected: (_) => setState(
                              () => _f = _f.copiarCom(
                                ordem: ordem,
                                semOrdem: ordem == null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _f = const FiltroObras()),
                  child: Text(l.filtrosLimpar),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () {
                    widget.estado.definirFiltro(_f);
                    Navigator.pop(context);
                  },
                  child: Text(l.filtrosPronto),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
