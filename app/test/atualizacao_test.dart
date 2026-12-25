import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/main.dart';
import 'package:partituras_livres/ui/estado_app.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _fixture = 'test/fixtures/indice_teste.sqlite';

/// Só conta as chamadas, para ver a ligação do app com o ciclo de vida.
class _Espiao extends EstadoApp {
  int aberturas = 0;
  int voltas = 0;

  @override
  Future<void> iniciar() async => aberturas++;

  @override
  Future<void> aoVoltar() async => voltas++;
}

class _SoAbre extends EstadoApp {
  int aberturas = 0;

  @override
  Future<void> iniciar() async => aberturas++;
}

void main() {
  late Directory tmp;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() => tmp = Directory.systemTemp.createTempSync('atualizacao_teste'));
  tearDown(() => tmp.delete(recursive: true));

  Future<Catalog> catalogo(String nome, String versao) async {
    final caminho = p.join(tmp.path, nome);
    await File(_fixture).copy(caminho);
    final db = await openDatabase(caminho, singleInstance: false);
    await db.update(
      'meta',
      {'value': versao},
      where: 'key = ?',
      whereArgs: ['dataset_version'],
    );
    await db.close();
    return Catalog.open(caminho);
  }

  /// Sem fila nem manifest: as partituras salvas ficam fora destes testes.
  EstadoApp estadoCom(
    Future<Catalog?> Function(void Function(int, int) onProgresso) buscar,
  ) => EstadoApp(
    buscarVersaoNova: ({required onProgresso}) => buscar(onProgresso),
    abrirFila: () async => throw StateError('sem fila neste teste'),
  );

  test('voltar ao app instala a versão nova dos dados', () async {
    Catalog? nova;
    var checagens = 0;
    final estado = estadoCom((_) async {
      checagens++;
      return nova;
    })..catalogo = await catalogo('a.sqlite', 'teste-1');

    await estado.aoVoltar(); // nada novo
    expect(checagens, 1);
    expect(estado.versaoDados, isNull);

    nova = await catalogo('b.sqlite', 'teste-2');
    await estado.aoVoltar();
    expect(checagens, 2);
    expect(estado.versaoDados, 'teste-2');
    expect(estado.catalogo, same(nova));
    expect(estado.fase, FaseCatalogo.pronto);
    await nova.close();
  });

  test('voltar de novo durante uma checagem não começa outra', () async {
    final resposta = Completer<Catalog?>();
    var checagens = 0;
    final cat = await catalogo('a.sqlite', 'teste-1');
    final estado = estadoCom((_) {
      checagens++;
      return resposta.future;
    })..catalogo = cat;

    final primeira = estado.aoVoltar();
    await estado.aoVoltar();
    expect(checagens, 1);

    resposta.complete(null);
    await primeira;
    await cat.close();
  });

  test('download que falha no meio não deixa o estado atualizando', () async {
    final cat = await catalogo('a.sqlite', 'teste-1');
    final estado = estadoCom((onProgresso) async {
      onProgresso(10, 100);
      return null;
    })..catalogo = cat;

    await estado.aoVoltar();

    expect(estado.fase, FaseCatalogo.pronto);
    expect(estado.catalogo, same(cat));
    await cat.close();
  });

  test(
    'voltar depois de uma abertura que falhou tenta abrir de novo',
    () async {
      final estado = _SoAbre();
      await estado.aoVoltar(); // ainda abrindo: não faz nada
      expect(estado.aberturas, 0);

      estado.fase = FaseCatalogo.erro;
      await estado.aoVoltar();
      expect(estado.aberturas, 1);
    },
  );

  testWidgets('o app avisa o estado cada vez que volta para a frente', (
    tester,
  ) async {
    final estado = _Espiao();
    await tester.pumpWidget(ScoreBrowserApp(estado: estado));
    await tester.pump();
    expect(estado.aberturas, 1);
    expect(estado.voltas, 0);

    void passar(List<AppLifecycleState> estados) {
      for (final s in estados) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
    }

    // Puxar a barra de avisos tira o foco, mas não é sair do app.
    passar([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(estado.voltas, 0);

    const sair = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    const entrar = [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ];
    passar(sair);
    passar(entrar);
    expect(estado.voltas, 1);
    passar(sair);
    passar(entrar);
    expect(estado.voltas, 2);
  });
}
