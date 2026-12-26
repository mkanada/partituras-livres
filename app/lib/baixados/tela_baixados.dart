import 'dart:async';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;

import '../andamento/andamentos_gravados.dart';
import '../diag/diag_log.dart';
import '../download/compartilhar.dart';
import '../download/destino_publico.dart';
import '../download/queue.dart';
import '../viewer/tela_partitura.dart';
import '../l10n/gerado/app_localizations.dart';

/// Tela "Baixados" (passos 15, 16 e 20): uma linha por obra, com os formatos
/// (MXL, MIDI) dentro, em três seções: na fila, com erro e salvos. Puxar a
/// lista para baixo recarrega. O toque longo entra no modo de seleção (só
/// então aparecem as caixas de marcar) para compartilhar várias de uma vez.
/// Na aba inferior ([embutida]), sem a barra do topo da tela própria.
class TelaBaixados extends StatefulWidget {
  const TelaBaixados({super.key, required this.fila, this.embutida = false});

  final FilaDownload fila;
  final bool embutida;

  @override
  State<TelaBaixados> createState() => _TelaBaixadosState();
}

/// Uma obra numa seção: os arquivos dela que estão naquela situação.
class _Grupo {
  _Grupo(this.obraId, this.secao);

  final int obraId;
  final _Secao secao;
  final List<ItemDownload> itens = [];

  /// O nome da obra, tirado do nome do primeiro arquivo.
  String get titulo => p.basenameWithoutExtension(itens.first.caminho);

  ItemDownload? get mxl {
    for (final i in itens) {
      if (i.tipo == 'mxl') return i;
    }
    return null;
  }

  /// Chave do grupo para a seleção.
  String get chave => '$obraId-${secao.name}';
}

enum _Secao { fila, erro, salvos }

_Secao _secaoDe(Situacao s) => switch (s) {
  Situacao.aguardando || Situacao.baixando => _Secao.fila,
  Situacao.erro => _Secao.erro,
  Situacao.ok => _Secao.salvos,
};

class _TelaBaixadosState extends State<TelaBaixados> {
  List<ItemDownload> _itens = [];

  /// Grupos salvos marcados ([_Grupo.chave]). Vazio = fora do modo de seleção.
  final Set<String> _marcados = {};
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
      final salvos = _agrupar(lista)
          .where((g) => g.secao == _Secao.salvos)
          .map((g) => g.chave)
          .toSet();
      _marcados.removeWhere((c) => !salvos.contains(c));
    });
  }

  /// Os grupos, na ordem da fila: uma obra por seção.
  static List<_Grupo> _agrupar(List<ItemDownload> itens) {
    final grupos = <String, _Grupo>{};
    for (final i in itens) {
      final secao = _secaoDe(i.situacao);
      final g = grupos.putIfAbsent(
        '${i.obraId}-${secao.name}',
        () => _Grupo(i.obraId, secao),
      );
      g.itens.add(i);
    }
    return grupos.values.toList();
  }

  bool get _selecionando => _marcados.isNotEmpty;

  void _alternar(_Grupo g) {
    setState(() {
      if (!_marcados.remove(g.chave)) _marcados.add(g.chave);
    });
  }

  Future<void> _abrirCom(ItemDownload item) async {
    final l = AppLocalizations.of(context);
    final String caminho;
    try {
      caminho = await arquivoParaExportar(item.caminho);
    } catch (e, pilha) {
      DiagLog.erro('abrir com', e, pilha);
      if (mounted) _avisar(l.abrirErro('$e'));
      return;
    }
    final resultado = await OpenFilex.open(
      caminho,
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
      await compartilharArquivos(paraCompartilhar(itens));
    } catch (e, pilha) {
      DiagLog.erro('compartilhar', e, pilha);
      if (mounted) _avisar(AppLocalizations.of(context).compartilharErro('$e'));
    }
  }

  Future<void> _apagar(_Grupo g) async {
    final l = AppLocalizations.of(context);
    final confirma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.baixadosApagarTitulo),
        content: Text(
          l.baixadosApagarCorpo(
            g.itens.map((i) => p.basename(i.caminho)).join('\n'),
          ),
        ),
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
      for (final i in g.itens) {
        await widget.fila.remover(i.id);
      }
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

  static String _formato(AppLocalizations l, ItemDownload i) =>
      i.tipo == 'mxl' ? l.formatoMxl : l.formatoMidi;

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
    final grupos = _agrupar(_itens);
    final marcados = [
      for (final g in grupos)
        if (_marcados.contains(g.chave)) ...g.itens,
    ];
    final lista = RefreshIndicator(
      onRefresh: _recarregar,
      child: grupos.isEmpty
          ? ListView(
              // Rolável mesmo vazia, para o puxar funcionar.
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l.baixadosVazio, textAlign: TextAlign.center),
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                for (final (secao, titulo) in [
                  (_Secao.fila, l.baixadosSecaoFila),
                  (_Secao.erro, l.baixadosSecaoErro),
                  (_Secao.salvos, l.baixadosSecaoSalvos),
                ])
                  if (grupos.any((g) => g.secao == secao)) ...[
                    _cabecalho(titulo),
                    for (final g in grupos)
                      if (g.secao == secao) _linha(l, g),
                  ],
              ],
            ),
    );
    final barraSelecao = Row(
      children: [
        IconButton(
          tooltip: l.cancelarSelecao,
          icon: const Icon(Icons.close),
          onPressed: () => setState(_marcados.clear),
        ),
        Expanded(
          child: Text(
            l.selecionadas(_marcados.length),
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: l.baixadosCompartilharSel,
          icon: const Icon(Icons.share),
          onPressed: () => _compartilhar(marcados),
        ),
      ],
    );
    if (widget.embutida) {
      return SafeArea(
        child: Column(
          children: [
            if (_selecionando)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: barraSelecao,
              ),
            Expanded(child: lista),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selecionando ? l.selecionadas(_marcados.length) : l.navDownloads,
        ),
        actions: [
          if (_selecionando)
            IconButton(
              tooltip: l.baixadosCompartilharSel,
              icon: const Icon(Icons.share),
              onPressed: () => _compartilhar(marcados),
            ),
        ],
      ),
      body: lista,
    );
  }

  Widget _cabecalho(String titulo) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      titulo,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );

  /// Os formatos do grupo, cada um num selo, e a situação do primeiro.
  Widget _subtitulo(AppLocalizations l, _Grupo g) {
    final tema = Theme.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final i in g.itens)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: tema.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              _formato(l, i),
              style: tema.textTheme.labelSmall?.copyWith(
                color: tema.colorScheme.onSecondaryContainer,
              ),
            ),
          ),
        Text(
          _rotulo(l, g.itens.first),
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  Widget _linha(AppLocalizations l, _Grupo g) {
    final tema = Theme.of(context);
    final titulo = Text(g.titulo, overflow: TextOverflow.ellipsis);
    switch (g.secao) {
      case _Secao.fila:
        return ListTile(
          leading: const Icon(Icons.hourglass_empty),
          title: titulo,
          subtitle: _subtitulo(l, g),
        );
      case _Secao.erro:
        return ListTile(
          leading: Icon(Icons.error_outline, color: tema.colorScheme.error),
          title: titulo,
          subtitle: _subtitulo(l, g),
          trailing: TextButton(
            onPressed: _tentarDeNovo,
            child: Text(l.tentarDeNovo),
          ),
        );
      case _Secao.salvos:
        final mxl = g.mxl;
        final marcado = _marcados.contains(g.chave);
        return ListTile(
          selected: marcado,
          leading: _selecionando
              ? Checkbox(value: marcado, onChanged: (_) => _alternar(g))
              : const Icon(Icons.description_outlined),
          title: titulo,
          subtitle: _subtitulo(l, g),
          onLongPress: () => _alternar(g),
          onTap: () {
            if (_selecionando) {
              _alternar(g);
            } else if (mxl != null) {
              _verPartitura(mxl);
            } else {
              _abrirCom(g.itens.first);
            }
          },
          trailing: _selecionando
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (mxl != null)
                      IconButton(
                        tooltip: l.verPlay,
                        icon: const Icon(Icons.play_arrow),
                        onPressed: () => _verPartitura(mxl, tocar: true),
                      ),
                    PopupMenuButton<String>(
                      tooltip: l.baixadosAcoes,
                      onSelected: (acao) {
                        if (acao == 'ver' && mxl != null) {
                          _verPartitura(mxl);
                        } else if (acao == 'compartilhar') {
                          _compartilhar(g.itens);
                        } else if (acao == 'apagar') {
                          _apagar(g);
                        } else if (acao.startsWith('abrir:')) {
                          final id = int.parse(acao.substring(6));
                          _abrirCom(g.itens.firstWhere((i) => i.id == id));
                        }
                      },
                      itemBuilder: (_) => [
                        if (mxl != null)
                          PopupMenuItem(
                            value: 'ver',
                            child: Text(l.baixadosVerPartitura),
                          ),
                        for (final i in g.itens)
                          PopupMenuItem(
                            value: 'abrir:${i.id}',
                            child: Text(
                              '${l.baixadosAbrirCom} (${_formato(l, i)})',
                            ),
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
                ),
        );
    }
  }
}
