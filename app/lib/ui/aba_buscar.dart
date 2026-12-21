import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';
import 'lista_obras.dart';

/// Aba "Buscar" (passo 16): busca em música, título, compositor e artista,
/// com os filtros do app (nível, sem duplicatas, ordem).
class AbaBuscar extends StatefulWidget {
  const AbaBuscar({super.key, required this.estado});

  final EstadoApp estado;

  @override
  State<AbaBuscar> createState() => _AbaBuscarState();
}

class _AbaBuscarState extends State<AbaBuscar> {
  String _termo = '';

  Future<List<Work>> _pagina(int offset) {
    final f = widget.estado.filtro;
    return widget.estado.catalogo!.search(
      _termo,
      order: f.ordem ?? Ordem.relevancia,
      onlyDedup: f.semDuplicatas,
      minRating: f.minEstrelas,
      minLevel: f.minNivel,
      maxLevel: f.maxNivel,
      origin: f.origem,
      offset: offset,
    );
  }

  Future<int> _contar() {
    final f = widget.estado.filtro;
    return widget.estado.catalogo!.countSearch(
      _termo,
      onlyDedup: f.semDuplicatas,
      minRating: f.minEstrelas,
      minLevel: f.minNivel,
      maxLevel: f.maxNivel,
      origin: f.origem,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.estado,
      builder: (context, _) {
        final vazio = _termo.trim().isEmpty;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                autofocus: false,
                decoration: InputDecoration(
                  hintText: l.buscaDica,
                  isDense: true,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _termo = v),
              ),
            ),
            if (vazio)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      l.buscaInicio,
                      textAlign: TextAlign.center,
                      style: tema.textTheme.bodyMedium,
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: ListaObras(
                  key: ValueKey(Object.hash(_termo, widget.estado.filtro)),
                  estado: widget.estado,
                  carregarPagina: _pagina,
                  mostrarCompositor: true,
                  mensagemVazia: l.buscaVazia(_termo.trim()),
                  cabecalho: FutureBuilder<int>(
                    key: ValueKey(Object.hash(_termo, widget.estado.filtro)),
                    future: _contar(),
                    builder: (_, snap) => Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          snap.hasData ? l.buscaResultados(snap.data!) : '',
                          style: tema.textTheme.labelLarge,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
