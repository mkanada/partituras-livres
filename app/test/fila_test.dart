import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/download/destino_publico.dart';
import 'package:partituras_livres/download/fetcher.dart';
import 'package:partituras_livres/download/queue.dart';
import 'package:partituras_livres/remote/manifest.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/servidor_falso.dart';

const _mxlShard = '/dados/mxl-000.zip';
const _midShard = '/dados/mid-000.zip';

/// Obras de teste com um MXL e um MIDI cada, em duas fatias "store".
class _Catalogo {
  _Catalogo(int n) {
    final mxl = <int>[];
    final mid = <int>[];
    for (var i = 1; i <= n; i++) {
      final a = bytesDeTeste(300 + i, i);
      final b = bytesDeTeste(200 + i, i + 500);
      obras.add(
        Work(
          id: i,
          hash: 'Qm${i.toString().padLeft(6, '0')}abc',
          song: 'Música $i',
          title: '',
          composer: 'Compositor ${i % 3}',
          artist: '',
          genres: '',
          rating: null,
          nRatings: null,
          nViews: null,
          isDedup: false,
          license: '',
          level: 10 + i,
          levelWhy: '',
          mxl: Arquivo(
            shard: 0,
            off: mxl.length,
            len: a.length,
            crc: getCrc32(a),
          ),
          mid: Arquivo(
            shard: 0,
            off: mid.length,
            len: b.length,
            crc: getCrc32(b),
          ),
        ),
      );
      mxl.addAll(a);
      mid.addAll(b);
      conteudo[i] = (a, b);
    }
    arquivos = {
      _mxlShard: Uint8List.fromList(mxl),
      _midShard: Uint8List.fromList(mid),
    };
  }

  final List<Work> obras = [];
  final Map<int, (Uint8List, Uint8List)> conteudo = {};
  late final Map<String, Uint8List> arquivos;

  Manifest manifesto(Uri base) => Manifest(
    datasetVersion: 'teste-1',
    indexUrl: 'index.sqlite.gz',
    indexSha256: 'x',
    indexSize: 1,
    baseUrls: [base.resolve('dados/').toString()],
    mxlShards: const ['mxl-000.zip'],
    midShards: const ['mid-000.zip'],
    minAppVersion: 1,
  );
}

void main() {
  late Directory tmp;
  late ServidorFalso servidor;
  late String banco;
  late String pastaBaixados;
  late _Catalogo catalogo;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('fila_teste');
    banco = p.join(tmp.path, 'downloads.db');
    pastaBaixados = p.join(tmp.path, 'baixados');
    catalogo = _Catalogo(12);
    servidor = ServidorFalso(catalogo.arquivos);
    await servidor.iniciar();
  });

  tearDown(() async {
    await servidor.fechar();
    await tmp.delete(recursive: true);
  });

  Future<FilaDownload> abrir({int paralelos = 3, int tentativas = 3}) =>
      FilaDownload.abrir(
        caminhoBanco: banco,
        dirDestino: pastaBaixados,
        fetcher: Fetcher(timeout: const Duration(seconds: 5)),
        paralelos: paralelos,
        tentativas: tentativas,
        esperaBase: const Duration(milliseconds: 5),
      );

  Manifest manifesto() => catalogo.manifesto(servidor.base);

  test('baixa MXL e MIDI, com nomes legíveis e conteúdo conferido', () async {
    final fila = await abrir();
    expect(await fila.adicionar(catalogo.obras, manifest: manifesto()), 24);

    await fila.iniciar();

    final c = await fila.contagem();
    expect(c[Situacao.ok], 24);
    expect(c[Situacao.erro], 0);
    final itens = await fila.itens();
    final mxl = itens.firstWhere((i) => i.obraId == 3 && i.tipo == 'mxl');
    expect(p.basename(mxl.caminho), 'Compositor 0 - Música 3__Qm000003.mxl');
    expect(await File(mxl.caminho).readAsBytes(), catalogo.conteudo[3]!.$1);
    final mid = itens.firstWhere((i) => i.obraId == 3 && i.tipo == 'mid');
    expect(await File(mid.caminho).readAsBytes(), catalogo.conteudo[3]!.$2);
    await fila.fechar();
  });

  test('obra já na fila não entra de novo; sem MIDI, só o MXL', () async {
    final fila = await abrir();
    expect(await fila.adicionar(catalogo.obras, manifest: manifesto()), 24);
    expect(await fila.adicionar(catalogo.obras, manifest: manifesto()), 0);
    await fila.fechar();

    final outra = await abrir();
    final sem = [
      Work(
        id: 99,
        hash: 'Qmzz00000099',
        song: 'Só MXL',
        title: '',
        composer: '',
        artist: '',
        genres: '',
        rating: null,
        nRatings: null,
        nViews: null,
        isDedup: false,
        license: '',
        level: null,
        levelWhy: '',
        mxl: const Arquivo(shard: 0, off: 0, len: 1, crc: 0),
        mid: null,
      ),
    ];
    expect(await outra.adicionar(sem, manifest: manifesto(), mid: false), 1);
    expect(await outra.adicionar(sem, manifest: manifesto(), mid: true), 0);
    await outra.fechar();
  });

  test('erro passageiro (503) é refeito e acaba em ok', () async {
    servidor.regra = (req, n) async {
      if (n > 2) return false;
      req.response.statusCode = 503;
      await req.response.close();
      return true;
    };
    final fila = await abrir(paralelos: 1);
    await fila.adicionar(
      catalogo.obras.take(1),
      manifest: manifesto(),
      mid: false,
    );

    await fila.iniciar();

    final item = (await fila.itens()).single;
    expect(item.situacao, Situacao.ok);
    expect(item.tentativas, 3);
    expect(item.erro, isNull);
    expect(servidor.porCaminho[_mxlShard], 3);
    await fila.fechar();
  });

  test('erro definitivo (404) vira erro; tentarDeNovo recupera', () async {
    var faltando = true;
    servidor.regra = (req, n) async {
      if (!faltando) return false;
      req.response.statusCode = 404;
      await req.response.close();
      return true;
    };
    final fila = await abrir(paralelos: 1);
    await fila.adicionar(
      catalogo.obras.take(1),
      manifest: manifesto(),
      mid: false,
    );

    await fila.iniciar();

    final falha = (await fila.itens()).single;
    expect(falha.situacao, Situacao.erro);
    expect(falha.erro, contains('404'));
    expect(servidor.porCaminho[_mxlShard], 1, reason: '404 não repete');

    faltando = false;
    expect(await fila.tentarDeNovo(), 1);
    await fila.iniciar();
    expect((await fila.itens()).single.situacao, Situacao.ok);
    await fila.fechar();
  });

  test('fechar no meio do lote e reabrir: retoma sem baixar de novo', () async {
    servidor.atraso = const Duration(milliseconds: 30);
    final fila = await abrir(paralelos: 1);
    await fila.adicionar(
      catalogo.obras.take(6),
      manifest: manifesto(),
      mid: false,
    );

    final rodada = fila.iniciar();
    while ((await fila.contagem())[Situacao.ok]! < 3) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await fila.fechar(); // espera o arquivo em andamento terminar
    await rodada;

    final reaberta = await abrir(paralelos: 1);
    final antes = await reaberta.contagem();
    expect(antes[Situacao.ok], greaterThanOrEqualTo(3));
    expect(antes[Situacao.erro], 0);
    await reaberta.iniciar();

    expect((await reaberta.contagem())[Situacao.ok], 6);
    expect(
      servidor.pedidos.length,
      6,
      reason: 'cada arquivo pedido uma vez, nenhum refeito',
    );
    await reaberta.fechar();
  });

  test(
    'item que estava "baixando" quando o app fechou volta para a fila',
    () async {
      final fila = await abrir();
      await fila.adicionar(
        catalogo.obras.take(2),
        manifest: manifesto(),
        mid: false,
      );
      await fila.fechar();

      // Simula queda no meio de um download: a linha ficou "baixando".
      final db = await openDatabase(banco);
      await db.update('fila', {'situacao': 'baixando'});
      await db.close();

      final reaberta = await abrir();
      expect((await reaberta.contagem())[Situacao.aguardando], 2);
      await reaberta.iniciar();
      expect((await reaberta.contagem())[Situacao.ok], 2);
      await reaberta.fechar();
    },
  );

  test(
    'no máximo [paralelos] downloads ao mesmo tempo, e mais de um',
    () async {
      servidor.atraso = const Duration(milliseconds: 40);
      final fila = await abrir(paralelos: 3);
      await fila.adicionar(catalogo.obras, manifest: manifesto(), mid: false);

      await fila.iniciar();

      expect(servidor.pico, 3);
      expect((await fila.contagem())[Situacao.ok], 12);
      await fila.fechar();
    },
  );

  test('fila vazia: iniciar volta na hora', () async {
    final fila = await abrir();
    await fila.iniciar();
    expect((await fila.contagem())[Situacao.ok], 0);
    await fila.fechar();
  });

  group('cópia em Download (passo 15)', () {
    Future<FilaDownload> abrirComDestino(
      _DestinoFalso destino, {
      int tentativas = 3,
    }) => FilaDownload.abrir(
      caminhoBanco: banco,
      dirDestino: pastaBaixados,
      fetcher: Fetcher(timeout: const Duration(seconds: 5)),
      destino: destino,
      tentativas: tentativas,
      esperaBase: const Duration(milliseconds: 5),
    );

    test(
      'cada arquivo pronto ganha cópia em Download, com o MIME certo',
      () async {
        final destino = _DestinoFalso();
        final fila = await abrirComDestino(destino);
        await fila.adicionar(catalogo.obras.take(2), manifest: manifesto());
        await fila.iniciar();

        final itens = await fila.itens();
        expect(itens.every((i) => i.destino != null), isTrue);
        final mxl = itens.firstWhere((i) => i.tipo == 'mxl');
        expect(
          destino.salvos.map((s) => s.nome),
          contains(p.basename(mxl.caminho)),
        );
        final chamada = destino.salvos.firstWhere(
          (s) => s.nome == p.basename(mxl.caminho),
        );
        expect(chamada.mime, 'application/vnd.recordare.musicxml');
        expect(chamada.caminho, mxl.caminho);
        expect(
          destino.salvos.firstWhere((s) => s.mime == 'audio/midi'),
          isNotNull,
        );
        await fila.fechar();
      },
    );

    test(
      'falha ao copiar para Download vira erro; tentarDeNovo recupera',
      () async {
        final destino = _DestinoFalso(falhas: 1);
        final fila = await abrirComDestino(destino, tentativas: 1);
        await fila.adicionar(catalogo.obras.take(1), manifest: manifesto());
        await fila.iniciar();

        final erro = (await fila.itens(situacao: Situacao.erro)).single;
        expect(erro.erro, contains('sem espaço'));
        expect(erro.destino, isNull);

        expect(await fila.tentarDeNovo(), 1);
        await fila.iniciar();
        final c = await fila.contagem();
        expect(c[Situacao.ok], 2);
        expect(c[Situacao.erro], 0);
        await fila.fechar();
      },
    );

    test(
      'remover apaga a cópia do app e a de Download, e libera a obra',
      () async {
        final destino = _DestinoFalso();
        final fila = await abrirComDestino(destino);
        await fila.adicionar(catalogo.obras.take(2), manifest: manifesto());
        await fila.iniciar();

        final mxl = (await fila.itens()).firstWhere(
          (i) => i.obraId == 1 && i.tipo == 'mxl',
        );
        expect(await File(mxl.caminho).exists(), isTrue);
        await fila.remover(mxl.id);

        expect(await File(mxl.caminho).exists(), isFalse);
        expect(destino.apagados, [mxl.destino]);
        expect((await fila.itens()).any((i) => i.id == mxl.id), isFalse);
        // A obra 1 ainda tem o MIDI, então continua marcada como baixada.
        expect(await fila.obrasBaixadas([1, 2, 99]), {1, 2});
        await fila.fechar();
      },
    );

    test('se apagar em Download falhar, a fila não perde o item', () async {
      final destino = _DestinoFalso(falhaAoApagar: true);
      final fila = await abrirComDestino(destino);
      await fila.adicionar(catalogo.obras.take(1), manifest: manifesto());
      await fila.iniciar();

      final item = (await fila.itens()).first;
      await expectLater(
        fila.remover(item.id),
        throwsA(isA<DestinoException>()),
      );
      expect(await File(item.caminho).exists(), isTrue);
      expect((await fila.itens()).length, 2);
      await fila.fechar();
    });

    test('obrasBaixadas: só as que têm algum arquivo ok', () async {
      final fila = await abrir();
      await fila.adicionar(catalogo.obras.take(3), manifest: manifesto());
      await fila.iniciar();
      expect(await fila.obrasBaixadas([1, 2, 3]), {1, 2, 3});
      expect(await fila.obrasBaixadas(const []), isEmpty);
      await fila.fechar();
    });

    /// Catálogo "novo" em que o MXL da obra 1 foi corrigido (outros bytes).
    Work corrigida(Work o) {
      final novo = bytesDeTeste(350, 77);
      final fatia = catalogo.arquivos[_mxlShard]!;
      catalogo.arquivos[_mxlShard] = Uint8List.fromList([...fatia, ...novo]);
      catalogo.conteudo[o.id] = (novo, catalogo.conteudo[o.id]!.$2);
      return _copia(
        o,
        mxl: Arquivo(
          shard: 0,
          off: fatia.length,
          len: novo.length,
          crc: getCrc32(novo),
        ),
      );
    }

    test(
      'partitura corrigida no catálogo é baixada de novo, e só ela',
      () async {
        final destino = _DestinoFalso();
        final fila = await abrirComDestino(destino);
        await fila.adicionar(catalogo.obras.take(3), manifest: manifesto());
        await fila.iniciar();
        final antes = (await fila.itens()).firstWhere(
          (i) => i.obraId == 1 && i.tipo == 'mxl',
        );
        final obras = [
          corrigida(catalogo.obras[0]),
          ...catalogo.obras.skip(1).take(2),
        ];
        servidor.pedidos.clear();

        Future<int> atualizar() => fila.atualizarSalvos(
          buscarObras: (_) async => obras,
          manifest: manifesto(),
        );
        expect(await atualizar(), 1);

        final depois = (await fila.itens()).firstWhere((i) => i.id == antes.id);
        expect(servidor.pedidos.length, 1);
        expect(depois.situacao, Situacao.ok);
        expect(depois.caminho, antes.caminho);
        expect(
          await File(depois.caminho).readAsBytes(),
          catalogo.conteudo[1]!.$1,
        );
        expect(depois.destino, isNot(antes.destino));
        expect(destino.apagados, [antes.destino]);
        // Já está na versão atual: não baixa outra vez.
        expect(await atualizar(), 0);
        expect(servidor.pedidos.length, 1);
        await fila.fechar();
      },
    );

    test('sem rede, a versão antiga continua salva e tenta depois', () async {
      final fila = await abrir();
      await fila.adicionar(catalogo.obras.take(1), manifest: manifesto());
      await fila.iniciar();
      final velho = catalogo.conteudo[1]!.$1;
      final obras = [corrigida(catalogo.obras[0])];
      Future<int> atualizar() => fila.atualizarSalvos(
        buscarObras: (_) async => obras,
        manifest: manifesto(),
      );
      servidor.regra = (req, _) async {
        req.response.statusCode = 503;
        await req.response.close();
        return true;
      };
      expect(await atualizar(), 0);
      final item = (await fila.itens()).firstWhere((i) => i.tipo == 'mxl');
      expect(item.situacao, Situacao.ok);
      expect(await File(item.caminho).readAsBytes(), velho);

      servidor.regra = null;
      expect(await atualizar(), 1);
      expect(await File(item.caminho).readAsBytes(), catalogo.conteudo[1]!.$1);
      await fila.fechar();
    });

    test('id que agora é de outra obra não troca o arquivo', () async {
      final fila = await abrir();
      await fila.adicionar(catalogo.obras.take(1), manifest: manifesto());
      await fila.iniciar();
      final outra = _copia(corrigida(catalogo.obras[0]), hash: 'QmOUTRA0abc');
      expect(
        await fila.atualizarSalvos(
          buscarObras: (_) async => [outra],
          manifest: manifesto(),
        ),
        0,
      );
      await fila.fechar();
    });

    test('arquivos que dividiam o mesmo nome ganham um cada', () async {
      final obras = [
        for (var i = 0; i < 2; i++)
          _copia(catalogo.obras[i], hash: 'mutopia-99-${i + 1}', song: 'Suíte'),
      ];
      final iguais = [for (final o in obras) _copia(o, composer: 'Bach')];
      final fila = await abrir();
      await fila.adicionar(iguais, manifest: manifesto(), mid: false);
      await fila.iniciar();
      // Como uma versão antiga do app deixou: as duas linhas no mesmo arquivo.
      const velho = 'Bach - Suíte__mutopia-.mxl';
      final itens = await fila.itens();
      await File(itens[0].caminho).delete();
      await File(itens[1].caminho).rename(p.join(pastaBaixados, velho));
      await fila.fechar();
      final db = await openDatabase(banco);
      await db.update('fila', {'nome': velho});
      await db.close();

      final reaberta = await abrir();
      expect(
        await reaberta.atualizarSalvos(
          buscarObras: (_) async => iguais,
          manifest: manifesto(),
        ),
        2,
      );
      final novos = await reaberta.itens();
      expect(novos.map((i) => p.basename(i.caminho)), [
        'Bach - Suíte__mutopia-99-1.mxl',
        'Bach - Suíte__mutopia-99-2.mxl',
      ]);
      for (final i in novos) {
        expect(
          await File(i.caminho).readAsBytes(),
          catalogo.conteudo[i.obraId]!.$1,
        );
      }
      expect(await File(p.join(pastaBaixados, velho)).exists(), isFalse);
      await reaberta.fechar();
    });

    test('mimeDoTipo: MXL e MIDI', () {
      expect(mimeDoTipo('mxl'), 'application/vnd.recordare.musicxml');
      expect(mimeDoTipo('mid'), 'audio/midi');
    });
  });
}

Work _copia(
  Work o, {
  String? hash,
  String? song,
  String? composer,
  Arquivo? mxl,
}) => Work(
  id: o.id,
  hash: hash ?? o.hash,
  song: song ?? o.song,
  title: o.title,
  composer: composer ?? o.composer,
  artist: o.artist,
  genres: o.genres,
  rating: o.rating,
  nRatings: o.nRatings,
  nViews: o.nViews,
  isDedup: o.isDedup,
  license: o.license,
  level: o.level,
  levelWhy: o.levelWhy,
  mxl: mxl ?? o.mxl,
  mid: o.mid,
);

class _Salvo {
  _Salvo(this.caminho, this.nome, this.mime, this.destino);
  final String caminho;
  final String nome;
  final String mime;
  final String destino;
}

/// Destino público em memória: guarda o que foi "salvo" e "apagado".
class _DestinoFalso implements DestinoPublico {
  _DestinoFalso({this.falhas = 0, this.falhaAoApagar = false});

  /// Quantas gravações falham antes de dar certo.
  int falhas;
  final bool falhaAoApagar;
  final List<_Salvo> salvos = [];
  final List<String> apagados = [];

  @override
  Future<String> salvar(String caminho, String nome, String mime) async {
    if (falhas > 0) {
      falhas--;
      throw DestinoException('sem espaço em Download');
    }
    final destino = 'content://teste/${salvos.length + 1}';
    salvos.add(_Salvo(caminho, nome, mime, destino));
    return destino;
  }

  @override
  Future<void> apagar(String destino) async {
    if (falhaAoApagar) throw DestinoException('sem permissão para apagar');
    apagados.add(destino);
  }
}
