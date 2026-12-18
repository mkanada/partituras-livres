import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/diag/diag_log.dart';
import 'package:partituras_livres/diag/diag_relatorio.dart';
import 'package:partituras_livres/diag/diag_storage.dart';
import 'package:path/path.dart' as p;

void _ligar(DiagStorage s) {
  DiagLog.init(armazenamento: s, instalarHandlers: false, batimentos: false);
}

void main() {
  tearDown(DiagLog.desligarParaTeste);

  group('DiagLog', () {
    test('sem init, nada é gravado e medir só devolve o valor', () async {
      DiagLog.log('x', 'ignorado');
      expect(DiagLog.ativo, isFalse);
      expect(DiagLog.snapshot(), isEmpty);
      final v = await DiagLog.medir('op', () async => 7);
      expect(v, 7);
    });

    test('grava no app.log e na sessão, com tag e tempo', () {
      final s = MemoryDiagStorage();
      _ligar(s);
      DiagLog.log('tempo', 'abrir: 12 ms');

      final sessao = DiagLog.chaveSessao!;
      expect(sessao, startsWith('s'));
      expect(s.read('app'), contains('[tempo] abrir: 12 ms'));
      expect(s.read(sessao), contains('[tempo] abrir: 12 ms'));
      expect(s.read('app'), matches(RegExp(r'\+\d+ms \[app\] iniciou')));
    });

    test('mantém só as duas sessões encerradas mais a atual', () {
      final s = MemoryDiagStorage()
        ..append('s20260101-000000000', 'velha 1')
        ..append('s20260102-000000000', 'velha 2')
        ..append('s20260103-000000000', 'encerrada 3')
        ..append('s20260104-000000000', 'encerrada 4');
      _ligar(s);

      final sessoes = s.keys().where((k) => k.startsWith('s')).toList();
      expect(sessoes, hasLength(3));
      expect(sessoes, isNot(contains('s20260101-000000000')));
      expect(sessoes, contains('s20260103-000000000'));
      expect(sessoes, contains('s20260104-000000000'));
      expect(sessoes, contains(DiagLog.chaveSessao));
    });

    test('medir registra o tempo e o resumo', () async {
      final s = MemoryDiagStorage();
      _ligar(s);
      final v = await DiagLog.medir(
        'carregar obras',
        () async => [1, 2, 3],
        resumo: (l) => '${l.length} obras',
      );
      expect(v, [1, 2, 3]);
      expect(
        s.read('app'),
        matches(RegExp(r'\[tempo\] carregar obras: \d+ ms — 3 obras')),
      );
    });

    test('medir registra a falha e relança o erro', () async {
      final s = MemoryDiagStorage();
      _ligar(s);
      await expectLater(
        DiagLog.medir<int>('quebrar', () async => throw StateError('não')),
        throwsA(isA<StateError>()),
      );
      final texto = s.read('app');
      expect(texto, contains('[tempo] quebrar FALHOU'));
      expect(texto, contains('[erro] quebrar: Bad state: não'));
    });

    test('erro registra a mensagem com a pilha', () {
      final s = MemoryDiagStorage();
      _ligar(s);
      DiagLog.erro('catálogo', 'falhou', StackTrace.fromString('#0 aqui'));
      final texto = s.read('app');
      expect(texto, contains('[erro] catálogo: falhou'));
      expect(texto, contains('#0 aqui'));
    });

    test('retratos aparecem no snapshot; um que falha vira texto', () {
      _ligar(MemoryDiagStorage());
      DiagLog.retrato('tela', () => {'obras': 5});
      DiagLog.retrato('ruim', () => throw StateError('quebrou'));

      final snap = DiagLog.snapshot();
      expect(snap['tela'], {'obras': 5});
      expect(snap['ruim'], startsWith('erro ao ler'));
      expect(DiagLog.snapshotJson(), contains('"obras": 5'));

      DiagLog.soltarRetrato('tela');
      expect(DiagLog.snapshot().containsKey('tela'), isFalse);
    });
  });

  group('FileDiagStorage', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('diag_test'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('grava em arquivo e lê de volta', () {
      final s = FileDiagStorage(tmp.path);
      s.append('app', 'primeira');
      s.append('app', 'segunda');
      expect(File(p.join(tmp.path, 'app.log')).existsSync(), isTrue);
      expect(s.read('app'), 'primeira\nsegunda\n');
      expect(s.keys(), ['app']);
    });

    test('rotaciona para .1.log quando passa do limite, sem perder linhas', () {
      final s = FileDiagStorage(tmp.path, maxBytes: 200);
      final linhas = [for (var i = 0; i < 30; i++) 'linha $i com algum texto'];
      for (final l in linhas) {
        s.append('app', l);
      }
      expect(File(p.join(tmp.path, 'app.1.log')).existsSync(), isTrue);
      expect(s.keys(), ['app']);
      final lidas = s.read('app').split('\n').where((l) => l.isNotEmpty);
      // Só as linhas dos dois últimos arquivos sobram; a mais nova está no fim.
      expect(lidas.last, linhas.last);
      expect(lidas.length, lessThan(linhas.length));
      expect(lidas.length, greaterThan(3));
    });

    test('remove apaga o arquivo e a rotação', () {
      final s = FileDiagStorage(tmp.path, maxBytes: 50);
      for (var i = 0; i < 10; i++) {
        s.append('s1', 'uma linha de tamanho razoável $i');
      }
      s.remove('s1');
      expect(tmp.listSync(), isEmpty);
    });
  });

  group('relatório', () {
    test('nome segue o padrão partituras-diag-AAAAMMDD-HHMMSS.zip', () {
      expect(
        nomeRelatorio(DateTime(2026, 12, 18, 9, 5, 7)),
        'partituras-diag-20261218-090507.zip',
      );
    });

    test(
      'zip traz relatório, estado e os logs, com as medições em destaque',
      () {
        final s = MemoryDiagStorage()
          ..append('app', 'x [app] iniciou')
          ..append('app', 'x [tempo] abrir índice: 40 ms')
          ..append('app', 'x [debug] algo')
          ..append('app', 'x [erro] catálogo: quebrou');

        final bytes = montarRelatorioZip(
          em: DateTime(2026, 12, 18),
          oQueAconteceu: '  travou na lista  ',
          storage: s,
          estado: {
            'tela': {'obras': 5},
          },
        );
        final zip = ZipDecoder().decodeBytes(bytes);

        String conteudo(String nome) =>
            utf8.decode(zip.findFile(nome)!.content as List<int>);

        final relatorio = conteudo('relatorio.txt');
        expect(relatorio, contains('travou na lista'));
        expect(relatorio, contains('[tempo] abrir índice: 40 ms'));
        expect(relatorio, contains('[erro] catálogo: quebrou'));
        expect(relatorio, isNot(contains('algo')));

        final estado = jsonDecode(conteudo('estado.json')) as Map;
        expect(estado['tela'], {'obras': 5});

        expect(conteudo('logs/app.log'), contains('[debug] algo'));
      },
    );

    test('sem nada a resumir, diz que não há medições', () {
      final bytes = montarRelatorioZip(
        em: DateTime(2026, 12, 18),
        oQueAconteceu: '',
        storage: MemoryDiagStorage(),
        estado: const {},
      );
      final zip = ZipDecoder().decodeBytes(bytes);
      final relatorio = utf8.decode(
        zip.findFile('relatorio.txt')!.content as List<int>,
      );
      expect(relatorio, contains('(nada)'));
      expect(relatorio, contains('(nenhuma)'));
    });
  });
}
