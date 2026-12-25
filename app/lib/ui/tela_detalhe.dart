import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../catalog/catalog.dart';
import '../diag/diag_log.dart';
import '../download/queue.dart';
import '../l10n/gerado/app_localizations.dart';
import '../viewer/tela_partitura.dart';
import 'botao_compartilhar.dart';
import 'estado_app.dart';
import 'licenca.dart';
import 'motivo_nivel.dart';

/// Ficha da obra (passos 16 e 20): o nível exato (D16) e, logo abaixo, as
/// ações (baixar MXL e MIDI; com o MXL já baixado, também ver e tocar),
/// visíveis sem rolar; depois o motivo
/// do nível e os dados. Deitado, duas colunas: nível e ações à esquerda,
/// motivo e dados à direita. Campos vazios não aparecem; a explicação do
/// nível fica atrás do ⓘ.
class TelaDetalhe extends StatefulWidget {
  const TelaDetalhe({super.key, required this.estado, required this.obra});

  final EstadoApp estado;
  final Work obra;

  @override
  State<TelaDetalhe> createState() => _TelaDetalheState();
}

class _TelaDetalheState extends State<TelaDetalhe> {
  EstadoApp get estado => widget.estado;
  Work get obra => widget.obra;

  /// Os arquivos desta obra já salvos no app, por tipo (`mxl` e `mid`).
  Map<String, ItemDownload> _salvos = const {};
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    unawaited(_acompanharFila());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  /// Lê o que já foi baixado e relê a cada mudança na fila: "Ver" e "Tocar"
  /// aparecem assim que o download termina.
  Future<void> _acompanharFila() async {
    try {
      final fila = await estado.fila();
      if (!mounted) return;
      _sub = fila.mudancas.listen((_) => _lerSalvos(fila));
      await _lerSalvos(fila);
    } catch (e, pilha) {
      DiagLog.erro('ler downloads da obra', e, pilha);
    }
  }

  Future<void> _lerSalvos(FilaDownload fila) async {
    final itens = await fila.itens(situacao: Situacao.ok);
    if (!mounted) return;
    setState(() {
      _salvos = {
        for (final i in itens)
          if (i.obraId == obra.id) i.tipo: i,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(obra.song, overflow: TextOverflow.ellipsis)),
      body: ListenableBuilder(
        listenable: estado,
        builder: (context, _) {
          final baixada = _salvos.isNotEmpty;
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

  /// Baixar MXL e baixar MIDI; antes deles, ver e tocar, que só existem com o
  /// MXL já baixado; depois, compartilhar o MXL (que baixa antes, se preciso).
  /// Em pé, um embaixo do outro; deitado ([emGrade]), dois por linha, com o
  /// compartilhar na linha inteira.
  List<Widget> _acoes(
    BuildContext context,
    AppLocalizations l,
    ThemeData tema, {
    required bool emGrade,
  }) {
    final salvo = _salvos['mxl'];
    final ver = FilledButton.tonalIcon(
      icon: const Icon(Icons.visibility_outlined),
      label: Text(l.verPartitura),
      onPressed: salvo == null ? null : () => _verPartitura(salvo),
    );
    final tocar = FilledButton.tonalIcon(
      icon: const Icon(Icons.play_arrow),
      label: Text(l.verPlay),
      onPressed: salvo == null ? null : () => _verPartitura(salvo, tocar: true),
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
    final compartilhar = BotaoCompartilhar(
      key: const Key('compartilhar-obra'),
      estado: estado,
      rotulo: l.baixadosCompartilhar,
      obras: obra.mxl == null ? null : () async => [obra],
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
      return [
        if (salvo != null) par(ver, tocar),
        par(mxl, midi),
        // A chave do botão não muda quando "Ver" e "Tocar" aparecem, para ele
        // não perder o estado no meio do download.
        SizedBox(
          key: const Key('linha-compartilhar'),
          width: double.infinity,
          child: compartilhar,
        ),
        ?aviso,
      ];
    }
    return [
      for (final b in [
        if (salvo != null) ...[ver, tocar],
        mxl,
        midi,
      ])
        Padding(padding: const EdgeInsets.only(bottom: 8), child: b),
      Padding(
        key: const Key('linha-compartilhar'),
        padding: const EdgeInsets.only(bottom: 8),
        child: SizedBox(width: double.infinity, child: compartilhar),
      ),
      ?aviso,
    ];
  }

  /// Os dados da obra, sem os campos vazios.
  List<Widget> _dados(BuildContext context, AppLocalizations l) {
    final avaliacoes = obra.nRatings ?? 0;
    return [
      _linha(l.detCompositor, obra.composerDisplay),
      if (obra.method.isNotEmpty && obra.lesson != null)
        _linha(l.detMetodo, l.detMetodoValor(obra.method, obra.lesson!)),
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

  /// Abre a partitura do MXL salvo no app. Com [tocar], ela já começa a tocar.
  void _verPartitura(ItemDownload mxl, {bool tocar = false}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TelaPartitura(
          caminho: mxl.caminho,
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
