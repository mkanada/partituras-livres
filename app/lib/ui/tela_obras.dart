import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';
import 'filtros.dart';
import 'lista_obras.dart';

/// Obras de um compositor (com filtro pelo título) ou de uma faixa de nível.
class TelaObras extends StatefulWidget {
  const TelaObras.compositor({
    super.key,
    required this.estado,
    required this.compositor,
    required this.titulo,
  }) : nivelMin = null,
       nivelMax = null;

  const TelaObras.nivel({
    super.key,
    required this.estado,
    required this.nivelMin,
    required this.nivelMax,
    required this.titulo,
  }) : compositor = null;

  final EstadoApp estado;
  final String titulo;

  /// Nome do compositor; vazio = desconhecido. Nulo na lista por nível.
  final String? compositor;
  final int? nivelMin;
  final int? nivelMax;

  @override
  State<TelaObras> createState() => _TelaObrasState();
}

class _TelaObrasState extends State<TelaObras> {
  String _texto = '';

  bool get _porCompositor => widget.compositor != null;

  Future<List<Work>> _pagina(int offset) {
    final cat = widget.estado.catalogo!;
    final f = widget.estado.filtro;
    if (_porCompositor) {
      return cat.worksOfComposer(
        widget.compositor!,
        filter: _texto,
        order: f.ordem ?? Ordem.nome,
        minLevel: f.minNivel,
        maxLevel: f.maxNivel,
        onlyDedup: f.semDuplicatas,
        minRating: f.minEstrelas,
        origin: f.origem,
        offset: offset,
      );
    }
    return cat.worksByLevel(
      widget.nivelMin!,
      widget.nivelMax!,
      order: f.ordem ?? Ordem.nivel,
      onlyDedup: f.semDuplicatas,
      minRating: f.minEstrelas,
      origin: f.origem,
      offset: offset,
    );
  }

  Future<int> _contar() {
    final cat = widget.estado.catalogo!;
    final f = widget.estado.filtro;
    if (_porCompositor) {
      return cat.countWorksOfComposer(
        widget.compositor!,
        filter: _texto,
        minLevel: f.minNivel,
        maxLevel: f.maxNivel,
        onlyDedup: f.semDuplicatas,
        minRating: f.minEstrelas,
        origin: f.origem,
      );
    }
    return cat.countByLevel(
      widget.nivelMin!,
      widget.nivelMax!,
      onlyDedup: f.semDuplicatas,
      minRating: f.minEstrelas,
      origin: f.origem,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titulo, overflow: TextOverflow.ellipsis),
        actions: [
          ListenableBuilder(
            listenable: widget.estado,
            builder: (context, _) => IconButton(
              tooltip: l.filtrosTitulo,
              icon: Icon(
                widget.estado.filtro.ativo
                    ? Icons.filter_alt
                    : Icons.filter_alt_outlined,
              ),
              onPressed: () => mostrarFiltros(context, widget.estado),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.estado,
        builder: (context, _) {
          final chave = Object.hash(_texto, widget.estado.filtro);
          return Column(
            children: [
              if (_porCompositor)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: l.obrasFiltrar,
                      isDense: true,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _texto = v),
                  ),
                ),
              FutureBuilder<int>(
                key: ValueKey(chave),
                future: _contar(),
                builder: (_, snap) => Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      snap.hasData ? l.obrasCount(snap.data!) : '',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListaObras(
                  key: ValueKey(chave),
                  estado: widget.estado,
                  carregarPagina: _pagina,
                  mostrarCompositor: !_porCompositor,
                  mensagemVazia: l.semObras,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
