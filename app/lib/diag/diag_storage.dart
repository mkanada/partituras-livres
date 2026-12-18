import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Onde os registros ficam guardados. Cada chave é um "arquivo" de log
/// (`app`, ou uma sessão `s…`). Linhas são gravadas sem o `\n` final.
abstract class DiagStorage {
  /// Chaves conhecidas, da mais antiga para a mais nova.
  Iterable<String> keys();

  /// Acrescenta uma linha. Nunca lança: o log não pode derrubar o app.
  void append(String key, String line);

  /// Conteúdo da chave (com `\n` no fim das linhas), inclusive o que já
  /// rotacionou.
  String read(String key);

  void remove(String key);
}

/// Guarda tudo na memória. Usado nos testes.
class MemoryDiagStorage implements DiagStorage {
  MemoryDiagStorage({this.maxLines = 40000});

  final int maxLines;
  final Map<String, List<String>> _linhas = {};

  @override
  Iterable<String> keys() => _linhas.keys.toList();

  @override
  void append(String key, String line) {
    final lista = _linhas.putIfAbsent(key, () => []);
    lista.add(line);
    if (lista.length > maxLines) {
      lista.removeRange(0, lista.length - maxLines);
    }
  }

  @override
  String read(String key) =>
      (_linhas[key] ?? const <String>[]).map((l) => '$l\n').join();

  @override
  void remove(String key) => _linhas.remove(key);
}

/// Grava em arquivos `<chave>.log` numa pasta. Quando passa de [maxBytes],
/// o arquivo atual vira `<chave>.1.log` (substituindo o anterior) e um novo
/// começa. Cada linha vai para o disco na hora (`flush`), então o que foi
/// escrito sobrevive a um travamento ou a um fechamento forçado.
class FileDiagStorage implements DiagStorage {
  FileDiagStorage(this.dir, {this.maxBytes = 2 * 1024 * 1024});

  final String dir;
  final int maxBytes;

  static final RegExp _nomeArquivo = RegExp(r'^(.+?)(\.1)?\.log$');

  File _atual(String key) => File(p.join(dir, '$key.log'));
  File _rotacionado(String key) => File(p.join(dir, '$key.1.log'));

  @override
  Iterable<String> keys() {
    final pasta = Directory(dir);
    if (!pasta.existsSync()) return const [];
    final chaves = <String>{};
    for (final f in pasta.listSync()) {
      final m = _nomeArquivo.firstMatch(p.basename(f.path));
      if (m != null) chaves.add(m.group(1)!);
    }
    return chaves.toList()..sort();
  }

  @override
  void append(String key, String line) {
    try {
      Directory(dir).createSync(recursive: true);
      final atual = _atual(key);
      final tamanho = utf8.encode(line).length + 1;
      if (atual.existsSync() && atual.lengthSync() + tamanho > maxBytes) {
        atual.renameSync(_rotacionado(key).path);
      }
      atual.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
    } catch (_) {
      // Sem espaço ou sem permissão: perde-se a linha, o app segue.
    }
  }

  @override
  String read(String key) {
    String ler(File f) {
      try {
        return f.existsSync() ? f.readAsStringSync() : '';
      } catch (_) {
        return '';
      }
    }

    return ler(_rotacionado(key)) + ler(_atual(key));
  }

  @override
  void remove(String key) {
    for (final f in [_atual(key), _rotacionado(key)]) {
      try {
        if (f.existsSync()) f.deleteSync();
      } catch (_) {
        // Ignora: a próxima limpeza tenta de novo.
      }
    }
  }
}
