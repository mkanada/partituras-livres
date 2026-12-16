import 'dart:io';
import 'package:path/path.dart' as p;

/// Gera nomes de arquivo legiveis e extrai .mxl/.pdf.
///
/// Estrategia de origem (nessa ordem):
///   1. Arquivo ja extraido em <libDir>/<entry>  (ex.: <libDir>/mxl/1/11/Qm....mxl)
///      -> copia direta (rapido). Recomendado: extrair uma vez com
///      `tar xzf mxl.tar.gz` / `tar xzf pdf.tar.gz` dentro da pasta da biblioteca.
///   2. Entrada dentro de <libDir>/mxl.tar.gz (ou pdf.tar.gz)
///      -> `tar -xzf <tar> -O <entry>` com stdout redirecionado ao destino.
///      Funciona sem descompactar os ~14 GB, mas varre o .gz a cada extracao.
class Extractor {
  final String libDir;
  Extractor(this.libDir);

  /// "J. S. Bach" + "Air" + hash ->
  /// "J. S. Bach - Air__Qmabc123" (sanitizado, sem extensao).
  static String baseName({
    required String composerDisplay,
    required String song,
    required String hash,
  }) {
    var base = '$composerDisplay - $song'.trim();
    if (base.startsWith('- ')) base = base.substring(2);
    base = base
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (base.length > 100) base = base.substring(0, 100).trim();
    if (base.isEmpty) base = 'partitura';
    final short = hash.length >= 8 ? hash.substring(0, 8) : hash;
    return '${base}__$short';
  }

  /// Nome amigavel com extensao.
  static String friendlyName({
    required String composerDisplay,
    required String song,
    required String hash,
    required String ext,
  }) =>
      '${baseName(composerDisplay: composerDisplay, song: song, hash: hash)}.$ext';

  Future<ExtractResult> extractWork({
    required String mxlEntry,
    required String pdfEntry,
    required String destDir,
    required String destBaseName, // sem extensao
    bool wantMxl = true,
    bool wantPdf = true,
  }) async {
    final out = <String>[];
    String? firstError;
    if (wantMxl && mxlEntry.isNotEmpty) {
      try {
        out.add(await _extractOne(
          entry: mxlEntry,
          tarName: 'mxl.tar.gz',
          destPath: p.join(destDir, '$destBaseName.mxl'),
        ));
      } catch (e) {
        firstError ??= 'MXL: $e';
      }
    }
    if (wantPdf && pdfEntry.isNotEmpty) {
      try {
        out.add(await _extractOne(
          entry: pdfEntry,
          tarName: 'pdf.tar.gz',
          destPath: p.join(destDir, '$destBaseName.pdf'),
        ));
      } catch (e) {
        firstError ??= 'PDF: $e';
      }
    }
    if (out.isEmpty && firstError != null) throw Exception(firstError);
    return ExtractResult(files: out, warning: firstError);
  }

  Future<String> _extractOne({
    required String entry,
    required String tarName,
    required String destPath,
  }) async {
    final direct = File(p.join(libDir, entry));
    if (await direct.exists()) {
      await Directory(p.dirname(destPath)).create(recursive: true);
      await direct.copy(destPath);
      return destPath;
    }
    final tar = File(p.join(libDir, tarName));
    if (!await tar.exists()) {
      throw Exception(
          'Nem "$entry" nem "$tarName" encontrados em $libDir. '
          'Extraia o tar na pasta da biblioteca ou ajuste o caminho.');
    }
    await Directory(p.dirname(destPath)).create(recursive: true);
    // tar -xzf <tar> -O <entry> > dest
    final proc = await Process.start(
      'tar',
      ['-xzf', tar.path, '-O', entry],
      runInShell: false,
    );
    final sink = File(destPath).openWrite();
    var stderr = '';
    proc.stderr.transform(const SystemEncoding().decoder).listen((s) {
      stderr += s;
    });
    await proc.stdout.pipe(sink);
    await sink.close();
    final code = await proc.exitCode;
    if (code != 0) {
      try {
        await File(destPath).delete();
      } catch (_) {}
      throw Exception('tar falhou (codigo $code): ${stderr.trim()}');
    }
    final f = File(destPath);
    if (!await f.exists() || await f.length() == 0) {
      throw Exception('entrada "$entry" nao encontrada dentro de $tarName.');
    }
    return destPath;
  }
}

class ExtractResult {
  final List<String> files;
  final String? warning;
  ExtractResult({required this.files, this.warning});
}
