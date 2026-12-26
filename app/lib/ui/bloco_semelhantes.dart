import 'dart:async';

import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../diag/diag_log.dart';
import '../l10n/gerado/app_localizations.dart';
import 'estado_app.dart';
import 'tela_detalhe.dart';

/// Quantas semelhantes aparecem antes do "Ver todas".
const int semelhantesVisiveis = 5;

/// As partituras semelhantes a uma obra (D29), da mais parecida à menos: serve
/// para achar outra versão da mesma música. Sem nenhuma, não ocupa lugar.
class BlocoSemelhantes extends StatefulWidget {
  const BlocoSemelhantes({super.key, required this.estado, required this.obra});

  final EstadoApp estado;
  final Work obra;

  @override
  State<BlocoSemelhantes> createState() => _BlocoSemelhantesState();
}

class _BlocoSemelhantesState extends State<BlocoSemelhantes> {
  List<Semelhante> _semelhantes = const [];
  bool _todas = false;

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  Future<void> _carregar() async {
    try {
      final achadas = await widget.estado.catalogo?.similarTo(widget.obra.id);
      if (mounted && achadas != null) setState(() => _semelhantes = achadas);
    } catch (e, pilha) {
      DiagLog.erro('ler partituras semelhantes', e, pilha);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_semelhantes.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    final visiveis = _todas
        ? _semelhantes
        : _semelhantes.take(semelhantesVisiveis);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(l.semelhantesTitulo, style: tema.textTheme.labelLarge),
        Text(l.semelhantesExplica, style: tema.textTheme.bodySmall),
        for (final s in visiveis)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              s.work.song,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                s.work.composerDisplay,
                s.work.origem,
                if (s.work.level != null) l.nivelLinha(s.work.level!),
              ].join(' • '),
            ),
            trailing: Text(
              '${(s.score * 100).floor()}%',
              style: tema.textTheme.titleMedium,
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    TelaDetalhe(estado: widget.estado, obra: s.work),
              ),
            ),
          ),
        if (!_todas && _semelhantes.length > semelhantesVisiveis)
          TextButton(
            onPressed: () => setState(() => _todas = true),
            child: Text(l.semelhantesVerTodas(_semelhantes.length)),
          ),
      ],
    );
  }
}
