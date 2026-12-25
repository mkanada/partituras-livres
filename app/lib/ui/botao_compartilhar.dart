import 'package:flutter/material.dart';

import '../diag/diag_log.dart';
import '../download/queue.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';

/// Botão que compartilha o MusicXML (`.mxl`) já baixado de uma ou várias obras.
/// Só deve aparecer com tudo no aparelho: quem o usa decide isso.
class BotaoCompartilhar extends StatelessWidget {
  const BotaoCompartilhar({
    super.key,
    required this.estado,
    required this.rotulo,
    required this.itens,
    this.aoCompartilhar,
  });

  final EstadoApp estado;
  final String rotulo;

  /// Os arquivos a compartilhar.
  final List<ItemDownload> itens;

  /// Chamado depois de abrir o "Compartilhar" (para desmarcar a seleção).
  final VoidCallback? aoCompartilhar;

  Future<void> _compartilhar(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await estado.compartilhar(itens);
      aoCompartilhar?.call();
    } catch (e, pilha) {
      DiagLog.erro('compartilhar obras', e, pilha);
      messenger.showSnackBar(SnackBar(content: Text(l.compartilharErro('$e'))));
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    icon: const Icon(Icons.share),
    label: Text(rotulo),
    onPressed: () => _compartilhar(context),
  );
}
