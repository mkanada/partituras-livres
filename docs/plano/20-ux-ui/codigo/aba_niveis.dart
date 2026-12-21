import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'cores_nivel.dart';
import 'estado_app.dart';
import 'motivo_nivel.dart';
import 'tela_obras.dart';

/// Aba "Níveis" (passos 16 e 20): as 5 fases (de 20 níveis cada) com o
/// número de obras, cada uma com a cor da fase. A explicação do nível fica
/// recolhida. Deitado, as fases ficam em grade, todas à vista. Toque abre a
/// lista da fase.
class AbaNiveis extends StatefulWidget {
  const AbaNiveis({super.key, required this.estado});

  final EstadoApp estado;

  @override
  State<AbaNiveis> createState() => _AbaNiveisState();
}

class _AbaNiveisState extends State<AbaNiveis> {
  List<int> _contagens = const [];
  bool? _dedupCarregado;
  double? _estrelasCarregadas;
  String? _origemCarregada;
  Catalog? _catalogoCarregado;

  @override
  void initState() {
    super.initState();
    widget.estado.addListener(_aoMudarEstado);
    _contar();
  }

  @override
  void dispose() {
    widget.estado.removeListener(_aoMudarEstado);
    super.dispose();
  }

  void _aoMudarEstado() {
    if (_dedupCarregado != widget.estado.filtro.semDuplicatas ||
        _estrelasCarregadas != widget.estado.filtro.minEstrelas ||
        _origemCarregada != widget.estado.filtro.origem ||
        !identical(_catalogoCarregado, widget.estado.catalogo)) {
      _contar();
    }
  }

  Future<void> _contar() async {
    final cat = widget.estado.catalogo;
    if (cat == null) return;
    final dedup = widget.estado.filtro.semDuplicatas;
    final estrelas = widget.estado.filtro.minEstrelas;
    final origem = widget.estado.filtro.origem;
    final lista = <int>[];
    for (var fase = 1; fase <= 5; fase++) {
      final f = faixaDaFase(fase);
      lista.add(
        await cat.countByLevel(
          f.min,
          f.max,
          onlyDedup: dedup,
          minRating: estrelas,
          origin: origem,
        ),
      );
    }
    if (!mounted) return;
    setState(() {
      _contagens = lista;
      _dedupCarregado = dedup;
      _estrelasCarregadas = estrelas;
      _origemCarregada = origem;
      _catalogoCarregado = cat;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    final tela = MediaQuery.sizeOf(context);
    final deitado = tela.width > tela.height;
    final explicacao = Card(
      child: ExpansionTile(
        leading: const Icon(Icons.info_outline),
        title: Text(l.sobreNivelTitulo),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [Text(l.niveisExplica, style: tema.textTheme.bodyMedium)],
      ),
    );
    final cartoes = [
      for (var fase = 1; fase <= 5; fase++)
        _cartao(context, l, tema, fase, margem: !deitado),
    ];
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        explicacao,
        const SizedBox(height: 8),
        if (deitado)
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisExtent: 80,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            children: cartoes,
          )
        else
          ...cartoes,
      ],
    );
  }

  Widget _cartao(
    BuildContext context,
    AppLocalizations l,
    ThemeData tema,
    int fase, {
    required bool margem,
  }) {
    final cores = coresDaFase(fase, tema.brightness);
    final faixa = faixaDaFase(fase);
    return Card(
      margin: margem ? null : EdgeInsets.zero,
      child: Center(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: cores.fundo,
            foregroundColor: cores.texto,
            child: Text('$fase'),
          ),
          title: Text(l.fase(fase)),
          subtitle: Text(l.faixaNiveis(faixa.min, faixa.max)),
          trailing: Text(
            _contagens.length >= fase ? '${_contagens[fase - 1]}' : '',
            style: tema.textTheme.labelLarge,
          ),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TelaObras.nivel(
                  estado: widget.estado,
                  nivelMin: faixa.min,
                  nivelMax: faixa.max,
                  titulo: l.faixaNiveis(faixa.min, faixa.max),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
