import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import 'destino_publico.dart';
import 'queue.dart';

/// Abre o "Compartilhar" do sistema com arquivos já baixados. O MXL sai com o
/// tipo MIME do MusicXML, que é o que outros apps (o professor do zywny, por
/// exemplo) filtram para receber.
Future<void> compartilharArquivos(List<ItemDownload> itens) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [
        for (final i in itens)
          XFile(
            i.caminho,
            mimeType: mimeDoTipo(i.tipo),
            name: p.basename(i.caminho),
          ),
      ],
    ),
  );
}
