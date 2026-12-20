import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../download/queue.dart';
import '../l10n/gerado/app_localizations.dart';
import '../viewer/tela_partitura.dart';
import 'estado_app.dart';
import 'licenca.dart';
import 'motivo_nivel.dart';

/// Ficha da obra (passo 16): o nível exato (D16) com o motivo, os dados e os
/// botões de baixar MXL e MIDI.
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
          // Embaixo, a folga da barra de navegação do Android (o corpo passa
          // por trás dela); sem isso, o último botão fica coberto.
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            children: [
              _blocoNivel(l, tema, motivos),
              const SizedBox(height: 16),
              _linha(l.detCompositor, obra.composerDisplay),
              _linha(l.detTitulo, obra.title.isEmpty ? '—' : obra.title),
              _linha(l.detArtista, obra.artist.isEmpty ? '—' : obra.artist),
              _linha(l.detGenero, obra.genres.isEmpty ? '—' : obra.genres),
              _linha(
                l.detLicenca,
                obra.license.isEmpty ? '—' : licencaPorExtenso(l, obra.license),
              ),
              if (obra.source.isNotEmpty) _linha(l.detOrigem, obra.source),
              if (obra.attribution.isNotEmpty)
                _linha(l.detCredito, obra.attribution),
              if (obra.sourceUrl.isNotEmpty)
                _linha(l.detLinkPeca, obra.sourceUrl),
              _linha(l.detVisualizacoes, '${obra.nViews ?? '—'}'),
              if (obra.rating != null)
                _linha(l.detNota, obra.rating!.toStringAsFixed(1)),
              const SizedBox(height: 24),
              if (baixada)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.download_done,
                        color: tema.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(l.detJaBaixada),
                    ],
                  ),
                ),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.visibility_outlined),
                label: Text(l.verPartitura),
                onPressed: obra.mxl == null
                    ? null
                    : () => _verPartitura(context),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.play_arrow),
                label: Text(l.verPlay),
                onPressed: obra.mxl == null
                    ? null
                    : () => _verPartitura(context, tocar: true),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.description_outlined),
                label: Text(l.detBaixarMxl),
                onPressed: obra.mxl == null
                    ? null
                    : () => _baixar(context, FormatoDownload.mxl),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.music_note),
                label: Text(l.detBaixarMidi),
                onPressed: obra.mid == null
                    ? null
                    : () => _baixar(context, FormatoDownload.mid),
              ),
              if (obra.mxl == null || obra.mid == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(l.detSemArquivo, style: tema.textTheme.bodySmall),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _blocoNivel(AppLocalizations l, ThemeData tema, List<String> motivos) {
    final nivel = obra.level;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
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
            const SizedBox(height: 8),
            Text(l.sobreNivelTitulo, style: tema.textTheme.labelLarge),
            Text(l.niveisExplica, style: tema.textTheme.bodySmall),
            if (nivel != null) ...[
              const SizedBox(height: 12),
              Text(l.detPorque, style: tema.textTheme.labelLarge),
              if (motivos.isEmpty)
                Text(l.detSemMotivo)
              else
                for (final m in motivos)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $m'),
                  ),
            ],
          ],
        ),
      ),
    );
  }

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
