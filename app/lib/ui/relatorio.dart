import 'package:flutter/material.dart';

import '../diag/diag_entrega.dart';
import '../diag/diag_log.dart';
import '../diag/diag_relatorio.dart';
import '../l10n/gerado/app_localizations.dart';

/// Pergunta o que estava fazendo e envia o relatório de diagnóstico pela folha
/// de compartilhar. Fica disponível mesmo com o catálogo carregando (é nessa
/// hora que ele costuma ser útil).
Future<void> mostrarEnviarRelatorio(BuildContext context) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final ctrl = TextEditingController();
  final enviar = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.relTitulo),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.relCorpo),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: l.relOQue,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l.cancelar),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l.enviar),
        ),
      ],
    ),
  );
  // Sem dispose(): o diálogo ainda anima a saída e usa o controlador.
  final texto = ctrl.text;
  if (enviar != true) return;

  try {
    final storage = DiagLog.armazenamento;
    if (storage == null) {
      throw StateError('o registro de diagnóstico não está ligado');
    }
    final agora = DateTime.now();
    final zip = montarRelatorioZip(
      em: agora,
      oQueAconteceu: texto,
      storage: storage,
      estado: DiagLog.snapshot(),
    );
    DiagLog.log('relatorio', 'montado: ${zip.length} bytes; enviando');
    await enviarRelatorio(zip, nomeRelatorio(agora));
  } catch (e, pilha) {
    DiagLog.erro('relatório', e, pilha);
    messenger.showSnackBar(SnackBar(content: Text(l.relErro('$e'))));
  }
}
