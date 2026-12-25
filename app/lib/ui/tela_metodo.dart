import 'package:flutter/material.dart';

import '../catalog/catalog.dart';
import '../l10n/gerado/app_localizations.dart';
import 'botao_compartilhar.dart';
import 'estado_app.dart';
import 'lista_obras.dart';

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
                BotaoCompartilhar(
                  key: const Key('compartilhar-metodo'),
                  estado: estado,
                  rotulo: l.compartilharMetodo,
                  obras: () => estado.catalogo!.worksOfMethod(
                    metodo.name,
                    limit: metodo.pieces,
                  ),
                ),
              ],
            ),
          ),
        ),
        mensagemVazia: l.semObras,
      ),
    );
  }
}
