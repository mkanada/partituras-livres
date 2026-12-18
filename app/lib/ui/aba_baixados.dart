import 'package:flutter/material.dart';

import '../baixados/tela_baixados.dart';
import '../download/queue.dart';
import 'estado_app.dart';

/// Aba "Baixados" (passo 16): a tela do passo 15 dentro da barra inferior.
class AbaBaixados extends StatelessWidget {
  const AbaBaixados({super.key, required this.estado});

  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<FilaDownload>(
      future: estado.fila(),
      builder: (_, snap) {
        if (snap.hasError) {
          return Center(child: Text('${snap.error}'));
        }
        final fila = snap.data;
        if (fila == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return TelaBaixados(fila: fila, embutida: true);
      },
    );
  }
}
