import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';
import 'tela_obras.dart';

/// Aba "Compositores" (passo 16): lista com busca, ordenação A–Z ou por número
/// de obras. Toque abre as obras daquele compositor.
class AbaCompositores extends StatefulWidget {
  const AbaCompositores({super.key, required this.estado});

  final EstadoApp estado;

  @override
  State<AbaCompositores> createState() => _AbaCompositoresState();
}

class _AbaCompositoresState extends State<AbaCompositores> {
  String _filtro = '';
  bool _porContagem = false;
  List<Composer> _lista = [];
  FiltroObras? _filtroCarregado;
  Catalog? _catalogoCarregado;

  @override
  void initState() {
    super.initState();
    widget.estado.addListener(_aoMudarEstado);
    _carregar();
  }

  @override
  void dispose() {
    widget.estado.removeListener(_aoMudarEstado);
    super.dispose();
  }

  void _aoMudarEstado() {
    // Só recarrega quando o filtro ou o catálogo mudam; o resto não importa aqui.
    if (!identical(_filtroCarregado, widget.estado.filtro) ||
        !identical(_catalogoCarregado, widget.estado.catalogo)) {
      _carregar();
    }
  }

  Future<void> _carregar() async {
    final cat = widget.estado.catalogo;
    final f = widget.estado.filtro;
    if (cat == null) return;
    final lista = await cat.composers(
      filter: _filtro,
      sortByCount: _porContagem,
      minLevel: f.minNivel,
      maxLevel: f.maxNivel,
      onlyDedup: f.semDuplicatas,
      minRating: f.minEstrelas,
      origin: f.origem,
    );
    if (!mounted) return;
    setState(() {
      _lista = lista;
      _filtroCarregado = f;
      _catalogoCarregado = cat;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: l.compFiltrar,
                    isDense: true,
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (v) {
                    _filtro = v;
                    _carregar();
                  },
                ),
              ),
              IconButton(
                tooltip: _porContagem
                    ? l.compOrdenarNome
                    : l.compOrdenarContagem,
                icon: Icon(
                  _porContagem
                      ? Icons.sort_by_alpha
                      : Icons.format_list_numbered,
                ),
                onPressed: () {
                  setState(() => _porContagem = !_porContagem);
                  _carregar();
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _lista.length,
            itemBuilder: (_, i) {
              final c = _lista[i];
              return ListTile(
                title: Text(
                  c.name.isEmpty ? l.compDesconhecido : c.name,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(
                  '${c.count}',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TelaObras.compositor(
                      estado: widget.estado,
                      compositor: c.name,
                      titulo: c.name.isEmpty ? l.compDesconhecido : c.name,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
