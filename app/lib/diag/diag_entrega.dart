import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Pasta dos registros e dos relatórios: `diag/` na pasta externa do app no
/// Android (a mesma que o share usa), ou na pasta de suporte nos outros casos.
Future<String> pastaDiagnostico() async {
  final externa = Platform.isAndroid
      ? await getExternalStorageDirectory()
      : null;
  final base = externa ?? await getApplicationSupportDirectory();
  return p.join(base.path, 'diag');
}

/// Quantos relatórios ficam guardados na pasta `diag/relatorios/`.
const int manterRelatorios = 5;

/// Grava o zip e abre a folha de compartilhar do sistema. Nada é enviado sem
/// a pessoa escolher o destino.
Future<void> enviarRelatorio(Uint8List zip, String nome) async {
  final pasta = Directory(p.join(await pastaDiagnostico(), 'relatorios'));
  await pasta.create(recursive: true);
  final arquivo = File(p.join(pasta.path, nome));
  await arquivo.writeAsBytes(zip, flush: true);
  await _limparAntigos(pasta);

  await SharePlus.instance.share(
    ShareParams(
      subject: 'Partituras Livres: relatório de diagnóstico',
      files: [XFile(arquivo.path, mimeType: 'application/zip')],
    ),
  );
}

Future<void> _limparAntigos(Directory pasta) async {
  final zips =
      pasta
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.zip'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final sobra = zips.length - manterRelatorios;
  for (final f in zips.take(sobra < 0 ? 0 : sobra)) {
    try {
      f.deleteSync();
    } catch (_) {
      // Ignora: a próxima entrega tenta de novo.
    }
  }
}
