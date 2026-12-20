import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';
import 'relatorio.dart';

/// Tela Sobre (passo 16): créditos do PDMX (CC BY 4.0, com a citação do artigo),
/// origem, versões e o nível. O relatório de diagnóstico fica aqui.
class TelaSobre extends StatelessWidget {
  const TelaSobre({super.key, required this.estado});

  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.sobreTitulo)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: [
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (_, snap) {
              final info = snap.data;
              final versao = info == null
                  ? '…'
                  : '${info.version}+${info.buildNumber}';
              return Text(
                '${l.appTitle}\n${l.sobreVersaoApp(versao)}',
                style: tema.textTheme.titleMedium,
              );
            },
          ),
          const SizedBox(height: 4),
          Text(l.sobreVersaoDados(estado.versaoDados ?? '—')),
          const SizedBox(height: 4),
          Text(l.sobreCodigo),
          const Divider(height: 32),
          Text(l.sobreDados),
          const SizedBox(height: 8),
          SelectableText(l.sobreCitacao),
          const SizedBox(height: 8),
          Text(l.sobreOrigem),
          const Divider(height: 32),
          Text(l.sobreCreditos, style: tema.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l.sobreVerovio),
          const SizedBox(height: 4),
          Text(l.sobreZywny),
          const SizedBox(height: 4),
          Text(l.sobreSoundFont),
          const SizedBox(height: 4),
          Text(l.sobreMutopia),
          const Divider(height: 32),
          Text(l.sobreNivelTitulo, style: tema.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l.niveisExplica),
          const Divider(height: 32),
          OutlinedButton.icon(
            icon: const Icon(Icons.bug_report_outlined),
            label: Text(l.sobreRelatorio),
            onPressed: () => mostrarEnviarRelatorio(context),
          ),
        ],
      ),
    );
  }
}
