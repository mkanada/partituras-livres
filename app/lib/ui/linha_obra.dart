import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'cores_nivel.dart';
import 'licenca.dart';

/// Uma obra numa lista (passos 16 e 20): título, compositor, licença e a
/// avaliação (só quando há avaliações), com o nível num selo da cor da fase e
/// o botão de baixar rápido. No modo de seleção, mostra a caixa de marcar.
/// O `title` do PDMX não entra: muitas vezes é o nome do arquivo.
class LinhaObra extends StatelessWidget {
  const LinhaObra({
    super.key,
    required this.obra,
    required this.mostrarCompositor,
    this.mostrarLicao = false,
    required this.baixada,
    required this.selecionando,
    required this.selecionada,
    required this.aoAbrir,
    required this.aoSegurar,
    required this.aoBaixar,
  });

  final Work obra;

  /// Nas buscas, o compositor aparece na linha; na lista de um compositor, não.
  final bool mostrarCompositor;

  /// Na tela de um método, a lição vem antes do resto.
  final bool mostrarLicao;
  final bool baixada;
  final bool selecionando;
  final bool selecionada;
  final VoidCallback aoAbrir;
  final VoidCallback aoSegurar;
  final VoidCallback aoBaixar;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    final partes = <String>[
      if (mostrarLicao && obra.lesson != null) l.licaoLinha(obra.lesson!),
      if (mostrarCompositor) obra.composerDisplay,
      if (obra.license.isNotEmpty) licencaCurta(l, obra.license),
      if (baixada) l.baixadaMarca,
    ];
    final avaliada = obra.rating != null && (obra.nRatings ?? 0) > 0;
    return ListTile(
      selected: selecionada,
      selectedTileColor: tema.colorScheme.primaryContainer.withValues(
        alpha: 0.4,
      ),
      leading: selecionando
          ? Checkbox(value: selecionada, onChanged: (_) => aoAbrir())
          : null,
      title: Text(obra.song, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: partes.isEmpty && !avaliada
          ? null
          : Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: partes.join(' • ')),
                  if (avaliada) ...[
                    if (partes.isNotEmpty) const TextSpan(text: ' • '),
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(Icons.star, size: 12),
                    ),
                    TextSpan(text: ' ${obra.rating!.toStringAsFixed(1)}'),
                  ],
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
      trailing: selecionando
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _selo(l, tema),
                if (baixada)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(
                      Icons.download_done,
                      size: 20,
                      color: tema.colorScheme.primary,
                    ),
                  )
                else
                  IconButton(
                    tooltip: l.baixarRapido,
                    icon: const Icon(Icons.download),
                    onPressed: aoBaixar,
                  ),
              ],
            ),
      onTap: aoAbrir,
      onLongPress: aoSegurar,
    );
  }

  /// Nível em destaque; sem nível, um traço.
  Widget _selo(AppLocalizations l, ThemeData tema) {
    final nivel = obra.level;
    if (nivel == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Tooltip(
          message: l.semNivel,
          child: Text('—', style: tema.textTheme.titleMedium),
        ),
      );
    }
    final cores = coresDoNivel(nivel, tema.brightness);
    return Tooltip(
      message: l.nivelLinha(nivel),
      child: Container(
        key: const Key('selo-nivel'),
        constraints: const BoxConstraints(minWidth: 36),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: cores.fundo,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Text(
          '$nivel',
          style: tema.textTheme.labelLarge?.copyWith(color: cores.texto),
        ),
      ),
    );
  }
}
