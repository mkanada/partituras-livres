import 'package:flutter/material.dart';

import '../ajustes/tela_ajustes.dart';
import '../l10n/gerado/app_localizations.dart';
import 'aba_baixados.dart';
import 'aba_buscar.dart';
import 'aba_compositores.dart';
import 'aba_metodos.dart';
import 'aba_niveis.dart';
import 'chips_filtro.dart';
import 'estado_app.dart';
import 'filtros.dart';
import 'tela_inicial.dart';
import 'tela_sobre.dart';

/// Tela principal (passos 16 e 20): antes do catálogo, a tela inicial; depois,
/// as 5 abas (Compositores, Níveis, Métodos, Buscar, Baixados): numa barra
/// embaixo com o aparelho em pé e numa barra lateral deitado, onde a altura é pouca.
/// Ajustes e Sobre ficam no menu ⋮; os filtros ativos aparecem como chips.
class CascaPrincipal extends StatefulWidget {
  const CascaPrincipal({super.key, required this.estado});

  final EstadoApp estado;

  @override
  State<CascaPrincipal> createState() => _CascaPrincipalState();
}

class _CascaPrincipalState extends State<CascaPrincipal> {
  static const _abaMetodos = 2;
  static const _abaBaixados = 4;

  int _aba = 0;

  @override
  void initState() {
    super.initState();
    widget.estado.salvasAtualizadas.addListener(_avisarAtualizadas);
  }

  @override
  void dispose() {
    widget.estado.salvasAtualizadas.removeListener(_avisarAtualizadas);
    super.dispose();
  }

  void _avisarAtualizadas() {
    final n = widget.estado.salvasAtualizadas.value;
    if (!mounted || n == 0) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).salvasAtualizadas(n)),
      ),
    );
  }

  void _irPara(int aba) => setState(() => _aba = aba);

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
          l.navMethods,
          l.navSearch,
          l.navDownloads,
        ];
        // Os filtros valem para as listas de obras: não para os métodos, que se
        // seguem inteiros, nem para os baixados.
        final comFiltros = _aba != _abaMetodos && _aba != _abaBaixados;
        final destinos = [
          (
            icone: Icons.person_outline,
            selecionado: Icons.person,
            // Com 5 abas em 360 dp, "Compositores" quebraria no meio.
            rotulo: l.navComposersAba,
          ),
          (
            icone: Icons.stacked_bar_chart_outlined,
            selecionado: Icons.stacked_bar_chart,
            rotulo: l.navLevels,
          ),
          (
            icone: Icons.menu_book_outlined,
            selecionado: Icons.menu_book,
            rotulo: l.navMethods,
          ),
          (icone: Icons.search, selecionado: Icons.search, rotulo: l.navSearch),
          (
            icone: Icons.download_done_outlined,
            selecionado: Icons.download_done,
            rotulo: l.navDownloads,
          ),
        ];
        // Deitado, a barra de baixo comeria um quarto da altura.
        final tela = MediaQuery.sizeOf(context);
        final deitado = tela.width > tela.height;
        final corpo = Column(
          children: [
            if (comFiltros) ChipsFiltro(estado: widget.estado),
            Expanded(
              child: IndexedStack(
                index: _aba,
                children: [
                  AbaCompositores(estado: widget.estado),
                  AbaNiveis(estado: widget.estado),
                  AbaMetodos(estado: widget.estado),
                  AbaBuscar(estado: widget.estado),
                  AbaBaixados(estado: widget.estado),
                ],
              ),
            ),
          ],
        );
        final barra = AppBar(
          title: Text(titulos[_aba]),
          actions: [
            if (comFiltros)
              IconButton(
                tooltip: l.filtrosTitulo,
                icon: Icon(
                  widget.estado.filtro.ativo
                      ? Icons.filter_alt
                      : Icons.filter_alt_outlined,
                ),
                onPressed: () => mostrarFiltros(context, widget.estado),
              ),
            PopupMenuButton<String>(
              tooltip: l.maisOpcoes,
              icon: const Icon(Icons.more_vert),
              onSelected: (opcao) => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => opcao == 'ajustes'
                      ? const TelaAjustes()
                      : TelaSobre(estado: widget.estado),
                ),
              ),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'ajustes', child: Text(l.ajustesTitulo)),
                PopupMenuItem(value: 'sobre', child: Text(l.sobreTitulo)),
              ],
            ),
          ],
        );
        if (!deitado) {
          return Scaffold(
            appBar: barra,
            body: corpo,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _aba,
              onDestinationSelected: _irPara,
              destinations: [
                for (final d in destinos)
                  NavigationDestination(
                    icon: Icon(d.icone),
                    selectedIcon: Icon(d.selecionado),
                    label: d.rotulo,
                  ),
              ],
            ),
          );
        }
        // Deitado, a barra lateral ocupa a altura toda (a barra do título fica
        // ao lado dela): só assim as 5 abas cabem num celular de 360 dp. Em
        // tela ainda mais baixa, ela rola.
        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                scrollable: true,
                selectedIndex: _aba,
                onDestinationSelected: _irPara,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final d in destinos)
                    NavigationRailDestination(
                      icon: Icon(d.icone),
                      selectedIcon: Icon(d.selecionado),
                      label: Text(d.rotulo),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(
                // A barra lateral já se afasta do recorte da esquerda.
                child: MediaQuery.removePadding(
                  context: context,
                  removeLeft: true,
                  child: Scaffold(appBar: barra, body: corpo),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
