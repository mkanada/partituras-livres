import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../catalog/catalog.dart';
import '../download/queue.dart';
import '../l10n/gerado/app_localizations.dart';
import '../viewer/tela_partitura.dart';
import 'estado_app.dart';
import 'licenca.dart';
import 'motivo_nivel.dart';

/// Ficha da obra (passos 16 e 20): o nível exato (D16) e, logo abaixo, as
/// ações (ver, tocar, baixar MXL e MIDI), visíveis sem rolar; depois o motivo
/// do nível e os dados. Deitado, duas colunas: nível e ações à esquerda,
/// motivo e dados à direita. Campos vazios não aparecem; a explicação do
/// nível fica atrás do ⓘ.
class TelaDetalhe extends StatelessWidget {
  const TelaDetalhe({super.key, required this.estado, required this.obra});

  final EstadoApp estado;
  final Work obra;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(obra.song, overflow: TextOverflow.ellipsis)),
      body: ListenableBuilder(
        listenable: estado,
        builder: (context, _) {
          final baixada = estado.baixadas.contains(obra.id);
          final motivos = obra.level == null
              ? const <String>[]
              : motivoDoNivel(l, obra.levelWhy);
          final tela = MediaQuery.sizeOf(context);
          final deitado = tela.width > tela.height;
          // Embaixo, a folga da barra de navegação do Android (o corpo passa
          // por trás dela); sem isso, o último item fica coberto.
          final folga = EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.viewPaddingOf(context).bottom,
          );
          final topo = <Widget>[
            _blocoNivel(context, l, tema),
            const SizedBox(height: 16),
            if (baixada) _marcaBaixada(l, tema),
            ..._acoes(context, l, tema, emGrade: deitado),
          ];
          final resto = <Widget>[
            if (obra.level != null) _blocoMotivo(l, tema, motivos),
            const SizedBox(height: 8),
            ..._dados(context, l),
          ];
          if (!deitado) {
            return ListView(
              padding: folga,
              children: [...topo, const SizedBox(height: 24), ...resto],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListView(padding: folga, children: topo),
              ),
              Expanded(
                child: ListView(padding: folga, children: resto),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _marcaBaixada(AppLocalizations l, ThemeData tema) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Icon(Icons.download_done, color: tema.colorScheme.primary),
        const SizedBox(width: 8),
        Text(l.detJaBaixada),
      ],
    ),
  );

  /// Ver, tocar, baixar MXL e baixar MIDI. Em pé, um embaixo do outro;
  /// deitado ([emGrade]), dois por linha.
  List<Widget> _acoes(
    BuildContext context,
    AppLocalizations l,
    ThemeData tema, {
    required bool emGrade,
  }) {
    final ver = FilledButton.tonalIcon(
      icon: const Icon(Icons.visibility_outlined),
      label: Text(l.verPartitura),
      onPressed: obra.mxl == null ? null : () => _verPartitura(context),
    );
    final tocar = FilledButton.tonalIcon(
      icon: const Icon(Icons.play_arrow),
      label: Text(l.verPlay),
      onPressed: obra.mxl == null
          ? null
          : () => _verPartitura(context, tocar: true),
    );
    final mxl = FilledButton.icon(
      icon: const Icon(Icons.description_outlined),
      label: Text(l.detBaixarMxl),
      onPressed: obra.mxl == null
          ? null
          : () => _baixar(context, FormatoDownload.mxl),
    );
    final midi = OutlinedButton.icon(
      icon: const Icon(Icons.music_note),
      label: Text(l.detBaixarMidi),
      onPressed: obra.mid == null
          ? null
          : () => _baixar(context, FormatoDownload.mid),
    );
    final aviso = obra.mxl == null || obra.mid == null
        ? Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l.detSemArquivo, style: tema.textTheme.bodySmall),
          )
        : null;
    if (emGrade) {
      Widget par(Widget a, Widget b) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(child: a),
            const SizedBox(width: 8),
            Expanded(child: b),
          ],
        ),
      );
      return [par(ver, tocar), par(mxl, midi), ?aviso];
    }
    return [
      for (final b in [ver, tocar, mxl, midi])
        Padding(padding: const EdgeInsets.only(bottom: 8), child: b),
      ?aviso,
    ];
  }

  /// Os dados da obra, sem os campos vazios.
  List<Widget> _dados(BuildContext context, AppLocalizations l) {
    final avaliacoes = obra.nRatings ?? 0;
    return [
      _linha(l.detCompositor, obra.composerDisplay),
      if (obra.title.isNotEmpty && obra.title != obra.song)
        _linha(l.detTitulo, obra.title),
      if (obra.artist.isNotEmpty) _linha(l.detArtista, obra.artist),
      if (obra.genres.isNotEmpty) _linha(l.detGenero, obra.genres),
      _linha(
        l.detLicenca,
        obra.license.isEmpty ? '—' : licencaPorExtenso(l, obra.license),
      ),
      if (obra.source.isNotEmpty) _linha(l.detOrigem, obra.source),
      if (obra.attribution.isNotEmpty) _linha(l.detCredito, obra.attribution),
      if (obra.nViews != null) _linha(l.detVisualizacoes, '${obra.nViews}'),
      if (obra.rating != null && avaliacoes > 0)
        _linha(l.detNota, '${obra.rating!.toStringAsFixed(1)} ($avaliacoes)'),
      if (obra.sourceUrl.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.open_in_new),
            label: Text(l.detAbrirPagina),
            onPressed: () => launchUrl(
              Uri.parse(obra.sourceUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ),
    ];
  }

  /// O nível em destaque, com o ⓘ que explica a escala.
  Widget _blocoNivel(BuildContext context, AppLocalizations l, ThemeData tema) {
    final nivel = obra.level;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.detNivel, style: tema.textTheme.labelLarge),
                  Text(
                    nivel == null ? l.semNivel : '$nivel',
                    style: tema.textTheme.displaySmall,
                  ),
                  if (nivel != null)
                    Text(
                      l.detNivelValor(nivel, faseDoNivel(nivel)),
                      style: tema.textTheme.bodyMedium,
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: l.sobreNivelTitulo,
              icon: const Icon(Icons.info_outline),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(l.sobreNivelTitulo),
                  content: Text(l.niveisExplica),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Por que a obra tem este nível.
  Widget _blocoMotivo(
    AppLocalizations l,
    ThemeData tema,
    List<String> motivos,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(l.detPorque, style: tema.textTheme.labelLarge),
      if (motivos.isEmpty)
        Text(l.detSemMotivo)
      else
        for (final m in motivos)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $m')),
    ],
  );

  Widget _linha(String rotulo, String valor) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$rotulo: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          TextSpan(text: valor),
        ],
      ),
    ),
  );

  /// Abre a partitura do MXL que já está salvo no app. Sem ele, avisa. Com
  /// [tocar], a partitura já começa a tocar.
  Future<void> _verPartitura(BuildContext context, {bool tocar = false}) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final fila = await estado.fila();
    final salvos = await fila.itens(situacao: Situacao.ok);
    final mxl = salvos
        .where((i) => i.obraId == obra.id && i.tipo == 'mxl')
        .toList();
    if (mxl.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l.verNaoBaixada)));
      return;
    }
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => TelaPartitura(
          caminho: mxl.first.caminho,
          titulo: obra.song,
          tocarAoAbrir: tocar,
        ),
      ),
    );
  }

  Future<void> _baixar(BuildContext context, FormatoDownload formato) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final novos = await estado.baixar([obra], formato: formato);
      messenger.showSnackBar(
        SnackBar(
          content: Text(novos == 0 ? l.jaNaFila : l.baixandoObra(obra.song)),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.baixarErro('$e'))));
    }
  }
}
