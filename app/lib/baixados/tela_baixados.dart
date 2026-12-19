import 'dart:async';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../diag/diag_log.dart';
import '../download/destino_publico.dart';
import '../download/queue.dart';
import '../viewer/tela_partitura.dart';
import '../l10n/gerado/app_localizations.dart';

/// Tela "Baixados" (passos 15 e 16): os arquivos da fila, com "Abrir com…",
/// "Compartilhar" (um ou vários) e "Apagar". Na aba inferior ([embutida]), sem
/// a barra do topo da tela própria.
class TelaBaixados extends StatefulWidget {
  const TelaBaixados({super.key, required this.fila, this.embutida = false});

  final FilaDownload fila;
  final bool embutida;

  @override
  State<TelaBaixados> createState() => _TelaBaixadosState();
}

class _TelaBaixadosState extends State<TelaBaixados> {
  List<ItemDownload> _itens = [];
  final Set<int> _marcados = {};
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _recarregar();
    _sub = widget.fila.mudancas.listen((_) => _recarregar());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _recarregar() async {
    final lista = await widget.fila.itens();
    if (!mounted) return;
    setState(() {
      _itens = lista;
      // Só fica marcado o que ainda está salvo.
      _marcados.removeWhere(
        (id) => !lista.any((i) => i.id == id && i.situacao == Situacao.ok),
      );
    });
  }

  List<ItemDownload> get _salvos =>
      _itens.where((i) => i.situacao == Situacao.ok).toList();

  bool get _temErro => _itens.any((i) => i.situacao == Situacao.erro);

  void _alternar(ItemDownload item) {
    setState(() {
      if (!_marcados.remove(item.id)) _marcados.add(item.id);
    });
  }

  Future<void> _abrirCom(ItemDownload item) async {
    final l = AppLocalizations.of(context);
    final resultado = await OpenFilex.open(
      item.caminho,
      type: mimeDoTipo(item.tipo),
    );
    if (!mounted) return;
    final msg = switch (resultado.type) {
      ResultType.done => null,
      ResultType.noAppToOpen => l.abrirNenhumApp,
      ResultType.fileNotFound => l.abrirSumiu,
      ResultType.permissionDenied => l.abrirNegado,
      ResultType.error => l.abrirErro(resultado.message),
    };
    if (msg != null) _avisar(msg);
  }

  void _verPartitura(ItemDownload item, {bool tocar = false}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TelaPartitura(
          caminho: item.caminho,
          titulo: p.basenameWithoutExtension(item.caminho),
          tocarAoAbrir: tocar,
        ),
      ),
    );
  }

  Future<void> _compartilhar(List<ItemDownload> itens) async {
    if (itens.isEmpty) return;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            for (final i in itens)
              XFile(
                i.caminho,
                mimeType: mimeDoTipo(i.tipo),
                name: p.basename(i.caminho),
              ),
          ],
        ),
      );
    } catch (e, pilha) {
      DiagLog.erro('compartilhar', e, pilha);
      if (mounted) _avisar(AppLocalizations.of(context).compartilharErro('$e'));
    }
  }

  Future<void> _apagar(ItemDownload item) async {
    final l = AppLocalizations.of(context);
    final confirma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.baixadosApagarTitulo),
        content: Text(l.baixadosApagarCorpo(p.basename(item.caminho))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.baixadosApagar),
          ),
        ],
      ),
    );
    if (confirma != true) return;
    try {
      await widget.fila.remover(item.id);
    } catch (e, pilha) {
      DiagLog.erro('apagar download', e, pilha);
      if (mounted) _avisar(l.apagarErro('$e'));
    }
  }

  Future<void> _tentarDeNovo() async {
    await widget.fila.tentarDeNovo();
    unawaited(widget.fila.iniciar());
    await _recarregar();
  }

  void _avisar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  static String _rotulo(AppLocalizations l, ItemDownload i) =>
      switch (i.situacao) {
        Situacao.aguardando => l.situacaoNaFila,
        Situacao.baixando => l.situacaoBaixando,
        Situacao.ok =>
          i.destino == null ? l.situacaoSalvoApp : l.situacaoSalvoDownload,
        Situacao.erro => l.situacaoErro(i.erro ?? l.erroDesconhecido),
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final marcados = _salvos.where((i) => _marcados.contains(i.id)).toList();
    final acoes = Row(
      children: [
        Expanded(
          child: Text(
            _marcados.isEmpty ? '' : l.selecionadas(_marcados.length),
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (_marcados.isNotEmpty)
          IconButton(
            tooltip: l.baixadosCompartilharSel,
            icon: const Icon(Icons.share),
            onPressed: () => _compartilhar(marcados),
          ),
        if (_temErro)
          IconButton(
            tooltip: l.baixadosTentarNovo,
            icon: const Icon(Icons.refresh),
            onPressed: _tentarDeNovo,
          ),
      ],
    );
    final lista = _itens.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l.baixadosVazio, textAlign: TextAlign.center),
            ),
          )
        : ListView.builder(
            itemCount: _itens.length,
            itemBuilder: (_, n) => _linha(l, _itens[n]),
          );
    if (widget.embutida) {
      return SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: acoes,
            ),
            Expanded(child: lista),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _marcados.isEmpty ? l.navDownloads : l.selecionadas(_marcados.length),
        ),
        actions: [
          if (_marcados.isNotEmpty)
            IconButton(
              tooltip: l.baixadosCompartilharSel,
              icon: const Icon(Icons.share),
              onPressed: () => _compartilhar(marcados),
            ),
          if (_temErro)
            IconButton(
              tooltip: l.baixadosTentarNovo,
              icon: const Icon(Icons.refresh),
              onPressed: _tentarDeNovo,
            ),
        ],
      ),
      body: lista,
    );
  }

  Widget _linha(AppLocalizations l, ItemDownload item) {
    final salvo = item.situacao == Situacao.ok;
    return ListTile(
      leading: salvo
          ? Checkbox(
              value: _marcados.contains(item.id),
              onChanged: (_) => _alternar(item),
            )
          : Icon(
              item.situacao == Situacao.erro
                  ? Icons.error_outline
                  : Icons.hourglass_empty,
              color: item.situacao == Situacao.erro
                  ? Theme.of(context).colorScheme.error
                  : null,
            ),
      title: Text(
        p.basenameWithoutExtension(item.caminho),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${item.tipo == 'mxl' ? l.formatoMxl : l.formatoMidi} • ${_rotulo(l, item)}',
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
      onTap: salvo ? () => _alternar(item) : null,
      trailing: salvo
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.tipo == 'mxl')
                  IconButton(
                    tooltip: l.verPlay,
                    icon: const Icon(Icons.play_arrow),
                    onPressed: () => _verPartitura(item, tocar: true),
                  ),
                PopupMenuButton<String>(
                  tooltip: l.baixadosAcoes,
                  onSelected: (acao) => switch (acao) {
                    'abrir' => _abrirCom(item),
                    'ver' => Future<void>(() => _verPartitura(item)),
                    'compartilhar' => _compartilhar([item]),
                    _ => _apagar(item),
                  },
                  itemBuilder: (_) => [
                    if (item.tipo == 'mxl')
                      PopupMenuItem(
                        value: 'ver',
                        child: Text(l.baixadosVerPartitura),
                      ),
                    PopupMenuItem(
                      value: 'abrir',
                      child: Text(l.baixadosAbrirCom),
                    ),
                    PopupMenuItem(
                      value: 'compartilhar',
                      child: Text(l.baixadosCompartilhar),
                    ),
                    PopupMenuItem(
                      value: 'apagar',
                      child: Text(l.baixadosApagar),
                    ),
                  ],
                ),
              ],
            )
          : null,
    );
  }
}
