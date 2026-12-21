import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';

/// Tela da abertura enquanto o catálogo não está pronto (passo 16): explica o
/// download da primeira vez, mostra o progresso e, se falhar, deixa tentar de
/// novo. Sugere o Wi-Fi.
class TelaInicial extends StatelessWidget {
  const TelaInicial({super.key, required this.estado});

  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.appTitle)),
      body: ListenableBuilder(
        listenable: estado,
        builder: (context, _) {
          final erro = estado.fase == FaseCatalogo.erro;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    erro ? Icons.cloud_off : Icons.library_music,
                    size: 56,
                    color: erro
                        ? tema.colorScheme.error
                        : tema.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    erro ? l.inicioErroTitulo : l.inicioTitulo,
                    style: tema.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  if (erro) ...[
                    // O detalhe técnico fica no relatório (Sobre), não aqui.
                    Text(
                      erroDeRede(estado.erro)
                          ? l.inicioSemRede
                          : l.inicioErroOutro,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: estado.iniciar,
                      child: Text(l.tentarDeNovo),
                    ),
                  ] else ...[
                    Text(l.inicioExplica, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: 280,
                      child: LinearProgressIndicator(value: _progresso()),
                    ),
                    const SizedBox(height: 12),
                    Text(_texto(context, l), textAlign: TextAlign.center),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  double? _progresso() {
    if (estado.total <= 0) return null;
    return (estado.recebido / estado.total).clamp(0.0, 1.0);
  }

  String _texto(BuildContext context, AppLocalizations l) {
    final locale = Localizations.localeOf(context).toString();
    String mb(int bytes) => NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: 1,
    ).format(bytes / (1024 * 1024));
    return switch (estado.fase) {
      FaseCatalogo.baixando => l.inicioBaixando(
        '${mb(estado.recebido)} MB',
        '${mb(estado.total)} MB',
      ),
      FaseCatalogo.atualizando => l.inicioAtualizando(
        '${mb(estado.recebido)} MB',
        '${mb(estado.total)} MB',
      ),
      _ => l.inicioPreparando,
    };
  }
}

/// O erro da abertura é de rede (sem internet, servidor fora do ar, tempo
/// esgotado)? Então a mensagem pede para verificar a conexão.
bool erroDeRede(String? erro) {
  if (erro == null) return false;
  return RegExp(
    r'SocketException|HandshakeException|Failed host lookup|ClientException'
    r'|TimeoutException|Connection (refused|reset|closed)|Network is unreachable',
    caseSensitive: false,
  ).hasMatch(erro);
}
