import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../catalog/catalog.dart';
import '../diag/diag_log.dart';
import '../remote/manifest.dart';
import 'destino_publico.dart';
import 'fetcher.dart';
import 'nomes.dart';

/// Situação de um arquivo na fila. Gravada como texto no banco.
enum Situacao { aguardando, baixando, ok, erro }

/// Um arquivo (MXL ou MIDI) de uma obra, na fila.
class ItemDownload {
  const ItemDownload({
    required this.id,
    required this.obraId,
    required this.tipo,
    required this.caminho,
    required this.situacao,
    required this.tentativas,
    required this.erro,
    required this.destino,
  });

  final int id;
  final int obraId;

  /// `mxl` ou `mid`.
  final String tipo;

  /// Onde o arquivo vai ficar (ou ficou), com o nome legível. É a cópia do
  /// app: "Abrir com" e "Compartilhar" usam este caminho.
  final String caminho;
  final Situacao situacao;

  /// Tentativas feitas na última rodada.
  final int tentativas;

  /// Mensagem do último erro; `null` se não houve.
  final String? erro;

  /// Cópia em Download (`content://` ou caminho), quando já foi salva.
  final String? destino;
}

/// Fila de downloads de partituras (passo 14).
///
/// Cada arquivo é uma linha na tabela `fila` de um banco próprio, então a fila
/// sobrevive ao fechar o app: ao reabrir, o que estava "baixando" volta para
/// "aguardando" e o resto continua de onde parou. Até [paralelos] arquivos
/// baixam ao mesmo tempo. Cada arquivo tem até [tentativas] tentativas, com
/// espera crescente entre elas ([esperaBase] × número da tentativa).
///
/// Uso: [adicionar] (grava as linhas) e [iniciar] (baixa o que está
/// aguardando). [iniciar] só retorna quando a fila acaba ou [pausar] é
/// chamado; a UI não precisa esperar por ele.
class FilaDownload {
  FilaDownload._(
    this._db,
    this.dirDestino,
    this._fetcher,
    this._destino,
    this._paralelos,
    this._tentativasMax,
    this._esperaBase,
  );

  final Database _db;

  /// Pasta onde os arquivos prontos são gravados.
  final String dirDestino;
  final Fetcher _fetcher;
  final DestinoPublico? _destino;
  final int _paralelos;
  final int _tentativasMax;
  final Duration _esperaBase;

  /// Ids na fila de memória (aguardando a vez) e em andamento.
  final Queue<int> _pendentes = Queue<int>();
  final Set<int> _emCurso = <int>{};
  Future<void>? _execucao;
  Future<int>? _atualizacao;
  bool _parando = false;

  final StreamController<void> _mudou = StreamController<void>.broadcast();

  /// Avisa quando alguma situação mudou (para a tela reler [itens]).
  Stream<void> get mudancas => _mudou.stream;

  static const _schema = '''
CREATE TABLE fila (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  obra_id INTEGER NOT NULL,
  tipo TEXT NOT NULL,
  nome TEXT NOT NULL,
  url TEXT NOT NULL,
  inicio INTEGER NOT NULL,
  tamanho INTEGER NOT NULL,
  crc INTEGER NOT NULL,
  situacao TEXT NOT NULL,
  tentativas INTEGER NOT NULL DEFAULT 0,
  erro TEXT,
  destino TEXT,
  UNIQUE (obra_id, tipo)
)''';

  /// Abre (ou cria) a fila em [caminhoBanco]; os arquivos vão para [dirDestino].
  /// Com [destino], cada arquivo pronto também é copiado para Download.
  static Future<FilaDownload> abrir({
    required String caminhoBanco,
    required String dirDestino,
    Fetcher? fetcher,
    DestinoPublico? destino,
    int paralelos = 3,
    int tentativas = 3,
    Duration esperaBase = const Duration(seconds: 2),
  }) async {
    await Directory(dirDestino).create(recursive: true);
    final db = await openDatabase(
      caminhoBanco,
      version: 2,
      onCreate: (db, _) => db.execute(_schema),
      onUpgrade: (db, antiga, _) async {
        if (antiga < 2) {
          await db.execute('ALTER TABLE fila ADD COLUMN destino TEXT');
        }
      },
    );
    // Quem estava "baixando" quando o app fechou volta para a fila.
    await db.update(
      'fila',
      {'situacao': Situacao.aguardando.name},
      where: 'situacao = ?',
      whereArgs: [Situacao.baixando.name],
    );
    return FilaDownload._(
      db,
      dirDestino,
      fetcher ?? Fetcher(),
      destino,
      paralelos,
      tentativas,
      esperaBase,
    );
  }

  /// Põe na fila os arquivos das [obras] (MXL, MIDI, ou os dois). Quem já está
  /// na fila, com qualquer situação, não entra de novo. Devolve quantos entraram.
  Future<int> adicionar(
    Iterable<Work> obras, {
    required Manifest manifest,
    bool mxl = true,
    bool mid = true,
  }) async {
    var novos = 0;
    await _db.transaction((txn) async {
      for (final obra in obras) {
        for (final tipo in [if (mxl) 'mxl', if (mid) 'mid']) {
          final arq = tipo == 'mxl' ? obra.mxl : obra.mid;
          if (arq == null) continue;
          final ja = await txn.query(
            'fila',
            columns: ['id'],
            where: 'obra_id = ? AND tipo = ?',
            whereArgs: [obra.id, tipo],
          );
          if (ja.isNotEmpty) continue;
          await txn.insert('fila', {
            'obra_id': obra.id,
            'tipo': tipo,
            'nome': nomeLegivel(
              composerDisplay: obra.composerDisplay,
              song: obra.song,
              hash: obra.hash,
              ext: tipo,
            ),
            'url': _urlDaFatia(manifest, tipo, arq.shard).toString(),
            'inicio': arq.off,
            'tamanho': arq.len,
            'crc': arq.crc,
            'situacao': Situacao.aguardando.name,
          });
          novos++;
        }
      }
    });
    if (novos > 0) _mudou.add(null);
    return novos;
  }

  static Uri _urlDaFatia(Manifest m, String tipo, int fatia) {
    final nomes = tipo == 'mxl' ? m.mxlShards : m.midShards;
    if (fatia < 0 || fatia >= nomes.length) {
      throw ManifestException('O manifest não tem a fatia $tipo nº $fatia.');
    }
    return Uri.parse(m.baseUrls.first).resolve(nomes[fatia]);
  }

  /// Baixa o que está aguardando. Devolve quando a fila acaba ou após [pausar].
  /// Chamar de novo com a fila em andamento só põe na vez os itens novos.
  Future<void> iniciar() async {
    _parando = false;
    final linhas = await _db.query(
      'fila',
      columns: ['id'],
      where: 'situacao = ?',
      whereArgs: [Situacao.aguardando.name],
      orderBy: 'id',
    );
    // Sem await depois deste ponto até o fim: a fila de memória e a execução
    // mudam juntas.
    for (final l in linhas) {
      final id = l['id'] as int;
      if (_emCurso.add(id)) _pendentes.add(id);
    }
    _execucao ??= _rodar();
    return _execucao!;
  }

  Future<void> _rodar() async {
    while (true) {
      await Future.wait([for (var i = 0; i < _paralelos; i++) _trabalhador()]);
      // Sem await daqui até o fim: quem chega agora vê `_execucao` nulo e
      // começa uma nova rodada, em vez de ficar esperando numa que acabou.
      if (_parando || _pendentes.isEmpty) break;
    }
    _execucao = null;
  }

  Future<void> _trabalhador() async {
    while (!_parando && _pendentes.isNotEmpty) {
      final id = _pendentes.removeFirst();
      try {
        await _processar(id);
      } finally {
        _emCurso.remove(id);
      }
    }
  }

  Future<void> _processar(int id) async {
    final linha = (await _db.query(
      'fila',
      where: 'id = ?',
      whereArgs: [id],
    )).single;
    final nome = linha['nome'] as String;
    final tipo = linha['tipo'] as String;
    final destino = p.join(dirDestino, nome);
    final trecho = Trecho(
      url: Uri.parse(linha['url'] as String),
      inicio: linha['inicio'] as int,
      tamanho: linha['tamanho'] as int,
      crc: linha['crc'] as int,
    );

    for (var tentativa = 1; ; tentativa++) {
      await _gravar(id, Situacao.baixando, tentativas: tentativa);
      try {
        await _fetcher.baixar(trecho, destino);
        // Se a cópia em Download falhar, a linha vai para erro (e a próxima
        // rodada baixa de novo, o que é barato: são poucos KB).
        final salvo = _destino == null
            ? null
            : await _destino.salvar(destino, nome, mimeDoTipo(tipo));
        await _gravar(id, Situacao.ok, tentativas: tentativa, destino: salvo);
        return;
      } catch (e) {
        final msg = e.toString();
        final retentavel = e is DownloadException ? e.retentavel : true;
        if (!retentavel || tentativa >= _tentativasMax) {
          await _gravar(id, Situacao.erro, tentativas: tentativa, erro: msg);
          DiagLog.log('download', 'erro: $nome: $msg');
          return;
        }
        DiagLog.log('download', 'tentativa $tentativa de $nome falhou: $msg');
        await Future<void>.delayed(_esperaBase * tentativa);
        if (_parando) {
          await _gravar(id, Situacao.aguardando, tentativas: tentativa);
          return;
        }
      }
    }
  }

  Future<void> _gravar(
    int id,
    Situacao s, {
    required int tentativas,
    String? erro,
    String? destino,
  }) async {
    await _db.update(
      'fila',
      {
        'situacao': s.name,
        'tentativas': tentativas,
        'erro': erro,
        'destino': destino,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    _mudou.add(null);
  }

  /// Baixa de novo os arquivos salvos que mudaram no catálogo (partitura
  /// corrigida) e devolve quantas obras foram atualizadas.
  ///
  /// A versão de um arquivo é o CRC-32 dele: a fila guarda o do que foi baixado
  /// e o catálogo traz o atual. O arquivo antigo continua valendo até o novo
  /// chegar inteiro. Se um download falhar, para ali; a próxima abertura do app
  /// tenta de novo.
  Future<int> atualizarSalvos({
    required Future<List<Work>> Function(Iterable<int> ids) buscarObras,
    required Manifest manifest,
  }) => _atualizacao ??= _atualizarSalvos(
    buscarObras,
    manifest,
  ).whenComplete(() => _atualizacao = null);

  Future<int> _atualizarSalvos(
    Future<List<Work>> Function(Iterable<int> ids) buscarObras,
    Manifest manifest,
  ) async {
    _parando = false;
    final linhas = await _db.query(
      'fila',
      where: 'situacao = ?',
      whereArgs: [Situacao.ok.name],
      orderBy: 'id',
    );
    if (linhas.isEmpty) return 0;
    final obras = {
      for (final o in await buscarObras(linhas.map((l) => l['obra_id'] as int)))
        o.id: o,
    };
    // Versões antigas do app davam o mesmo nome a obras diferentes do Mutopia:
    // só a última baixada ficou no arquivo, então todas são baixadas de novo.
    final usos = <String, int>{};
    for (final l in linhas) {
      final n = (l['nome'] as String).toLowerCase();
      usos[n] = (usos[n] ?? 0) + 1;
    }
    final atualizadas = <int>{};
    for (final l in linhas) {
      if (_parando) break;
      final obra = obras[l['obra_id'] as int];
      final nome = l['nome'] as String;
      final tipo = l['tipo'] as String;
      final arq = tipo == 'mxl' ? obra?.mxl : obra?.mid;
      if (obra == null || arq == null || !_mesmaObra(nome, obra.hash)) continue;
      final repetido = usos[nome.toLowerCase()]! > 1;
      if (arq.crc == l['crc'] && arq.len == l['tamanho'] && !repetido) continue;
      final id = l['id'] as int;
      if (!_emCurso.add(id)) continue;
      try {
        final existe = await _db.query(
          'fila',
          columns: ['id'],
          where: 'id = ? AND situacao = ?',
          whereArgs: [id, Situacao.ok.name],
        );
        if (existe.isEmpty) continue; // apagada enquanto as outras baixavam
        await _trocar(l, obra, arq, manifest, novoNome: repetido);
        atualizadas.add(obra.id);
      } catch (e) {
        DiagLog.log('download', 'atualizar $nome falhou: $e');
        break;
      } finally {
        _emCurso.remove(id);
      }
    }
    if (atualizadas.isNotEmpty) {
      DiagLog.log('download', '${atualizadas.length} obras atualizadas');
      _mudou.add(null);
    }
    return atualizadas.length;
  }

  /// O nome termina com o começo do hash da obra (ver [nomeLegivel]).
  static bool _mesmaObra(String nome, String hash) {
    final base = p.basenameWithoutExtension(nome);
    final i = base.lastIndexOf('__');
    return i >= 0 && hash.startsWith(base.substring(i + 2));
  }

  /// Baixa a versão atual de um arquivo salvo e põe no lugar da antiga.
  Future<void> _trocar(
    Map<String, Object?> linha,
    Work obra,
    Arquivo arq,
    Manifest manifest, {
    required bool novoNome,
  }) async {
    final tipo = linha['tipo'] as String;
    final antigo = linha['nome'] as String;
    final nome = novoNome
        ? nomeLegivel(
            composerDisplay: obra.composerDisplay,
            song: obra.song,
            hash: obra.hash,
            ext: tipo,
          )
        : antigo;
    final url = _urlDaFatia(manifest, tipo, arq.shard);
    final caminho = p.join(dirDestino, nome);
    await _fetcher.baixar(
      Trecho(url: url, inicio: arq.off, tamanho: arq.len, crc: arq.crc),
      caminho,
    );
    final salvo = _destino == null
        ? null
        : await _destino.salvar(caminho, nome, mimeDoTipo(tipo));
    await _db.update(
      'fila',
      {
        'nome': nome,
        'url': url.toString(),
        'inicio': arq.off,
        'tamanho': arq.len,
        'crc': arq.crc,
        'destino': salvo,
      },
      where: 'id = ?',
      whereArgs: [linha['id']],
    );

    // A cópia antiga só sai se nenhuma outra linha ainda aponta para ela. Se
    // não der para apagar, sobra um arquivo, mas a versão nova está salva.
    final destino = linha['destino'] as String?;
    if (destino != null && destino != salvo && _destino != null) {
      if (!await _emUso('destino', destino)) {
        try {
          await _destino.apagar(destino);
        } catch (e) {
          DiagLog.log('download', 'cópia antiga de $nome não apagada: $e');
        }
      }
    }
    if (nome != antigo && !await _emUso('nome', antigo)) {
      final copia = File(p.join(dirDestino, antigo));
      if (await copia.exists()) await copia.delete();
    }
  }

  Future<bool> _emUso(String coluna, String valor) async => (await _db.query(
    'fila',
    columns: ['id'],
    where: '$coluna = ?',
    whereArgs: [valor],
    limit: 1,
  )).isNotEmpty;

  /// Os arquivos de [tipo] destas obras, na ordem de [obraIds], depois de
  /// baixar os que faltam (os que tinham dado erro tentam de novo). As obras já
  /// precisam estar na fila ([adicionar]). Quem não chegar fica de fora.
  Future<List<ItemDownload>> esperar(
    List<int> obraIds, {
    String tipo = 'mxl',
  }) async {
    if (obraIds.isEmpty) return const [];
    final marcas = List.filled(obraIds.length, '?').join(',');
    final daqui = 'tipo = ? AND obra_id IN ($marcas)';
    final args = [tipo, ...obraIds];

    Future<Map<int, ItemDownload>> prontos() async => {
      for (final i in await itens(situacao: Situacao.ok))
        if (i.tipo == tipo) i.obraId: i,
    };

    var salvos = await prontos();
    if (!obraIds.every(salvos.containsKey)) {
      final n = await _db.update(
        'fila',
        {'situacao': Situacao.aguardando.name, 'tentativas': 0, 'erro': null},
        where: 'situacao = ? AND $daqui',
        whereArgs: [Situacao.erro.name, ...args],
      );
      if (n > 0) _mudou.add(null);
      // A fila é em ordem de chegada: estes são os últimos, então esperar a
      // rodada inteira é esperar por eles.
      await iniciar();
      salvos = await prontos();
    }
    return [for (final id in obraIds) ?salvos[id]];
  }

  /// Os itens com erro voltam para a fila; chame [iniciar] depois.
  Future<int> tentarDeNovo() async {
    final n = await _db.update(
      'fila',
      {'situacao': Situacao.aguardando.name, 'tentativas': 0, 'erro': null},
      where: 'situacao = ?',
      whereArgs: [Situacao.erro.name],
    );
    if (n > 0) _mudou.add(null);
    return n;
  }

  /// Para de pegar novos itens. Espera os que já estão em andamento terminarem
  /// (cancelar um download no meio não compensa); o resto fica "aguardando".
  Future<void> pausar() async {
    _parando = true;
    await _atualizacao;
    await _execucao;
    _pendentes.clear();
    _emCurso.clear();
  }

  /// Todos os itens, ou só os de uma [situacao], na ordem em que entraram.
  Future<List<ItemDownload>> itens({Situacao? situacao}) async {
    final linhas = await _db.query(
      'fila',
      where: situacao == null ? null : 'situacao = ?',
      whereArgs: situacao == null ? null : [situacao.name],
      orderBy: 'id',
    );
    return [
      for (final l in linhas)
        ItemDownload(
          id: l['id'] as int,
          obraId: l['obra_id'] as int,
          tipo: l['tipo'] as String,
          caminho: p.join(dirDestino, l['nome'] as String),
          situacao: Situacao.values.byName(l['situacao'] as String),
          tentativas: l['tentativas'] as int,
          erro: l['erro'] as String?,
          destino: l['destino'] as String?,
        ),
    ];
  }

  /// Quais destas obras já têm um arquivo baixado (qualquer tipo). Usado para
  /// marcar na lista e não baixar de novo.
  Future<Set<int>> obrasBaixadas(Iterable<int> ids) async {
    final lista = ids.toList();
    if (lista.isEmpty) return {};
    final marcas = List.filled(lista.length, '?').join(',');
    final linhas = await _db.rawQuery(
      'SELECT DISTINCT obra_id FROM fila '
      'WHERE situacao = ? AND obra_id IN ($marcas)',
      [Situacao.ok.name, ...lista],
    );
    return {for (final l in linhas) l['obra_id'] as int};
  }

  /// Tira um item da fila: apaga a cópia do app e a cópia em Download. Se a
  /// cópia em Download não puder ser apagada, lança e não mexe na fila.
  Future<void> remover(int id) async {
    if (_emCurso.contains(id)) {
      throw StateError('O arquivo está sendo baixado; espere terminar.');
    }
    final linhas = await _db.query('fila', where: 'id = ?', whereArgs: [id]);
    if (linhas.isEmpty) return;
    final linha = linhas.single;
    final destino = linha['destino'] as String?;
    if (destino != null && _destino != null) {
      await _destino.apagar(destino);
    }
    final copia = File(p.join(dirDestino, linha['nome'] as String));
    if (await copia.exists()) await copia.delete();
    await _db.delete('fila', where: 'id = ?', whereArgs: [id]);
    _mudou.add(null);
  }

  /// Quantos itens há em cada situação.
  Future<Map<Situacao, int>> contagem() async {
    final linhas = await _db.rawQuery(
      'SELECT situacao, COUNT(*) AS n FROM fila GROUP BY situacao',
    );
    final mapa = {for (final s in Situacao.values) s: 0};
    for (final l in linhas) {
      mapa[Situacao.values.byName(l['situacao'] as String)] = l['n'] as int;
    }
    return mapa;
  }

  /// Para a fila (esperando o que está em andamento), fecha o banco e o HTTP.
  Future<void> fechar() async {
    await pausar();
    await _mudou.close();
    await _db.close();
    _fetcher.fechar();
  }
}
