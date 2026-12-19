import 'package:flutter/material.dart';

import '../ajustes/tela_ajustes.dart';
import '../l10n/gerado/app_localizations.dart';
import 'aba_baixados.dart';
import 'aba_buscar.dart';
import 'aba_compositores.dart';
import 'aba_niveis.dart';
import 'estado_app.dart';
import 'filtros.dart';
import 'tela_inicial.dart';
import 'tela_sobre.dart';

/// Tela principal (passo 16): antes do catálogo, a tela inicial; depois, uma
/// barra inferior com as 4 abas (Compositores, Níveis, Buscar, Baixados).
class CascaPrincipal extends StatefulWidget {
  const CascaPrincipal({super.key, required this.estado});

  final EstadoApp estado;

  @override
  State<CascaPrincipal> createState() => _CascaPrincipalState();
}

class _CascaPrincipalState extends State<CascaPrincipal> {
  int _aba = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.estado,
      builder: (context, _) {
        if (widget.estado.catalogo == null) {
          return TelaInicial(estado: widget.estado);
        }
        final l = AppLocalizations.of(context);
        final titulos = [
          l.navComposers,
          l.navLevels,
          l.navSearch,
          l.navDownloads,
        ];
        return Scaffold(
          appBar: AppBar(
            title: Text(titulos[_aba]),
            actions: [
              // O filtro vale para as abas de obras, não para Baixados.
              if (_aba != 3)
                IconButton(
                  tooltip: l.filtrosTitulo,
                  icon: Icon(
                    widget.estado.filtro.ativo
                        ? Icons.filter_alt
                        : Icons.filter_alt_outlined,
                  ),
                  onPressed: () => mostrarFiltros(context, widget.estado),
                ),
              IconButton(
                tooltip: l.ajustesTitulo,
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TelaAjustes()),
                ),
              ),
              IconButton(
                tooltip: l.sobreTitulo,
                icon: const Icon(Icons.info_outline),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TelaSobre(estado: widget.estado),
                  ),
                ),
              ),
            ],
          ),
          body: IndexedStack(
            index: _aba,
            children: [
              AbaCompositores(estado: widget.estado),
              AbaNiveis(estado: widget.estado),
              AbaBuscar(estado: widget.estado),
              AbaBaixados(estado: widget.estado),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _aba,
            onDestinationSelected: (i) => setState(() => _aba = i),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person),
                label: l.navComposers,
              ),
              NavigationDestination(
                icon: const Icon(Icons.stacked_bar_chart_outlined),
                selectedIcon: const Icon(Icons.stacked_bar_chart),
                label: l.navLevels,
              ),
              NavigationDestination(
                icon: const Icon(Icons.search),
                label: l.navSearch,
              ),
              NavigationDestination(
                icon: const Icon(Icons.download_done_outlined),
                selectedIcon: const Icon(Icons.download_done),
                label: l.navDownloads,
              ),
            ],
          ),
        );
      },
    );
  }
}
