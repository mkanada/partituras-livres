import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../andamento/andamentos_gravados.dart';
import 'destino_publico.dart';
import 'queue.dart';

/// O que sai ao compartilhar pela tela Baixados: só o MusicXML. Sem nenhum (um
/// MIDI baixado por uma versão antiga do app), sai o que houver.
List<ItemDownload> paraCompartilhar(List<ItemDownload> itens) {
  final mxl = [
    for (final i in itens)
      if (i.tipo == 'mxl') i,
  ];
  return mxl.isEmpty ? itens : mxl;
}

/// Abre o "Compartilhar" do sistema com arquivos já baixados. O MXL sai com o
/// tipo MIME do MusicXML, que é o que outros apps (o professor do zywny, por
/// exemplo) filtram para receber, e com o andamento que o usuário gravou (D30).
Future<void> compartilharArquivos(List<ItemDownload> itens) async {
  final caminhos = [
    for (final i in itens) await arquivoParaExportar(i.caminho),
  ];
  await SharePlus.instance.share(
    ShareParams(
      files: [
        for (final (n, i) in itens.indexed)
          XFile(
            caminhos[n],
            mimeType: mimeDoTipo(i.tipo),
            name: p.basename(i.caminho),
          ),
      ],
    ),
  );
}
