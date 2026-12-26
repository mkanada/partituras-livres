import 'package:sqflite/sqflite.dart';

import '../diag/diag_log.dart';

/// Origens das obras, como estão na coluna `source` do índice (passo 19).
const kOrigemPdmx = 'PDMX';
const kOrigemMutopia = 'Mutopia Project';
const kOrigemPianoMidi = 'piano-midi.de';
const kOrigemInstitutoChopin = 'Chopin Institute';

/// Ordem da lista de obras.
enum Ordem {
  /// Nome da música, sem diferença de maiúsculas.
  nome,

  /// Nível de dificuldade, do mais fácil ao mais difícil; sem nível por último.
  nivel,

  /// Visualizações no PDMX, das mais vistas às menos vistas.
  popularidade,

  /// Nota média, da maior à menor; sem nota por último.
  nota,

  /// Relevância da busca: obras que casam no título ou na música primeiro.
  /// Nas consultas por compositor ou faixa de nível, vale [nome].
  relevancia,
}

class Composer {
  /// Vazio = compositor desconhecido.
  final String name;
  final int count;

  const Composer(this.name, this.count);

  String get displayName => name.isEmpty ? 'Desconhecido' : name;
}

/// Um método (passo 23): um livro de peças em ordem de lição.
class Metodo {
  final String name;
  final int pieces;
  final int lessons;

  const Metodo(this.name, {required this.pieces, required this.lessons});
}

/// Onde fica um arquivo dentro das fatias ZIP (passo 03).
class Arquivo {
  final int shard;
  final int off;
  final int len;
  final int crc;

  const Arquivo({
    required this.shard,
    required this.off,
    required this.len,
    required this.crc,
  });
}

class Work {
  final int id;
  final String hash;
  final String song;

  /// Vazio se não houver.
  final String title;
  final String composer;
  final String artist;
  final String genres;
  final double? rating;
  final int? nRatings;
  final int? nViews;
  final bool isDedup;

  /// Código da licença: `publicdomain`, `cc-zero`, `cc-by-4.0`, `cc-by-sa-3.0` etc.
  final String license;

  /// Origem da obra: `PDMX` ou `Mutopia Project` (passo 19). Vazio = desconhecida.
  final String source;

  /// Página da peça na origem (só Mutopia). Vazio se não houver.
  final String sourceUrl;

  /// Crédito que a licença pede (só Mutopia): quem digitou e a página da peça.
  final String attribution;

  /// 1 a 100 (D12, D16); `null` = obra não avaliada.
  final int? level;

  /// Códigos do motivo do nível, separados por vírgula.
  final String levelWhy;

  /// Método a que a peça pertence (passo 23); vazio = nenhum.
  final String method;

  /// Lição no método e posição no livro; `null` fora de um método.
  final int? lesson;
  final int? methodPos;

  /// `null` quando a obra não tem o arquivo.
  final Arquivo? mxl;
  final Arquivo? mid;

  const Work({
    required this.id,
    required this.hash,
    required this.song,
    required this.title,
    required this.composer,
    required this.artist,
    required this.genres,
    required this.rating,
    required this.nRatings,
    required this.nViews,
    required this.isDedup,
    required this.license,
    this.source = '',
    this.sourceUrl = '',
    this.attribution = '',
    required this.level,
    required this.levelWhy,
    this.method = '',
    this.lesson,
    this.methodPos,
    required this.mxl,
    required this.mid,
  });

  String get composerDisplay => composer.isEmpty ? 'Desconhecido' : composer;

  /// A origem para o filtro: índice antigo (sem a coluna `source`) só tinha PDMX.
  String get origem => source.isEmpty ? kOrigemPdmx : source;

  factory Work.fromRow(Map<String, Object?> r) {
    Arquivo? arquivo(String kind) {
      final shard = r['${kind}_shard'] as int?;
      if (shard == null) return null;
      return Arquivo(
        shard: shard,
        off: r['${kind}_off'] as int,
        len: r['${kind}_len'] as int,
        crc: r['${kind}_crc'] as int,
      );
    }

    return Work(
      id: r['id'] as int,
      hash: r['hash'] as String,
      song: r['song'] as String,
      title: (r['title'] as String?) ?? '',
      composer: (r['composer'] as String?) ?? '',
      artist: (r['artist'] as String?) ?? '',
      genres: (r['genres'] as String?) ?? '',
      rating: (r['rating'] as num?)?.toDouble(),
      nRatings: r['n_ratings'] as int?,
      nViews: r['n_views'] as int?,
      isDedup: r['is_dedup'] == 1,
      license: (r['license'] as String?) ?? '',
      // Colunas do passo 19 (esquema 3). Índice antigo: não existem, ficam vazias.
      source: (r['source'] as String?) ?? '',
      sourceUrl: (r['source_url'] as String?) ?? '',
      attribution: (r['attribution'] as String?) ?? '',
      level: r['level'] as int?,
      levelWhy: (r['level_why'] as String?) ?? '',
      // Colunas do passo 23 (esquema 4).
      method: (r['method'] as String?) ?? '',
      lesson: r['lesson'] as int?,
      methodPos: r['method_pos'] as int?,
      mxl: arquivo('mxl'),
      mid: arquivo('mid'),
    );
  }
}

/// Uma partitura parecida com outra pelas notas (D29).
class Semelhante {
  final Work work;

  /// 0 a 1: quanto da melodia da obra menor está na outra.
  final double score;

  const Semelhante(this.work, this.score);
}

/// Catálogo de piano (D11) lido do `index.sqlite` (D5).
///
/// Abrir é barato: lê só o `meta`. A lista de compositores vem da tabela
/// `composers`. Obras de um compositor são lidas pelo índice `composer` (poucas
/// linhas). A busca global e a faixa de nível leem todas as obras, uma vez, na
/// primeira vez que são usadas, e ficam na memória (são ~5,6 mil).
///
/// Não há FTS5 aqui: o SQLite do Android 10 não tem (`no such module: fts5`,
/// medido no emulador API 29). A busca casa cada termo com o início de alguma
/// palavra (como `"bach"*` no FTS5), ignorando acento e maiúsculas em qualquer
/// alfabeto. Os termos são todos obrigatórios (AND). Pontuação da entrada some;
/// ela nunca vira operador.
class Catalog {
  Catalog._(this._db, this._meta);

  final Database _db;
  final Map<String, String> _meta;
  List<_Entrada>? _todas;
  List<Composer>? _compositores;
  List<Work>? _deMetodo;

  static Future<Catalog> open(String path) async {
    // Conexão própria: na atualização, o índice novo entra no mesmo caminho com o
    // antigo ainda aberto. Compartilhada (o padrão do sqflite), ela continuaria
    // lendo o antigo, e fechar o antigo fecharia também o novo.
    final db = await openDatabase(path, readOnly: true, singleInstance: false);
    final meta = {
      for (final r in await db.query('meta'))
        r['key'] as String: (r['value'] as String?) ?? '',
    };
    return Catalog._(db, meta);
  }

  Future<void> close() => _db.close();

  /// Tabela `meta`: versão dos dados, contagens e crédito.
  Future<Map<String, String>> meta() async => Map.unmodifiable(_meta);

  /// Compositores com o número de obras. Com [minLevel]/[maxLevel], conta só
  /// as obras nessa faixa. [filter] ignora acento e maiúsculas.
  Future<List<Composer>> composers({
    String filter = '',
    bool sortByCount = false,
    int? minLevel,
    int? maxLevel,
    double? minRating,
    bool onlyDedup = false,
    String? origin,
  }) async {
    final List<Composer> base;
    if (minLevel == null &&
        maxLevel == null &&
        !onlyDedup &&
        minRating == null &&
        origin == null) {
      base = await _compositoresDaTabela();
    } else {
      final contagem = <String, int>{};
      for (final e in await _carregarTodas()) {
        if (!_nivelOk(e.w, minLevel, maxLevel)) continue;
        if (!_estrelasOk(e.w, minRating)) continue;
        if (!_origemOk(e.w, origin)) continue;
        if (onlyDedup && !e.w.isDedup) continue;
        contagem.update(e.w.composer, (n) => n + 1, ifAbsent: () => 1);
      }
      base = [for (final c in contagem.entries) Composer(c.key, c.value)];
    }
    final f = _fold(filter.trim());
    final out = [
      for (final c in base)
        if (f.isEmpty || _fold(c.displayName).contains(f)) c,
    ];
    out.sort((a, b) {
      if (sortByCount) {
        final c = b.count.compareTo(a.count);
        if (c != 0) return c;
      }
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    return out;
  }

  /// Obras de um compositor. Vazio = desconhecido. Com [filter], busca só no
  /// título e na música.
  Future<List<Work>> worksOfComposer(
    String composer, {
    String filter = '',
    Ordem order = Ordem.nome,
    int? minLevel,
    int? maxLevel,
    double? minRating,
    bool onlyDedup = false,
    String? origin,
    int limit = 300,
    int offset = 0,
  }) async {
    final termos = _termos(filter);
    final achados = (await _doCompositor(composer)).where(
      (e) =>
          _nivelOk(e.w, minLevel, maxLevel) &&
          _estrelasOk(e.w, minRating) &&
          _origemOk(e.w, origin) &&
          (!onlyDedup || e.w.isDedup) &&
          (termos.isEmpty || e.casaTitulo(termos)),
    );
    return _pagina(achados, order, null, limit, offset);
  }

  Future<int> countWorksOfComposer(
    String composer, {
    String filter = '',
    int? minLevel,
    int? maxLevel,
    double? minRating,
    bool onlyDedup = false,
    String? origin,
  }) async {
    final termos = _termos(filter);
    return (await _doCompositor(composer))
        .where(
          (e) =>
              _nivelOk(e.w, minLevel, maxLevel) &&
              _estrelasOk(e.w, minRating) &&
              _origemOk(e.w, origin) &&
              (!onlyDedup || e.w.isDedup) &&
              (termos.isEmpty || e.casaTitulo(termos)),
        )
        .length;
  }

  /// Busca em título, música, compositor e artista. Termos com AND. Entrada sem
  /// nenhum termo devolve lista vazia.
  Future<List<Work>> search(
    String query, {
    Ordem order = Ordem.relevancia,
    bool onlyDedup = false,
    int? minLevel,
    int? maxLevel,
    double? minRating,
    String? origin,
    int limit = 300,
    int offset = 0,
  }) async {
    final termos = _termos(query);
    if (termos.isEmpty) return [];
    // Só o número de termos vai para o log, não o texto digitado.
    return DiagLog.medir('busca global (${termos.length} termo(s))', () async {
      final achados = _buscar(
        await _carregarTodas(),
        termos,
        onlyDedup,
        minLevel,
        maxLevel,
        minRating,
        origin,
      );
      return _pagina(achados, order, termos, limit, offset);
    }, resumo: (lista) => '${lista.length} na página');
  }

  Future<int> countSearch(
    String query, {
    bool onlyDedup = false,
    int? minLevel,
    int? maxLevel,
    double? minRating,
    String? origin,
  }) async {
    final termos = _termos(query);
    if (termos.isEmpty) return 0;
    return _buscar(
      await _carregarTodas(),
      termos,
      onlyDedup,
      minLevel,
      maxLevel,
      minRating,
      origin,
    ).length;
  }

  /// Obras com nível entre [min] e [max] (inclusive).
  Future<List<Work>> worksByLevel(
    int min,
    int max, {
    Ordem order = Ordem.nivel,
    bool onlyDedup = false,
    double? minRating,
    String? origin,
    int limit = 300,
    int offset = 0,
  }) async {
    final achados = (await _carregarTodas()).where(
      (e) =>
          _nivelOk(e.w, min, max) &&
          (!onlyDedup || e.w.isDedup) &&
          _estrelasOk(e.w, minRating) &&
          _origemOk(e.w, origin),
    );
    return _pagina(achados, order, null, limit, offset);
  }

  /// Quantas obras têm nível entre [min] e [max] (inclusive).
  Future<int> countByLevel(
    int min,
    int max, {
    bool onlyDedup = false,
    double? minRating,
    String? origin,
  }) async => (await _carregarTodas())
      .where(
        (e) =>
            _nivelOk(e.w, min, max) &&
            (!onlyDedup || e.w.isDedup) &&
            _estrelasOk(e.w, minRating) &&
            _origemOk(e.w, origin),
      )
      .length;

  /// Os métodos do catálogo, em ordem de nome. Índice antigo não tem nenhum.
  Future<List<Metodo>> methods() async {
    final porNome = <String, List<Work>>{};
    for (final w in await _pecasDeMetodo()) {
      (porNome[w.method] ??= []).add(w);
    }
    return [
      for (final m in porNome.entries)
        Metodo(
          m.key,
          pieces: m.value.length,
          lessons: {for (final w in m.value) w.lesson}.length,
        ),
    ];
  }

  /// As peças de um método, na ordem do livro. Os filtros não valem aqui: um
  /// método se segue inteiro.
  Future<List<Work>> worksOfMethod(
    String method, {
    int limit = 300,
    int offset = 0,
  }) async => [
    for (final w in await _pecasDeMetodo())
      if (w.method == method) w,
  ].skip(offset).take(limit).toList();

  // ------------------------------------------------------------------
  // Internos
  // ------------------------------------------------------------------

  Future<List<Composer>> _compositoresDaTabela() async {
    if (_compositores != null) return _compositores!;
    return DiagLog.medir('lista de compositores (tabela)', () async {
      final linhas = await _db.query('composers', orderBy: 'name');
      final desconhecidas = await _db.rawQuery(
        "SELECT COUNT(*) AS n FROM works WHERE composer = ''",
      );
      final nDesc = desconhecidas.first['n'] as int;
      return _compositores = [
        for (final r in linhas) Composer(r['name'] as String, r['n'] as int),
        if (nDesc > 0) Composer('', nDesc),
      ];
    }, resumo: (lista) => '${lista.length} grupos');
  }

  /// As obras com estes ids; os que não existem ficam de fora.
  Future<List<Work>> worksByIds(Iterable<int> ids) async {
    final todos = ids.toSet().toList();
    final obras = <Work>[];
    // Em lotes: o SQLite do Android aceita até 999 parâmetros por consulta.
    for (var i = 0; i < todos.length; i += 500) {
      final lote = todos.skip(i).take(500).toList();
      final linhas = await _db.query(
        'works',
        where: 'id IN (${List.filled(lote.length, '?').join(',')})',
        whereArgs: lote,
      );
      obras.addAll(linhas.map(Work.fromRow));
    }
    return obras;
  }

  /// As partituras semelhantes à obra [id], da mais parecida à menos. Vêm
  /// prontas do índice (`tool/semelhantes.py`); índice antigo não tem nenhuma.
  Future<List<Semelhante>> similarTo(int id) async {
    final tabela = await _db.query(
      'sqlite_master',
      where: "type = 'table' AND name = 'similar'",
    );
    if (tabela.isEmpty) return const [];
    final linhas = await _db.rawQuery(
      'SELECT w.*, s.score AS similar_score FROM similar s '
      'JOIN works w ON w.id = s.other_id WHERE s.work_id = ? '
      'ORDER BY s.score DESC, w.song, w.id',
      [id],
    );
    return [
      for (final r in linhas)
        Semelhante(Work.fromRow(r), (r['similar_score'] as num).toDouble()),
    ];
  }

  /// As peças de todos os métodos, por método e posição.
  Future<List<Work>> _pecasDeMetodo() async {
    if (_deMetodo != null) return _deMetodo!;
    final colunas = await _db.rawQuery('PRAGMA table_info(works)');
    if (!colunas.any((c) => c['name'] == 'method')) return _deMetodo = const [];
    final linhas = await _db.query(
      'works',
      where: 'method IS NOT NULL',
      orderBy: 'method, method_pos',
    );
    return _deMetodo = [for (final r in linhas) Work.fromRow(r)];
  }

  /// Todas as obras, lidas uma vez e guardadas.
  Future<List<_Entrada>> _carregarTodas() async {
    if (_todas != null) return _todas!;
    return DiagLog.medir('carregar todas as obras (na memória)', () async {
      final linhas = await _db.query('works', orderBy: 'id');
      return _todas = [for (final r in linhas) _Entrada(Work.fromRow(r))];
    }, resumo: (lista) => '${lista.length} obras');
  }

  /// Obras de um compositor, pelo índice `composer` (sem ler o resto).
  Future<List<_Entrada>> _doCompositor(String composer) async {
    return DiagLog.medir('obras de um compositor (consulta)', () async {
      final linhas = await _db.query(
        'works',
        where: 'composer = ?',
        whereArgs: [composer],
        orderBy: 'id',
      );
      return [for (final r in linhas) _Entrada(Work.fromRow(r))];
    }, resumo: (lista) => '${lista.length} obras');
  }

  static Iterable<_Entrada> _buscar(
    List<_Entrada> fonte,
    List<String> termos,
    bool onlyDedup,
    int? min,
    int? max,
    double? minRating,
    String? origin,
  ) => fonte.where(
    (e) =>
        e.casaTodos(termos) &&
        (!onlyDedup || e.w.isDedup) &&
        _nivelOk(e.w, min, max) &&
        _estrelasOk(e.w, minRating) &&
        _origemOk(e.w, origin),
  );

  /// Ordena, pagina e devolve. [termos] só na busca (relevância).
  static List<Work> _pagina(
    Iterable<_Entrada> achados,
    Ordem order,
    List<String>? termos,
    int limit,
    int offset,
  ) {
    final lista = achados.toList()
      ..sort((a, b) => _comparar(a, b, order, termos));
    final fim = (offset + limit).clamp(0, lista.length);
    if (offset >= fim) return [];
    return [for (final e in lista.sublist(offset, fim)) e.w];
  }

  static int _comparar(_Entrada a, _Entrada b, Ordem o, List<String>? termos) {
    int porNome() {
      final c = a.nomeKey.compareTo(b.nomeKey);
      return c != 0 ? c : a.w.id.compareTo(b.w.id);
    }

    switch (o) {
      case Ordem.nome:
        return porNome();
      case Ordem.nivel:
        final c = _nulosPorUltimo(
          a.w.level,
          b.w.level,
          (x, y) => x.compareTo(y),
        );
        return c != 0 ? c : porNome();
      case Ordem.popularidade:
        final c = _nulosPorUltimo(
          a.w.nViews,
          b.w.nViews,
          (x, y) => y.compareTo(x),
        );
        return c != 0 ? c : porNome();
      case Ordem.nota:
        final c = _nulosPorUltimo(
          a.w.rating,
          b.w.rating,
          (x, y) => y.compareTo(x),
        );
        if (c != 0) return c;
        final n = _nulosPorUltimo(
          a.w.nRatings,
          b.w.nRatings,
          (x, y) => y.compareTo(x),
        );
        return n != 0 ? n : porNome();
      case Ordem.relevancia:
        if (termos != null) {
          // quem casa no título ou na música vem antes de quem só casa no compositor
          final c =
              (a.casaTitulo(termos) ? 0 : 1) - (b.casaTitulo(termos) ? 0 : 1);
          if (c != 0) return c;
        }
        return porNome();
    }
  }

  /// Nulos depois de tudo, qualquer que seja a direção de [cmp].
  static int _nulosPorUltimo<T>(T? x, T? y, int Function(T, T) cmp) {
    if (x == null && y == null) return 0;
    if (x == null) return 1;
    if (y == null) return -1;
    return cmp(x, y);
  }

  static bool _nivelOk(Work w, int? min, int? max) {
    if (min == null && max == null) return true;
    final n = w.level;
    if (n == null) return false;
    return (min == null || n >= min) && (max == null || n <= max);
  }

  /// Origem (PDMX ou Mutopia). `null` = qualquer uma.
  static bool _origemOk(Work w, String? origin) =>
      origin == null || w.origem == origin;

  /// Nota mínima (estrelas). Sem nota, a obra fica de fora quando há mínimo.
  static bool _estrelasOk(Work w, double? min) =>
      min == null || (w.rating != null && w.rating! >= min);

  /// Termos normalizados: sem acento, minúsculos, sem pontuação; até 8.
  static List<String> _termos(String texto) =>
      _fold(texto)
          .split(_naoPalavra)
          .where((t) => t.isNotEmpty)
          .take(8)
          .toList();

  /// Minúsculas e sem acento (inclusive acento decomposto), para comparar nomes.
  static String _fold(String s) {
    final minusculas = s.toLowerCase().replaceAll(_marcas, '');
    final b = StringBuffer();
    for (final ch in minusculas.split('')) {
      b.write(_semAcento[ch] ?? ch);
    }
    return b.toString();
  }

  static final RegExp _naoPalavra = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
  static final RegExp _marcas = RegExp(r'\p{M}', unicode: true);

  static const Map<String, String> _semAcento = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'ą': 'a',
    'ç': 'c',
    'č': 'c',
    'ć': 'c',
    'ď': 'd',
    'ð': 'd',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'ě': 'e',
    'ę': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ı': 'i',
    'ł': 'l',
    'ľ': 'l',
    'ĺ': 'l',
    'ñ': 'n',
    'ń': 'n',
    'ň': 'n',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ø': 'o',
    'ő': 'o',
    'ř': 'r',
    'ŕ': 'r',
    'š': 's',
    'ś': 's',
    'ş': 's',
    'ß': 's',
    'ť': 't',
    'ţ': 't',
    'þ': 't',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ů': 'u',
    'ű': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'ž': 'z',
    'ź': 'z',
    'ż': 'z',
  };
}

/// Obra com as chaves de busca normalizadas. Calculadas na primeira vez que são
/// usadas, não na abertura: abrir o catálogo não pode esperar por isso.
class _Entrada {
  _Entrada(this.w);

  final Work w;
  String? _nomeKey;
  Set<String>? _titulo;
  Set<String>? _todas;

  String get nomeKey => _nomeKey ??= Catalog._fold(w.song);

  bool casaTodos(List<String> termos) => _casa(
    _todas ??= _palavras('${w.song} ${w.title} ${w.composer} ${w.artist}'),
    termos,
  );

  bool casaTitulo(List<String> termos) =>
      _casa(_titulo ??= _palavras('${w.song} ${w.title}'), termos);

  static Set<String> _palavras(String texto) =>
      Catalog._fold(texto)
          .split(Catalog._naoPalavra)
          .where((p) => p.isNotEmpty)
          .toSet();

  /// Cada termo começa alguma palavra da obra.
  static bool _casa(Set<String> palavras, List<String> termos) =>
      termos.every((t) => palavras.any((p) => p.startsWith(t)));
}
