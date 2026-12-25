import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';
import 'tela_metodo.dart';

/// Aba "Métodos" (passo 23): os métodos do catálogo. Toque abre as peças na
/// ordem do livro.
class AbaMetodos extends StatefulWidget {
  const AbaMetodos({super.key, required this.estado});

  final EstadoApp estado;

  @override
  State<AbaMetodos> createState() => _AbaMetodosState();
}

class _AbaMetodosState extends State<AbaMetodos> {
  Catalog? _catalogo;
  Future<List<Metodo>>? _metodos;

  /// Lê de novo só quando o catálogo é trocado.
  Future<List<Metodo>>? _ler() {
    final cat = widget.estado.catalogo;
    if (!identical(cat, _catalogo)) {
      _catalogo = cat;
      _metodos = cat?.methods();
    }
    return _metodos;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.estado,
      builder: (context, _) => FutureBuilder<List<Metodo>>(
        future: _ler(),
        builder: (context, snap) {
          final metodos = snap.data;
          if (metodos == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (metodos.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l.metodosVazio, textAlign: TextAlign.center),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final m in metodos)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.menu_book),
                    title: Text(m.name),
                    subtitle: Text(
                      '${l.metodoLicoes(m.lessons)} • '
                      '${l.metodoPecas(m.pieces)}',
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            TelaMetodo(estado: widget.estado, metodo: m),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
