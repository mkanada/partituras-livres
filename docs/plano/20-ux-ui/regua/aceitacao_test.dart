// Régua do passo 20 (melhorias de UX/UI): um ou mais testes por item da
// revisão das telas. O nome de cada teste começa com o item (R01 a R18; o R04
// é do catálogo e é medido por catalogo.py). Um item conta como feito quando
// todos os testes dele passam.
//
// Este arquivo é da régua: não o edite. O medir.sh o copia para
// app/test/regua_aceitacao_test.dart, roda e apaga a cópia.

// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/ajustes/tela_ajustes.dart';
import 'package:partituras_livres/ajustes/tema_app.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/download/queue.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/baixados/tela_baixados.dart';
import 'package:partituras_livres/ui/aba_buscar.dart';
import 'package:partituras_livres/ui/casca.dart';
import 'package:partituras_livres/ui/estado_app.dart';
import 'package:partituras_livres/ui/filtros.dart';
import 'package:partituras_livres/ui/linha_obra.dart';
import 'package:partituras_livres/ui/lista_obras.dart';
import 'package:partituras_livres/ui/tela_detalhe.dart';
import 'package:partituras_livres/ui/tela_inicial.dart';
import 'package:partituras_livres/ui/tela_sobre.dart';
import 'package:partituras_livres/viewer/tela_partitura.dart';
import 'package:partituras_livres/viewer/visualizador_cubit.dart';
import 'package:partituras_livres/viewer/visualizador_estado.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zywny_comum/ui/page_pager.dart';

import '../screenshots/telas_pastas.dart';

const _fixture = 'test/fixtures/indice_teste.sqlite';
const _mxl = 'test/fixtures/minueto_petzold.mxl';
const _emPe = Size(360, 800);
const _deitado = Size(800, 360);

late AppLocalizations pt;

Widget _app(Widget casa, {Locale locale = const Locale('pt')}) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('en'), Locale('pt')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: casa,
);

Future<void> _pump(
  WidgetTester t,
  Widget casa, {
  Size tela = _emPe,
  Locale locale = const Locale('pt'),
}) async {
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(casa, locale: locale));
  await t.pump();
}

/// Deixa o I/O de verdade (banco, arquivos) andar.
Future<void> _io(WidgetTester t, {int ms = 200}) async {
  await t.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
  await t.pump();
}

Future<void> _ate(WidgetTester t, Finder f) async {
  for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
    await _io(t, ms: 50);
  }
}

/// O retângulo de [f] está inteiro dentro da tela [tela].
bool _naTela(WidgetTester t, Finder f, Size tela) {
  if (f.evaluate().isEmpty) return false;
  final r = t.getRect(f.first);
  return r.top >= 0 &&
      r.left >= 0 &&
      r.bottom <= tela.height &&
      r.right <= tela.width;
}

Work _obra({
  int id = 1,
  String song = 'Minueto',
  String title = '',
  String composer = 'J. S. Bach',
  String artist = '',
  String genres = '',
  double? rating,
  int? nRatings,
  int? nViews,
  String source = 'PDMX',
  String sourceUrl = '',
  int? level = 30,
}) => Work(
  id: id,
  hash: 'h$id',
  song: song,
  title: title,
  composer: composer,
  artist: artist,
  genres: genres,
  rating: rating,
  nRatings: nRatings,
  nViews: nViews,
  isDedup: true,
  license: 'publicdomain',
  source: source,
  sourceUrl: sourceUrl,
  attribution: '',
  level: level,
  levelWhy: '',
  mxl: null,
  mid: null,
);

Widget _linha(Work w) => Scaffold(
  body: LinhaObra(
    obra: w,
    mostrarCompositor: true,
    baixada: false,
    selecionando: false,
    selecionada: false,
    aoAbrir: () {},
    aoSegurar: () {},
    aoBaixar: () {},
  ),
);

Map<String, dynamic> _arb(String idioma) =>
    jsonDecode(File('lib/l10n/app_$idioma.arb').readAsStringSync())
        as Map<String, dynamic>;

/// Fila de downloads num banco temporário: [linhas] = (obraId, tipo, nome,
/// situação).
Future<FilaDownload> _fila(
  Directory dir,
  List<(int, String, String, String)> linhas,
) async {
  final banco = p.join(dir.path, 'downloads.db');
  final destino = p.join(dir.path, 'baixados');
  final fila = await FilaDownload.abrir(
    caminhoBanco: banco,
    dirDestino: destino,
  );
  final db = await openDatabase(banco);
  for (final (obra, tipo, nome, situacao) in linhas) {
    if (situacao == 'ok') {
      File(p.join(destino, nome))
        ..createSync(recursive: true)
        ..writeAsStringSync('x');
    }
    await db.insert('fila', {
      'obra_id': obra,
      'tipo': tipo,
      'nome': nome,
      'url': 'https://exemplo.invalid/$nome',
      'inicio': 0,
      'tamanho': 1,
      'crc': 0,
      'situacao': situacao,
      'tentativas': situacao == 'erro' ? 3 : 0,
      'erro': situacao == 'erro' ? 'HTTP 503' : null,
    });
  }
  return fila;
}

void main() {
  late Catalog cat;
  final libVerovio = Platform.environment['VEROVIO_LIBRARY_PATH'] ?? '';

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    cat = await Catalog.open(File(_fixture).absolute.path);
    pt = await AppLocalizations.delegate.load(const Locale('pt'));
  });

  tearDownAll(() async => cat.close());

  Future<Work> obraDoCatalogo(WidgetTester t, int id) async {
    final todas = await t.runAsync(() => cat.worksByLevel(1, 100));
    return todas!.firstWhere((w) => w.id == id);
  }

  Future<EstadoApp> estadoPronto(WidgetTester t) async {
    final dir = await t.runAsync(() => Directory.systemTemp.createTemp('r_'));
    final fila = await t.runAsync(() => _fila(dir!, const []));
    final estado = EstadoApp(abrirFila: () async => fila!)
      ..catalogo = cat
      ..fase = FaseCatalogo.pronto;
    addTearDown(() => estado.catalogo = null);
    return estado;
  }

  // ---------------------------------------------------------------- R01
  group('R01 partitura no estilo do zywny', () {
    // O Verovio extrai as fontes para o diretório de suporte do app.
    setUpAll(() {
      final suporte = Directory.systemTemp.createTempSync('r01_');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => suporte.path,
          );
    });

    // Grava uma vez, fora do relógio simulado. O respiro longo impede a
    // regravação quando a tela mede a caixa de verdade: dentro do testWidgets
    // ela não terminaria. O layout não depende do tamanho exato da página.
    Future<VisualizadorCubit> gravada(WidgetTester t, Size tela) async {
      final c = VisualizadorCubit(
        caminho: File(_mxl).absolute.path,
        respiro: const Duration(hours: 1),
        abrirSom: () async => null,
      );
      addTearDown(c.close);
      await t.runAsync(() async {
        c.caixa(tela);
        await c.gravar();
      });
      expect(c.state.situacao, SituacaoVisualizador.pronta);
      expect(c.state.paginas, greaterThan(1));
      return c;
    }

    for (final (nome, tela) in [('em pé', _emPe), ('deitado', _deitado)]) {
      testWidgets(
        'R01 $nome: sem AppBar, cantos do zywny e coluna de controles à direita',
        (t) async {
          final c = await gravada(t, tela);
          await _pump(
            t,
            TelaPartitura(
              caminho: File(_mxl).absolute.path,
              titulo: 'Minueto em Sol',
              cubit: c,
            ),
            tela: tela,
          );
          await _io(t);
          expect(find.byType(AppBar), findsNothing);
          expect(find.byType(PagePager), findsOneWidget);
          final coluna = find.byKey(const Key('coluna-controles'));
          expect(coluna, findsOneWidget);
          expect(
            find.descendant(
              of: coluna,
              matching: find.byIcon(Icons.play_arrow),
            ),
            findsOneWidget,
          );
          expect(find.byIcon(Icons.close), findsOneWidget);
          expect(find.text('Minueto em Sol'), findsOneWidget);
          final partitura = t.getRect(find.byType(PagePager));
          expect(
            t.getRect(coluna).left,
            greaterThanOrEqualTo(partitura.right - 1),
          );
          expect(t.takeException(), isNull);
          // Fecha aqui: o respiro (timer) da caixa medida pela tela some junto.
          await t.pumpWidget(const SizedBox());
          await t.runAsync(c.close);
        },
        skip: libVerovio.isEmpty,
      );
    }
  });

  // ---------------------------------------------------------------- R02
  group('R02 barra lateral deitado', () {
    testWidgets('R02 deitado: NavigationRail, sem NavigationBar', (t) async {
      final estado = await estadoPronto(t);
      await _pump(t, CascaPrincipal(estado: estado), tela: _deitado);
      await _io(t);
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(t.takeException(), isNull);
    });
    testWidgets('R02 em pé: NavigationBar, sem NavigationRail', (t) async {
      final estado = await estadoPronto(t);
      await _pump(t, CascaPrincipal(estado: estado));
      await _io(t);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    });
  });

  // ---------------------------------------------------------------- R03
  group('R03 ficha com as ações no topo', () {
    for (final (nome, tela) in [('em pé', _emPe), ('deitado', _deitado)]) {
      testWidgets('R03 $nome: Baixar MXL visível sem rolar', (t) async {
        final w = await obraDoCatalogo(t, 7);
        await _pump(
          t,
          TelaDetalhe(estado: EstadoApp(), obra: w),
          tela: tela,
        );
        expect(_naTela(t, find.text(pt.detBaixarMxl), tela), isTrue);
        expect(_naTela(t, find.text(pt.verPartitura), tela), isTrue);
        expect(t.takeException(), isNull);
      });
    }
    testWidgets('R03 a explicação do nível sai da ficha e vira um ⓘ', (
      t,
    ) async {
      final w = await obraDoCatalogo(t, 7);
      await _pump(t, TelaDetalhe(estado: EstadoApp(), obra: w));
      expect(find.text(pt.niveisExplica), findsNothing);
      expect(find.byTooltip(pt.sobreNivelTitulo), findsOneWidget);
      await t.tap(find.byTooltip(pt.sobreNivelTitulo));
      await t.pumpAndSettle();
      expect(find.text(pt.niveisExplica), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------- R05
  group('R05 avaliação em vez de nota', () {
    test('R05 nenhum texto em pt usa "nota" no sentido de avaliação', () {
      final arb = _arb('pt');
      for (final chave in [
        'filtrosEstrelas',
        'filtrosEstrelasQualquer',
        'filtrosEstrelasDica',
        'ordemNota',
        'detNota',
      ]) {
        final v = arb[chave] as String;
        expect(
          RegExp(r'\bnota\b', caseSensitive: false).hasMatch(v),
          isFalse,
          reason: '$chave: $v',
        );
        expect(v.toLowerCase(), contains('avalia'), reason: chave);
      }
    });
    testWidgets('R05 linha: sem estrela quando não há avaliações', (t) async {
      await _pump(t, _linha(_obra(rating: 0.0, nRatings: 0)));
      expect(find.byIcon(Icons.star), findsNothing);
      expect(find.textContaining('0.0'), findsNothing);
    });
    testWidgets('R05 linha: estrela como ícone quando há avaliações', (
      t,
    ) async {
      await _pump(t, _linha(_obra(rating: 4.8, nRatings: 12)));
      expect(find.byIcon(Icons.star), findsOneWidget);
      expect(find.textContaining('4.8', findRichText: true), findsOneWidget);
      expect(find.textContaining('★', findRichText: true), findsNothing);
    });
    testWidgets(
      'R05 ficha: sem a linha de avaliação quando não há avaliações',
      (t) async {
        await _pump(
          t,
          TelaDetalhe(
            estado: EstadoApp(),
            obra: _obra(rating: 0.0, nRatings: 0),
          ),
        );
        expect(
          find.textContaining('${pt.detNota}:', findRichText: true),
          findsNothing,
        );
      },
    );
  });

  // ---------------------------------------------------------------- R06
  testWidgets('R06 erro de rede da abertura em linguagem simples', (t) async {
    final estado = EstadoApp()
      ..fase = FaseCatalogo.erro
      ..erro = 'SocketException: Failed host lookup: github.com';
    await _pump(t, TelaInicial(estado: estado));
    expect(find.textContaining('SocketException'), findsNothing);
    expect(find.text(pt.inicioErroTitulo), findsOneWidget);
    expect(find.text(pt.inicioSemRede), findsOneWidget);
    expect(find.text(pt.inicioTitulo), findsNothing);
    expect(find.text(pt.tentarDeNovo), findsOneWidget);
  });

  // ---------------------------------------------------------------- R07
  group('R07 baixados', () {
    Future<void> montar(WidgetTester t) async {
      final dir = await t.runAsync(
        () => Directory.systemTemp.createTemp('r07_'),
      );
      final fila = await t.runAsync(
        () => _fila(dir!, const [
          (1, 'mxl', 'In May.mxl', 'ok'),
          (1, 'mid', 'In May.mid', 'ok'),
          (2, 'mxl', 'Gavota.mxl', 'erro'),
          (3, 'mid', 'Valsa.mid', 'aguardando'),
        ]),
      );
      await _pump(t, Scaffold(body: TelaBaixados(fila: fila!, embutida: true)));
      await _ate(t, find.textContaining('In May'));
    }

    testWidgets('R07 uma linha por obra, com os formatos dentro', (t) async {
      await montar(t);
      expect(find.text('In May'), findsOneWidget);
      expect(find.text(pt.formatoMxl), findsWidgets);
      expect(find.text(pt.formatoMidi), findsWidgets);
    });
    testWidgets('R07 seções e tentar de novo na linha do erro', (t) async {
      await montar(t);
      expect(find.text(pt.baixadosSecaoSalvos), findsOneWidget);
      expect(find.text(pt.baixadosSecaoErro), findsOneWidget);
      expect(find.text(pt.baixadosSecaoFila), findsOneWidget);
      expect(find.widgetWithText(TextButton, pt.tentarDeNovo), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsNothing);
      expect(find.byType(RefreshIndicator), findsOneWidget);
    });
    testWidgets('R07 caixas de marcar só depois do toque longo', (t) async {
      await montar(t);
      expect(find.byType(Checkbox), findsNothing);
      await t.longPress(find.text('In May'));
      await t.pump();
      expect(find.byType(Checkbox), findsWidgets);
    });
  });

  // ---------------------------------------------------------------- R08
  group('R08 linhas das listas', () {
    testWidgets('R08 selo do nível com a cor da fase', (t) async {
      await _pump(t, _linha(_obra(level: 5)));
      final facil =
          (t.widget<Container>(find.byKey(const Key('selo-nivel'))).decoration!
                  as BoxDecoration)
              .color;
      await _pump(t, _linha(_obra(level: 95)));
      final dificil =
          (t.widget<Container>(find.byKey(const Key('selo-nivel'))).decoration!
                  as BoxDecoration)
              .color;
      expect(facil, isNot(equals(dificil)));
    });
    testWidgets('R08 sem nome de arquivo no subtítulo', (t) async {
      await _pump(
        t,
        _linha(
          _obra(song: 'Minuet', title: 'Bach_2nd_Menuet_for_A_M_Bach-easy'),
        ),
      );
      expect(find.textContaining('Bach_2nd', findRichText: true), findsNothing);
      expect(
        find.textContaining('J. S. Bach', findRichText: true),
        findsOneWidget,
      );
    });
  });

  // ---------------------------------------------------------------- R09
  testWidgets('R09 a lista não fica carregando à espera dos baixados', (
    t,
  ) async {
    final nunca = Completer<FilaDownload>();
    final estado = EstadoApp(abrirFila: () => nunca.future);
    await _pump(
      t,
      Scaffold(
        body: ListaObras(
          estado: estado,
          carregarPagina: (o) async =>
              o == 0 ? [_obra(song: 'Única')] : const [],
          mostrarCompositor: true,
        ),
      ),
    );
    await _io(t);
    expect(find.text('Única'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  // ---------------------------------------------------------------- R10
  testWidgets('R10 filtros deitado: ordem e Pronto sem rolar', (t) async {
    final estado = EstadoApp();
    await _pump(
      t,
      Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => mostrarFiltros(ctx, estado),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
      tela: _deitado,
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(_naTela(t, find.text(pt.filtrosOrdem), _deitado), isTrue);
    expect(_naTela(t, find.text(pt.filtrosOrigem), _deitado), isTrue);
    expect(_naTela(t, find.text(pt.filtrosPronto), _deitado), isTrue);
    expect(t.takeException(), isNull);
  });

  // ---------------------------------------------------------------- R11
  testWidgets('R11 chips do filtro ativo, que se desfazem com um toque', (
    t,
  ) async {
    final estado = await estadoPronto(t);
    estado.definirFiltro(
      const FiltroObras(origem: kOrigemMutopia, nivelMin: 20, nivelMax: 40),
    );
    await _pump(t, CascaPrincipal(estado: estado));
    await _io(t);
    final chips = find.byKey(const Key('chips-filtro'));
    expect(chips, findsOneWidget);
    final mutopia = find.widgetWithText(InputChip, pt.filtrosOrigemMutopia);
    expect(mutopia, findsOneWidget);
    expect(
      find.widgetWithText(InputChip, pt.chipNivel(20, 40)),
      findsOneWidget,
    );
    t.widget<InputChip>(mutopia).onDeleted!();
    await t.pump();
    expect(estado.filtro.origem, isNull);
    expect(estado.filtro.nivelMin, 20);
  });

  // ---------------------------------------------------------------- R12
  group('R12 ficha sem campos vazios', () {
    testWidgets('R12 campos vazios somem', (t) async {
      await _pump(
        t,
        TelaDetalhe(
          estado: EstadoApp(),
          obra: _obra(source: kOrigemMutopia),
        ),
      );
      expect(
        find.textContaining('${pt.detArtista}:', findRichText: true),
        findsNothing,
      );
      expect(
        find.textContaining('${pt.detGenero}:', findRichText: true),
        findsNothing,
      );
      expect(
        find.textContaining('${pt.detVisualizacoes}:', findRichText: true),
        findsNothing,
      );
    });
    testWidgets('R12 página da peça vira botão', (t) async {
      const url =
          'https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=2155';
      await _pump(
        t,
        TelaDetalhe(
          estado: EstadoApp(),
          obra: _obra(source: kOrigemMutopia, sourceUrl: url),
        ),
      );
      expect(find.textContaining(url, findRichText: true), findsNothing);
      expect(find.text(pt.detAbrirPagina), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------- R13
  testWidgets('R13 busca vazia com sugestões que preenchem a busca', (t) async {
    final estado = await estadoPronto(t);
    await _pump(t, Scaffold(body: AbaBuscar(estado: estado)));
    expect(find.byType(ActionChip).evaluate().length, greaterThanOrEqualTo(4));
    await t.tap(find.widgetWithText(ActionChip, 'Bach'));
    await t.pump();
    expect(find.widgetWithText(TextField, 'Bach'), findsOneWidget);
    await _ate(t, find.textContaining('Air on the G String'));
    expect(find.textContaining('Air on the G String'), findsOneWidget);
  });

  // ---------------------------------------------------------------- R14
  group('R14 níveis', () {
    testWidgets('R14 explicação recolhida', (t) async {
      final estado = await estadoPronto(t);
      await _pump(t, CascaPrincipal(estado: estado));
      await _io(t);
      await t.tap(find.text(pt.navLevels).last);
      await _ate(t, find.text(pt.fase(1)));
      expect(find.byType(ExpansionTile), findsOneWidget);
      expect(find.text(pt.niveisExplica), findsNothing);
    });
    testWidgets('R14 deitado: as cinco fases à vista', (t) async {
      final estado = await estadoPronto(t);
      await _pump(t, CascaPrincipal(estado: estado), tela: _deitado);
      await _io(t);
      await t.tap(find.text(pt.navLevels).last);
      await _ate(t, find.text(pt.fase(5)));
      expect(_naTela(t, find.text(pt.fase(1)), _deitado), isTrue);
      expect(_naTela(t, find.text(pt.fase(5)), _deitado), isTrue);
      expect(t.takeException(), isNull);
    });
  });

  // ---------------------------------------------------------------- R15
  group('R15 ajustes', () {
    testWidgets('R15 escolher o tema escuro', (t) async {
      SharedPreferences.setMockInitialValues({});
      await t.runAsync(TemaApp.instancia.carregar);
      await _pump(t, const TelaAjustes());
      await _io(t);
      expect(find.byType(SegmentedButton<ThemeMode>), findsOneWidget);
      await t.tap(find.text(pt.ajustesTemaEscuro));
      await _io(t);
      expect(TemaApp.instancia.value, ThemeMode.dark);
      final prefs = await t.runAsync(SharedPreferences.getInstance);
      expect(prefs!.getString(TemaApp.chave), 'escuro');
    });
    testWidgets('R15 "Usar o padrão" só aparece fora do padrão', (t) async {
      SharedPreferences.setMockInitialValues({});
      await _pump(t, const TelaAjustes());
      await _io(t);
      expect(find.text(pt.ajustesUsarPadrao), findsNothing);
    });
    test('R15 pasta chamada Partituras Livres', () {
      expect(_arb('pt')['ajustesPastaPadrao'], contains('Partituras Livres'));
      expect(_arb('en')['ajustesPastaPadrao'], contains('Partituras Livres'));
      final kt = File(
        'android/app/src/main/kotlin/io/github/mkanada/partituraslivres/MainActivity.kt',
      ).readAsStringSync();
      expect(kt, contains('"Partituras Livres"'));
      expect(kt, isNot(contains('"Partituras PDMX"')));
    });
  });

  // ---------------------------------------------------------------- R16
  testWidgets('R16 sobre: nome do app sozinho e link do código', (t) async {
    final estado = await estadoPronto(t);
    await _pump(t, TelaSobre(estado: estado));
    await _io(t);
    expect(find.text(pt.appTitle), findsOneWidget);
    expect(find.byIcon(Icons.open_in_new), findsWidgets);
  });

  // ---------------------------------------------------------------- R17
  testWidgets('R17 ajustes e sobre num menu ⋮', (t) async {
    final estado = await estadoPronto(t);
    await _pump(t, CascaPrincipal(estado: estado));
    await _io(t);
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
    expect(find.byIcon(Icons.info_outline), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsOneWidget);
    await t.tap(find.byIcon(Icons.more_vert));
    await t.pumpAndSettle();
    expect(find.text(pt.ajustesTitulo), findsOneWidget);
    expect(find.text(pt.sobreTitulo), findsOneWidget);
  });

  // ---------------------------------------------------------------- R18
  test('R18 gerador de telas limpa só o que vai gerar', () {
    expect(
      pastaDasTelas('/x', 'pt', 'escuro', 'vertical'),
      '/x/pt/escuro/vertical',
    );
    expect(pastasALimpar('/x', ['pt'], ['claro', 'escuro']), [
      '/x/pt/claro',
      '/x/pt/escuro',
    ]);
    expect(temasDasTelas(null), ['claro', 'escuro']);
    expect(temasDasTelas('escuro'), ['escuro']);
  });
}
