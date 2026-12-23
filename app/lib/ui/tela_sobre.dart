import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';
import 'relatorio.dart';

/// Onde está o código do app (MIT).
const enderecoDoCodigo = 'https://github.com/mkanada/partituras-livres';

/// Tela Sobre (passos 16 e 20): o nome do app em destaque, as versões, o
/// link do código, os créditos do PDMX (CC BY 4.0, com a citação do artigo),
/// a origem e o nível. O relatório de diagnóstico fica aqui.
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
          Text(l.appTitle, style: tema.textTheme.headlineSmall),
          const SizedBox(height: 8),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (_, snap) {
              final info = snap.data;
              final versao = info == null
                  ? '…'
                  : '${info.version}+${info.buildNumber}';
              return Text(l.sobreVersaoApp(versao));
            },
          ),
          const SizedBox(height: 4),
          Text(l.sobreVersaoDados(estado.versaoDados ?? '—')),
          const SizedBox(height: 4),
          Text(l.sobreCodigo),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.open_in_new),
              label: Text(l.sobreAbrirCodigo),
              onPressed: () => launchUrl(
                Uri.parse(enderecoDoCodigo),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ),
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
          const SizedBox(height: 4),
          Text(l.sobrePianoMidi),
          const SizedBox(height: 4),
          Text(l.sobreInstitutoChopin),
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
