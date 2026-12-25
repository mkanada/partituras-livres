import 'dart:async';

import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../diag/diag_log.dart';
import '../download/queue.dart';
import 'estado_app.dart';

/// Monta [builder] com os MXL já baixados (id da obra → arquivo), relendo a cada
/// mudança na fila. Antes da primeira leitura, não mostra nada.
class MxlSalvos extends StatefulWidget {
  const MxlSalvos({super.key, required this.estado, required this.builder});

  final EstadoApp estado;
  final Widget Function(BuildContext context, Map<int, ItemDownload> salvos)
  builder;

  @override
  State<MxlSalvos> createState() => _MxlSalvosState();
}

class _MxlSalvosState extends State<MxlSalvos> {
  Map<int, ItemDownload>? _salvos;
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    unawaited(_acompanhar());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _acompanhar() async {
    try {
      final fila = await widget.estado.fila();
      if (!mounted) return;
      _sub = fila.mudancas.listen((_) => _ler(fila));
      await _ler(fila);
    } catch (e, pilha) {
      DiagLog.erro('ler downloads', e, pilha);
    }
  }

  Future<void> _ler(FilaDownload fila) async {
    final itens = await fila.itens(situacao: Situacao.ok);
    if (!mounted) return;
    setState(() {
      _salvos = {
        for (final i in itens)
          if (i.tipo == 'mxl') i.obraId: i,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final salvos = _salvos;
    return salvos == null
        ? const SizedBox.shrink()
        : widget.builder(context, salvos);
  }
}

/// Os arquivos de todas estas obras, na ordem delas; vazio se alguma ainda não
/// foi baixada. Obra sem MXL no catálogo não conta.
List<ItemDownload> mxlDeTodas(
  Iterable<Work> obras,
  Map<int, ItemDownload> salvos,
) {
  final itens = <ItemDownload>[];
  for (final o in obras) {
    if (o.mxl == null) continue;
    final item = salvos[o.id];
    if (item == null) return const [];
    itens.add(item);
  }
  return itens;
}
