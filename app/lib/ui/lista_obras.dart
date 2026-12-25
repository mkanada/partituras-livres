import 'dart:async';

import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'botao_compartilhar.dart';
import 'estado_app.dart';
import 'linha_obra.dart';
import 'mxl_salvos.dart';
import 'tela_detalhe.dart';

/// Quantas obras entram por página na lista.
const int tamanhoPagina = 300;

/// Lista paginada de obras (passo 16), usada por compositor, níveis e busca.
/// Toque longo seleciona várias; a barra de baixo escolhe o formato (lembrado)
/// e baixa todas de uma vez. Com todas as marcadas já baixadas, também dá para
/// compartilhar o MusicXML delas.
class ListaObras extends StatefulWidget {
  const ListaObras({
    super.key,
    required this.estado,
    required this.carregarPagina,
    required this.mostrarCompositor,
    this.mostrarLicao = false,
    this.cabecalho,
    this.mensagemVazia,
  });

  final EstadoApp estado;

  /// Devolve a página que começa em [offset] (até [tamanhoPagina] obras).
  final Future<List<Work>> Function(int offset) carregarPagina;
  final bool mostrarCompositor;
  final bool mostrarLicao;
  final Widget? cabecalho;
  final String? mensagemVazia;

  @override
  State<ListaObras> createState() => _ListaObrasState();
}

class _ListaObrasState extends State<ListaObras> {
  final List<Work> _obras = [];
  final Set<int> _selecionadas = {};
  bool _carregando = false;
  bool _temMais = false;
  bool _primeira = true;

  bool get _selecionando => _selecionadas.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _carregarMais();
  }

  Future<void> _carregarMais() async {
    if (_carregando) return;
    setState(() => _carregando = true);
    try {
      final pagina = await widget.carregarPagina(_obras.length);
      if (!mounted) return;
      setState(() {
        _obras.addAll(pagina);
        _temMais = pagina.length == tamanhoPagina;
        _carregando = false;
        _primeira = false;
      });
      // A marca de "baixada" chega depois; a lista não espera por ela (a
      // fila pode demorar a abrir, e o indicador de carregando ficaria).
      unawaited(widget.estado.atualizarBaixadas(pagina.map((o) => o.id)));
    } finally {
      if (mounted && _carregando) {
        setState(() {
          _carregando = false;
          _primeira = false;
        });
      }
    }
  }

  void _alternar(Work obra) {
    setState(() {
      if (!_selecionadas.remove(obra.id)) _selecionadas.add(obra.id);
    });
  }

  void _limparSelecao() => setState(_selecionadas.clear);

  /// As obras marcadas, na ordem da lista.
  List<Work> _escolhidas() => [
    for (final o in _obras)
      if (_selecionadas.contains(o.id)) o,
  ];

  Future<void> _baixarSelecionadas() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final escolhidas = _escolhidas();
    try {
      final novos = await widget.estado.baixar(escolhidas);
      if (!mounted) return;
      _limparSelecao();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            novos == 0 ? l.baixarNadaNovo : l.baixarObrasN(escolhidas.length),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l.baixarErro('$e'))));
    }
  }

  Future<void> _baixarUma(Work obra) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final novos = await widget.estado.baixar([obra]);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(novos == 0 ? l.jaNaFila : l.baixandoObra(obra.song)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l.baixarErro('$e'))));
    }
  }

  void _abrir(Work obra) {
    if (_selecionando) {
      _alternar(obra);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TelaDetalhe(estado: widget.estado, obra: obra),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopScope(
      // Com obras marcadas, o voltar só desmarca.
      canPop: !_selecionando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _limparSelecao();
      },
      child: Column(
        children: [
          ?widget.cabecalho,
          Expanded(
            child: ListenableBuilder(
              listenable: widget.estado,
              builder: (context, _) {
                if (!_carregando && !_primeira && _obras.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        widget.mensagemVazia ?? '',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: _obras.length + 1,
                  itemBuilder: (_, i) {
                    if (i == _obras.length) {
                      if (_carregando) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (!_temMais) return const SizedBox(height: 8);
                      return Center(
                        child: TextButton(
                          onPressed: _carregarMais,
                          child: Text(l.carregarMais),
                        ),
                      );
                    }
                    final obra = _obras[i];
                    return LinhaObra(
                      obra: obra,
                      mostrarCompositor: widget.mostrarCompositor,
                      mostrarLicao: widget.mostrarLicao,
                      baixada: widget.estado.baixadas.contains(obra.id),
                      selecionando: _selecionando,
                      selecionada: _selecionadas.contains(obra.id),
                      aoAbrir: () => _abrir(obra),
                      aoSegurar: () => _alternar(obra),
                      aoBaixar: () => _baixarUma(obra),
                    );
                  },
                );
              },
            ),
          ),
          if (_selecionando) _barraSelecao(l),
        ],
      ),
    );
  }

  Widget _barraSelecao(AppLocalizations l) {
    return ListenableBuilder(
      listenable: widget.estado,
      builder: (context, _) => Material(
        elevation: 8,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: l.cancelarSelecao,
                      icon: const Icon(Icons.close),
                      onPressed: _limparSelecao,
                    ),
                    Expanded(
                      child: Text(
                        l.selecionadas(_selecionadas.length),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    MxlSalvos(
                      estado: widget.estado,
                      builder: (context, salvos) {
                        final itens = mxlDeTodas(_escolhidas(), salvos);
                        if (itens.isEmpty) return const SizedBox.shrink();
                        return BotaoCompartilhar(
                          estado: widget.estado,
                          rotulo: l.baixadosCompartilhar,
                          itens: itens,
                          aoCompartilhar: () {
                            if (mounted) _limparSelecao();
                          },
                        );
                      },
                    ),
                  ],
                ),
                SegmentedButton<FormatoDownload>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: FormatoDownload.mxl,
                      label: Text(l.formatoMxl),
                    ),
                    ButtonSegment(
                      value: FormatoDownload.mid,
                      label: Text(l.formatoMidi),
                    ),
                    ButtonSegment(
                      value: FormatoDownload.ambos,
                      label: Text(l.formatoAmbos),
                    ),
                  ],
                  selected: {widget.estado.formato},
                  onSelectionChanged: (s) =>
                      widget.estado.definirFormato(s.first),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.download),
                    label: Text(l.baixarN(_selecionadas.length)),
                    onPressed: _baixarSelecionadas,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
