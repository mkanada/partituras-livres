import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'botao_compartilhar.dart';
import 'estado_app.dart';
import 'lista_obras.dart';
import 'mxl_salvos.dart';

/// As peças de um método, na ordem do livro, com o número da lição (passo 23).
class TelaMetodo extends StatelessWidget {
  const TelaMetodo({super.key, required this.estado, required this.metodo});

  final EstadoApp estado;
  final Metodo metodo;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(metodo.name, overflow: TextOverflow.ellipsis)),
      body: ListaObras(
        estado: estado,
        carregarPagina: (offset) =>
            estado.catalogo!.worksOfMethod(metodo.name, offset: offset),
        mostrarCompositor: true,
        mostrarLicao: true,
        // A barra do topo corta o nome comprido; aqui ele aparece inteiro. O
        // botão vai ao lado do nome, ou embaixo quando não cabe.
        cabecalho: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  '${metodo.name}\n${l.metodoLicoes(metodo.lessons)} • '
                  '${l.metodoPecas(metodo.pieces)}',
                  style: tema.textTheme.labelLarge,
                ),
                _AcaoDoMetodo(estado: estado, metodo: metodo),
              ],
            ),
          ),
        ),
        mensagemVazia: l.semObras,
      ),
    );
  }
}

/// O botão do método: "Baixar método" enquanto falta alguma peça e
/// "Compartilhar método" com todas no aparelho.
class _AcaoDoMetodo extends StatefulWidget {
  const _AcaoDoMetodo({required this.estado, required this.metodo});

  final EstadoApp estado;
  final Metodo metodo;

  @override
  State<_AcaoDoMetodo> createState() => _AcaoDoMetodoState();
}

class _AcaoDoMetodoState extends State<_AcaoDoMetodo> {
  late final Future<List<Work>> _pecas = widget.estado.catalogo!.worksOfMethod(
    widget.metodo.name,
    limit: widget.metodo.pieces,
  );

  Future<void> _baixar(List<Work> pecas) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Sem o MXL não há o que compartilhar, mesmo com "só MIDI" escolhido.
    final formato = widget.estado.formato.temMxl
        ? widget.estado.formato
        : FormatoDownload.ambos;
    try {
      final novos = await widget.estado.baixar(pecas, formato: formato);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            novos == 0 ? l.baixarNadaNovo : l.baixarObrasN(pecas.length),
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.baixarErro('$e'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FutureBuilder<List<Work>>(
      future: _pecas,
      builder: (context, snap) {
        final pecas = snap.data;
        if (pecas == null) return const SizedBox.shrink();
        return MxlSalvos(
          estado: widget.estado,
          builder: (context, salvos) {
            final itens = mxlDeTodas(pecas, salvos);
            if (itens.isEmpty) {
              return OutlinedButton.icon(
                icon: const Icon(Icons.download),
                label: Text(l.baixarMetodo),
                onPressed: () => _baixar(pecas),
              );
            }
            return BotaoCompartilhar(
              estado: widget.estado,
              rotulo: l.compartilharMetodo,
              itens: itens,
            );
          },
        );
      },
    );
  }
}
