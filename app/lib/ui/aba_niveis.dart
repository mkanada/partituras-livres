import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';
import 'motivo_nivel.dart';
import 'tela_obras.dart';

/// Aba "Níveis" (passo 16): as 5 fases (de 20 níveis cada) com o número de
/// obras. Toque abre a lista da fase.
class AbaNiveis extends StatefulWidget {
  const AbaNiveis({super.key, required this.estado});

  final EstadoApp estado;

  @override
  State<AbaNiveis> createState() => _AbaNiveisState();
}

class _AbaNiveisState extends State<AbaNiveis> {
  List<int> _contagens = const [];
  bool? _dedupCarregado;
  double? _estrelasCarregadas;
  String? _origemCarregada;
  Catalog? _catalogoCarregado;

  @override
  void initState() {
    super.initState();
    widget.estado.addListener(_aoMudarEstado);
    _contar();
  }

  @override
  void dispose() {
    widget.estado.removeListener(_aoMudarEstado);
    super.dispose();
  }

  void _aoMudarEstado() {
    if (_dedupCarregado != widget.estado.filtro.semDuplicatas ||
        _estrelasCarregadas != widget.estado.filtro.minEstrelas ||
        _origemCarregada != widget.estado.filtro.origem ||
        !identical(_catalogoCarregado, widget.estado.catalogo)) {
      _contar();
    }
  }

  Future<void> _contar() async {
    final cat = widget.estado.catalogo;
    if (cat == null) return;
    final dedup = widget.estado.filtro.semDuplicatas;
    final estrelas = widget.estado.filtro.minEstrelas;
    final origem = widget.estado.filtro.origem;
    final lista = <int>[];
    for (var fase = 1; fase <= 5; fase++) {
      final f = faixaDaFase(fase);
      lista.add(
        await cat.countByLevel(
          f.min,
          f.max,
          onlyDedup: dedup,
          minRating: estrelas,
          origin: origem,
        ),
      );
    }
    if (!mounted) return;
    setState(() {
      _contagens = lista;
      _dedupCarregado = dedup;
      _estrelasCarregadas = estrelas;
      _origemCarregada = origem;
      _catalogoCarregado = cat;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l.niveisExplica, style: tema.textTheme.bodyMedium),
          ),
        ),
        const SizedBox(height: 8),
        for (var fase = 1; fase <= 5; fase++)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: tema.colorScheme.secondaryContainer,
                child: Text('$fase'),
              ),
              title: Text(l.fase(fase)),
              subtitle: Text(
                l.faixaNiveis(faixaDaFase(fase).min, faixaDaFase(fase).max),
              ),
              trailing: Text(
                _contagens.length >= fase ? '${_contagens[fase - 1]}' : '',
                style: tema.textTheme.labelLarge,
              ),
              onTap: () {
                final f = faixaDaFase(fase);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TelaObras.nivel(
                      estado: widget.estado,
                      nivelMin: f.min,
                      nivelMax: f.max,
                      titulo: l.faixaNiveis(f.min, f.max),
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
