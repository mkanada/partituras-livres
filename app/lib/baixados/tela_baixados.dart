import 'dart:async';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../diag/diag_log.dart';
import '../download/destino_publico.dart';
import '../download/queue.dart';

/// Tela "Baixados" (passo 15): os arquivos da fila, com "Abrir com…",
/// "Compartilhar" (um ou vários) e "Apagar".
class TelaBaixados extends StatefulWidget {
  const TelaBaixados({super.key, required this.fila});

  final FilaDownload fila;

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
    final resultado = await OpenFilex.open(
      item.caminho,
      type: mimeDoTipo(item.tipo),
    );
    if (!mounted) return;
    final msg = switch (resultado.type) {
      ResultType.done => null,
      ResultType.noAppToOpen => 'Nenhum app instalado abre este arquivo. Instale o MuseScore ou outro editor.',
      ResultType.fileNotFound =>
        'O arquivo não está mais no app. Baixe de novo.',
      ResultType.permissionDenied => 'O Android não deixou abrir o arquivo.',
      ResultType.error => 'Não foi possível abrir: ${resultado.message}',
    };
    if (msg != null) _avisar(msg);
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
      _avisar('Não foi possível compartilhar: $e');
    }
  }

  Future<void> _apagar(ItemDownload item) async {
    final confirma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar arquivo?'),
        content: Text(
          'O arquivo sai do app e da pasta Download. '
          'Dá para baixar de novo depois.\n\n${p.basename(item.caminho)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirma != true) return;
    try {
      await widget.fila.remover(item.id);
    } catch (e, pilha) {
      DiagLog.erro('apagar download', e, pilha);
      _avisar('Não foi possível apagar: $e');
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

  static String _rotulo(ItemDownload i) => switch (i.situacao) {
    Situacao.aguardando => 'Na fila',
    Situacao.baixando => 'Baixando...',
    Situacao.ok =>
      i.destino == null ? 'Salvo no app' : 'Salvo em Download/Partituras PDMX',
    Situacao.erro => 'Erro: ${i.erro ?? 'desconhecido'}',
  };

  @override
  Widget build(BuildContext context) {
    final marcados = _salvos.where((i) => _marcados.contains(i.id)).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _marcados.isEmpty ? 'Baixados' : '${_marcados.length} selecionado(s)',
        ),
        actions: [
          if (_marcados.isNotEmpty)
            IconButton(
              tooltip: 'Compartilhar selecionados',
              icon: const Icon(Icons.share),
              onPressed: () => _compartilhar(marcados),
            ),
          if (_temErro)
            IconButton(
              tooltip: 'Tentar de novo os que deram erro',
              icon: const Icon(Icons.refresh),
              onPressed: _tentarDeNovo,
            ),
        ],
      ),
      body: _itens.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Nada baixado ainda. Abra uma obra e toque em "Baixar".',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              itemCount: _itens.length,
              itemBuilder: (_, n) => _linha(_itens[n]),
            ),
    );
  }

  Widget _linha(ItemDownload item) {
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
        '${item.tipo == 'mxl' ? 'MXL' : 'MIDI'} • ${_rotulo(item)}',
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
      onTap: salvo ? () => _alternar(item) : null,
      trailing: salvo
          ? PopupMenuButton<String>(
              tooltip: 'Ações',
              onSelected: (acao) => switch (acao) {
                'abrir' => _abrirCom(item),
                'compartilhar' => _compartilhar([item]),
                _ => _apagar(item),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'abrir', child: Text('Abrir com…')),
                PopupMenuItem(
                  value: 'compartilhar',
                  child: Text('Compartilhar'),
                ),
                PopupMenuItem(value: 'apagar', child: Text('Apagar')),
              ],
            )
          : null,
    );
  }
}
