import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

class Composer {
  final String name;
  final int count;
  Composer(this.name, this.count);
}

class Work {
  final int id;
  final String hash;
  final String mxlPath;
  final String pdfPath;
  final String song;
  final String title;
  final String composer;
  final String artist;
  final String genres;
  final int nTracks;

  // caches em minusculas para busca rapida (evita toLowerCase por query).
  final String songL;
  final String titleL;
  final String composerL;
  final String artistL;

  Work({
    required this.id,
    required this.hash,
    required this.mxlPath,
    required this.pdfPath,
    required this.song,
    required this.title,
    required this.composer,
    required this.artist,
    required this.genres,
    required this.nTracks,
  })  : songL = song.toLowerCase(),
        titleL = title.toLowerCase(),
        composerL = (composer.isEmpty ? '(desconhecido)' : composer).toLowerCase(),
        artistL = artist.toLowerCase();

  String get composerDisplay =>
      composer.isEmpty ? '(Desconhecido)' : composer;
}

/// Catalogo 100% em memoria lido direto do PDMX.csv (sem SQLite).
///
/// Uso:
/// ```dart
/// final csv = Catalog.findCsv(libDir); // <libDir>/PDMX.csv
/// final cat = await Catalog.loadCsv(csv!, onProgress: (n, done) {...});
/// ```
class Catalog {
  final String csvPath;
  final List<Work> _works;
  final Map<String, List<Work>> _byComposerRaw;
  final List<Composer> _byName;
  final List<Composer> _byCount;

  Catalog._(
    this.csvPath,
    this._works,
    this._byComposerRaw,
    this._byName,
    this._byCount,
  );

  /// Construtor para testes (sem ler arquivo).
  factory Catalog.fromWorks(List<Work> works, {String csvPath = 'memoria'}) {
    final byComposer = <String, List<Work>>{};
    for (final w in works) {
      byComposer.putIfAbsent(w.composer, () => []).add(w);
    }
    for (final list in byComposer.values) {
      list.sort((a, b) => a.song.toLowerCase().compareTo(b.song.toLowerCase()));
    }
    final comps = [
      for (final e in byComposer.entries)
        Composer(e.key.isEmpty ? '(Desconhecido)' : e.key, e.value.length),
    ];
    final byName = [...comps]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final byCount = [...comps]
      ..sort((a, b) {
        final c = b.count.compareTo(a.count);
        return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return Catalog._(csvPath, List.unmodifiable(works), byComposer, byName, byCount);
  }

  // ------------------------------------------------------------------
  // Localizacao da biblioteca (pasta com PDMX.csv / mxl.tar.gz / pdf.tar.gz)
  // ------------------------------------------------------------------

  /// Todos os diretorios candidatos: [hint], cwd e pasta do executavel,
  /// cada um expandido ate 8 niveis de ancestrais.
  ///
  /// Isso cobre o caso `cd app && flutter run -d linux`, onde o binario
  /// roda em `app/build/linux/.../bundle` (o cwd nao e mais `app/`).
  static List<String> candidateDirs(String hint) {
    final bases = <String>[];
    if (hint.trim().isNotEmpty) bases.add(p.normalize(hint.trim()));
    bases.add(p.normalize(Directory.current.path));
    try {
      bases.add(p.normalize(p.dirname(Platform.resolvedExecutable)));
    } catch (_) {}
    final out = <String>[];
    final seen = <String>{};
    for (final b in bases) {
      var cur = b;
      for (var i = 0; i < 9; i++) {
        if (seen.add(cur)) out.add(cur);
        final parent = p.dirname(cur);
        if (parent == cur) break;
        cur = parent;
      }
    }
    return out;
  }

  /// Procura `PDMX.csv` nos candidatos. Retorna o caminho normalizado ou null.
  static String? findCsv(String libDir) {
    for (final d in candidateDirs(libDir)) {
      final f = p.normalize(p.join(d, 'PDMX.csv'));
      if (File(f).existsSync()) return f;
    }
    return null;
  }

  /// Detecta a pasta da biblioteca: prefere quem tem PDMX.csv,
  /// senao quem tem mxl.tar.gz/pdf.tar.gz, senao o cwd.
  static String detectLibDir({String hint = ''}) {
    final cands = candidateDirs(hint);
    for (final d in cands) {
      if (File(p.join(d, 'PDMX.csv')).existsSync()) return d;
    }
    for (final d in cands) {
      if (File(p.join(d, 'mxl.tar.gz')).existsSync() ||
          File(p.join(d, 'pdf.tar.gz')).existsSync()) return d;
    }
    if (hint.trim().isNotEmpty) return p.normalize(hint.trim());
    return p.normalize(Directory.current.path);
  }

  // ------------------------------------------------------------------
  // Carga do CSV
  // ------------------------------------------------------------------

  /// Carrega o CSV para a memoria.
  ///
  /// Le por stream (nao carrega os ~215 MB de uma vez como string),
  /// mantendo apenas as colunas necessarias por obra.
  /// [onProgress] e chamado a cada ~20 mil obras com (obras, concluido).
  static Future<Catalog> loadCsv(
    String path, {
    void Function(int works, bool done)? onProgress,
  }) async {
    final file = File(path);
    if (!await file.exists()) {
      throw Exception('PDMX.csv nao encontrado em "$path". '
          'Aponte a pasta da biblioteca (onde estao PDMX.csv, mxl.tar.gz, pdf.tar.gz) com o botao Procurar.');
    }

    final stream = file
        .openRead()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    var first = true;
    List<int> idx = [];
    var id = 0;
    final works = <Work>[];
    final seenHash = <String>{};
    var sinceProgress = 0;

    await for (final line in stream) {
      if (line.isEmpty) continue;
      if (first) {
        first = false;
        final header = _splitCsvLine(line);
        idx = _columnIndices(header);
        continue;
      }
      final w = _parseRecord(_splitCsvLine(line), idx, id);
      if (w == null) continue;
      if (!seenHash.add(w.hash)) continue; // dedupe como INSERT OR IGNORE
      works.add(w);
      id++;
      sinceProgress++;
      if (sinceProgress >= 20000) {
        sinceProgress = 0;
        onProgress?.call(works.length, false);
        // cede o event loop para a UI atualizar a barra de progresso
        await Future<void>.delayed(Duration.zero);
      }
    }
    onProgress?.call(works.length, true);

    final byComposer = <String, List<Work>>{};
    for (final w in works) {
      byComposer.putIfAbsent(w.composer, () => []).add(w);
    }
    for (final list in byComposer.values) {
      list.sort((a, b) => a.songL.compareTo(b.songL));
    }
    final comps = [
      for (final e in byComposer.entries)
        Composer(e.key.isEmpty ? '(Desconhecido)' : e.key, e.value.length),
    ];
    final byName = [...comps]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final byCount = [...comps]
      ..sort((a, b) {
        final c = b.count.compareTo(a.count);
        return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return Catalog._(p.normalize(path), List.unmodifiable(works), byComposer,
        List.unmodifiable(byName), List.unmodifiable(byCount));
  }

  int get workCount => _works.length;
  int get composerCount => _byName.length;

  List<Composer> composers({
    String filter = '',
    bool sortByCount = false,
    int limit = 1000,
  }) {
    final base = sortByCount ? _byCount : _byName;
    final f = filter.trim().toLowerCase();
    if (f.isEmpty) {
      return base.length <= limit ? base : base.sublist(0, limit);
    }
    final out = <Composer>[];
    for (final c in base) {
      if (c.name.toLowerCase().contains(f)) {
        out.add(c);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  List<Work> worksOfComposer(
    String composer, {
    String filter = '',
    int limit = 300,
    int offset = 0,
  }) {
    final compKey = composer == '(Desconhecido)' ? '' : composer;
    final list = _byComposerRaw[compKey] ?? const <Work>[];
    final f = filter.trim().toLowerCase();
    if (f.isEmpty) {
      if (offset >= list.length) return [];
      final end = (offset + limit).clamp(0, list.length);
      return list.sublist(offset, end);
    }
    final matched = <Work>[];
    var skipped = 0;
    for (final w in list) {
      if (w.songL.contains(f) || w.titleL.contains(f)) {
        if (skipped < offset) {
          skipped++;
          continue;
        }
        matched.add(w);
        if (matched.length >= limit) break;
      }
    }
    return matched;
  }

  int countWorksOfComposer(String composer, {String filter = ''}) {
    final compKey = composer == '(Desconhecido)' ? '' : composer;
    final list = _byComposerRaw[compKey] ?? const <Work>[];
    final f = filter.trim().toLowerCase();
    if (f.isEmpty) return list.length;
    var n = 0;
    for (final w in list) {
      if (w.songL.contains(f) || w.titleL.contains(f)) n++;
    }
    return n;
  }

  /// Busca global: todos os termos (AND) precisam aparecer em algum dos
  /// campos (musica, titulo, compositor, artista, hash). Sem FTS/SQLite.
  List<Work> globalSearch(String query, {int limit = 300}) {
    final terms = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .map((t) => t.replaceAll(RegExp(r'[^a-z0-9à-ÿ_]+'), ''))
        .where((t) => t.isNotEmpty)
        .take(8)
        .toList();
    if (terms.isEmpty) return [];
    final out = <Work>[];
    for (final w in _works) {
      var ok = true;
      for (final t in terms) {
        if (!(w.songL.contains(t) ||
            w.titleL.contains(t) ||
            w.composerL.contains(t) ||
            w.artistL.contains(t) ||
            w.hash.toLowerCase().contains(t))) {
          ok = false;
          break;
        }
      }
      if (ok) {
        out.add(w);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  // ------------------------------------------------------------------
  // Parsing (equivalente a tool/make_catalog.py)
  // ------------------------------------------------------------------

  /// Ordem fixa: [mxl, pdf, song, title, composer, artist, genres, nTracks]
  static List<int> _columnIndices(List<String> header) {
    int pos(String name) {
      for (var i = 0; i < header.length; i++) {
        if (header[i].trim() == name) return i;
      }
      return -1;
    }
    return [
      pos('mxl'),
      pos('pdf'),
      pos('song_name'),
      pos('title'),
      pos('composer_name'),
      pos('artist_name'),
      pos('genres'),
      pos('n_tracks'),
    ];
  }
}

/// Parse de um registro (mesma regra do tool/make_catalog.py).
Work? _parseRecord(List<String> cols, List<int> idx, int id) {
  String at(int k) {
    final i = idx[k];
    return (i >= 0 && i < cols.length) ? cols[i] : '';
  }
  final mxl = _cleanTarPath(at(0));
  final hash = _extractHash(mxl);
  if (hash.isEmpty) return null;
  var song = _norm(at(2));
  final title = _norm(at(3));
  final composer = _norm(at(4));
  final artist = _norm(at(5));
  final genres = _norm(at(6));
  final nTracks = _parseNTracks(at(7));
  if (song.isEmpty) song = title.isNotEmpty ? title : hash.substring(0, 12);
  return Work(
    id: id,
    hash: hash,
    mxlPath: mxl,
    pdfPath: _cleanTarPath(at(1)),
    song: song,
    title: title,
    composer: composer,
    artist: artist,
    genres: genres,
    nTracks: nTracks,
  );
}

String _norm(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty || s == 'NA') return '';
  return s;
}

String _cleanTarPath(String v) {
  var s = (v).trim();
  if (s.startsWith('./')) s = s.substring(2);
  return s;
}

/// Extrai Qm + 40+ alfanumericos (mesmo que HASH_RE do make_catalog.py).
String _extractHash(String mxlPath) {
  final i = mxlPath.indexOf('Qm');
  if (i < 0) return '';
  var j = i + 2;
  while (j < mxlPath.length) {
    final c = mxlPath.codeUnitAt(j);
    final alnum = (c >= 48 && c <= 57) ||
        (c >= 65 && c <= 90) ||
        (c >= 97 && c <= 122);
    if (!alnum) break;
    j++;
  }
  final h = mxlPath.substring(i, j);
  return h.length >= 42 ? h : '';
}

int _parseNTracks(String v) {
  final s = v.trim();
  if (s.isEmpty || s == 'NA') return 0;
  final d = double.tryParse(s);
  if (d == null) return 0;
  return d.toInt();
}

/// Divide uma linha CSV (RFC4180 basico): aspas, virgulas, "" escapado.
/// Assume sem quebra de linha dentro de campo (verdade para o PDMX.csv).
List<String> _splitCsvLine(String line) {
  final out = <String>[];
  final sb = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          sb.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        sb.write(c);
      }
    } else {
      if (c == '"') {
        inQuotes = true;
      } else if (c == ',') {
        out.add(sb.toString());
        sb.clear();
      } else {
        sb.write(c);
      }
    }
  }
  out.add(sb.toString());
  return out;
}
