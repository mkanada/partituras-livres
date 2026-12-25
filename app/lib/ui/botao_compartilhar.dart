import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../diag/diag_log.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';

/// Botão que compartilha o MusicXML (`.mxl`) de uma ou várias obras. O que
/// ainda não foi baixado é baixado antes; enquanto isso, o botão gira. Se
/// alguma obra não chegar, nada é compartilhado (um método sem uma lição, sem
/// ninguém notar, seria pior que o aviso).
class BotaoCompartilhar extends StatefulWidget {
  const BotaoCompartilhar({
    super.key,
    required this.estado,
    required this.rotulo,
    required this.obras,
    this.aoCompartilhar,
  });

  final EstadoApp estado;
  final String rotulo;

  /// As obras a compartilhar, lidas no toque. `null` = botão desligado.
  final Future<List<Work>> Function()? obras;

  /// Chamado depois de abrir o "Compartilhar" (para desmarcar a seleção).
  final VoidCallback? aoCompartilhar;

  @override
  State<BotaoCompartilhar> createState() => _BotaoCompartilharState();
}

class _BotaoCompartilharState extends State<BotaoCompartilhar>
    with AutomaticKeepAliveClientMixin {
  bool _preparando = false;

  /// Enquanto prepara, o botão continua vivo mesmo rolado para fora da ficha;
  /// descartado, o compartilhar se perderia sem aviso.
  @override
  bool get wantKeepAlive => _preparando;

  void _definirPreparando(bool v) {
    setState(() => _preparando = v);
    updateKeepAlive();
  }

  Future<void> _compartilhar() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final rota = ModalRoute.of(context);
    void avisar(String texto) =>
        messenger.showSnackBar(SnackBar(content: Text(texto)));
    _definirPreparando(true);
    try {
      final obras = [
        for (final o in await widget.obras!())
          if (o.mxl != null) o,
      ];
      if (obras.isEmpty) {
        avisar(l.detSemArquivo);
        return;
      }
      final itens = await widget.estado.mxlDasObras(obras);
      // Quem saiu da tela (ou desmarcou) enquanto baixava desistiu.
      if (!mounted || rota?.isCurrent == false) return;
      final faltam = obras.length - itens.length;
      if (faltam > 0) {
        avisar(l.compartilharIncompleto(faltam));
        return;
      }
      await widget.estado.compartilhar(itens);
      widget.aoCompartilhar?.call();
    } catch (e, pilha) {
      DiagLog.erro('compartilhar obras', e, pilha);
      avisar(l.compartilharErro('$e'));
    } finally {
      if (mounted) _definirPreparando(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = AppLocalizations.of(context);
    return OutlinedButton.icon(
      icon: _preparando
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.share),
      label: Text(_preparando ? l.compartilharPreparando : widget.rotulo),
      onPressed: _preparando || widget.obras == null ? null : _compartilhar,
    );
  }
}
