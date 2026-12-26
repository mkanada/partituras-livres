// Gera as capturas de todas as telas do app, para celular em pé e deitado, em
// português e em inglês, nos temas claro e escuro. Não faz parte de `flutter test` (fica fora de `test/`);
// rode com `just telas` (ou `flutter test screenshots/gerar_telas_test.dart`).
//
// Variáveis de ambiente:
//   TELAS_SAIDA   pasta de saída (padrão: ../dist/telas)
//   TELAS_INDICE  index.sqlite do catálogo (padrão: ../dist/index.sqlite, se
//                 existir; senão o índice de teste, com 12 obras inventadas)
//   TELAS_IDIOMAS "pt,en" (padrão), "pt" ou "en"
//   TELAS_TEMAS   "claro,escuro" (padrão), "claro" ou "escuro"
//   VEROVIO_LIBRARY_PATH  libverovio.so do Linux; sem ela, a tela da partitura
//                 fica de fora (as outras não precisam)
//
// Cada captura é a tela inteira, em 360×800 dp (em pé) ou 800×360 dp (deitado),
// a 3 pixels por dp: 1080×2400 e 2400×1080. As fontes (Roboto e os ícones do
// Material) vêm do próprio SDK do Flutter, para o texto não sair como
// retângulos, como sai em teste.
//
// A saída fica em <saida>/<idioma>/<tema>/<vertical|horizontal>/NN-nome.png.
// Cada rodada apaga só as pastas dos idiomas e temas que vai gerar
// (telas_pastas.dart): `just telas pt` não mexe nas capturas em inglês.

// Este arquivo é um teste, mas mora fora de `test/` (para o `flutter test` comum
// não o rodar); o analisador não o reconhece como teste.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/download/queue.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/ui/casca.dart';
import 'package:partituras_livres/ui/estado_app.dart';
import 'package:partituras_livres/ui/linha_obra.dart';
import 'package:partituras_livres/ui/tela_detalhe.dart';
import 'package:partituras_livres/viewer/tela_partitura.dart';
import 'package:partituras_livres/viewer/visualizador_cubit.dart';
import 'package:partituras_livres/viewer/visualizador_estado.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'telas_pastas.dart';

const _pixelsPorDp = 3.0;
const _emPe = Size(360, 800);
const _deitado = Size(800, 360);

/// Índice usado quando não há `TELAS_INDICE` nem `../dist/index.sqlite`.
const _indiceDeTeste = 'test/fixtures/indice_teste.sqlite';
const _mxlDeTeste = 'test/fixtures/minueto_petzold.mxl';

final _chave = GlobalKey();

String _env(String nome, String padrao) {
  final v = Platform.environment[nome];
  return v == null || v.isEmpty ? padrao : v;
}

/// Raiz do SDK do Flutter (o `flutter test` a põe em `FLUTTER_ROOT`).
String _raizFlutter() {
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) return env;
  final flutter = Process.runSync('which', [
    'flutter',
  ]).stdout.toString().trim();
  return File(flutter)
      .resolveSymbolicLinksSync()
      .replaceAll(RegExp(r'/bin/flutter$'), '');
}

/// Registra Roboto e os ícones do Material, que o teste não carrega sozinho.
Future<void> _carregarFontes() async {
  final pasta = p.join(
    _raizFlutter(),
    'bin',
    'cache',
    'artifacts',
    'material_fonts',
  );
  Future<ByteData> bytes(String nome) async =>
      ByteData.sublistView(await File(p.join(pasta, nome)).readAsBytes());

  final roboto = FontLoader('Roboto');
  for (final f in [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Light.ttf',
    'Roboto-Italic.ttf',
  ]) {
    roboto.addFont(bytes(f));
  }
  await roboto.load();
  final icones = FontLoader('MaterialIcons')
    ..addFont(bytes('MaterialIcons-Regular.otf'));
  await icones.load();
}

/// O mesmo tema do app (`main.dart`), claro ou escuro.
ThemeData _tema(Brightness brilho) => ThemeData(
  colorSchemeSeed: Colors.indigo,
  brightness: brilho,
  useMaterial3: true,
  fontFamily: 'Roboto',
);

Widget _app(Locale locale, Brightness brilho, Widget casa) => RepaintBoundary(
  key: _chave,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('pt')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: _tema(brilho),
    home: casa,
  ),
);

/// Espera o I/O de verdade (banco, isolate do Verovio) responder.
Future<void> _espera(WidgetTester t, {int ms = 250}) async {
  await t.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
  await t.pump(const Duration(milliseconds: 50));
}

/// Espera até [achar] aparecer (até [segundos]); falha se não aparecer.
Future<void> _esperaAte(
  WidgetTester t,
  Finder achar, {
  int segundos = 60,
  required String o,
}) async {
  final limite = DateTime.now().add(Duration(seconds: segundos));
  while (achar.evaluate().isEmpty) {
    if (DateTime.now().isAfter(limite)) {
      final textos = [
        for (final w in find.byType(Text).evaluate().map((e) => e.widget))
          if (w is Text && (w.data ?? '').isNotEmpty) w.data,
      ];
      fail(
        'não apareceu a tempo: $o. '
        'Na tela: $textos',
      );
    }
    await _espera(t, ms: 100);
  }
}

/// Anima o que estiver animando (rolagem, folha subindo) sem esperar o fim de
/// animações infinitas, como a barra de progresso.
Future<void> _assentar(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 80));
  }
}

class _Fotos {
  _Fotos(this.pasta);

  final Directory pasta;
  int _n = 0;
  final List<String> feitas = [];

  Future<void> tirar(WidgetTester t, String nome) async {
    await _assentar(t);
    _n++;
    final arq = File(
      p.join(pasta.path, '${_n.toString().padLeft(2, '0')}-$nome.png'),
    );
    await t.runAsync(() async {
      final caixa =
          _chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final ui.Image img = await caixa.toImage(pixelRatio: _pixelsPorDp);
      final dados = await img.toByteData(format: ui.ImageByteFormat.png);
      await arq.create(recursive: true);
      await arq.writeAsBytes(dados!.buffer.asUint8List());
    });
    feitas.add(arq.path);
  }
}

void _tela(WidgetTester t, Size dp) {
  t.view.physicalSize = dp * _pixelsPorDp;
  t.view.devicePixelRatio = _pixelsPorDp;
}

NavigatorState _navegador(WidgetTester t) =>
    t.state<NavigatorState>(find.byType(Navigator).first);

/// Fila de downloads de mentira, mas de verdade por dentro: um banco SQLite
/// num diretório temporário, com arquivos baixados, um com erro e um na fila.
Future<FilaDownload> _filaDeExemplo(Directory dir, List<Work> obras) async {
  final destino = p.join(dir.path, 'baixados');
  final fila = await FilaDownload.abrir(
    caminhoBanco: p.join(dir.path, 'downloads.db'),
    dirDestino: destino,
  );
  // Mesmo banco (o sqflite reaproveita a conexão): grava as linhas direto.
  final db = await openDatabase(p.join(dir.path, 'downloads.db'));
  final mxl = File(_mxlDeTeste).readAsBytesSync();
  var n = 0;
  for (final o in obras.take(5)) {
    final nome = '${o.song.replaceAll(RegExp(r'[^\w ]'), '')}.mxl';
    final situacao = switch (n) {
      2 => 'erro',
      3 => 'aguardando',
      _ => 'ok',
    };
    if (situacao == 'ok') {
      File(p.join(destino, nome))
        ..createSync(recursive: true)
        ..writeAsBytesSync(mxl);
    }
    await db.insert('fila', {
      'obra_id': o.id,
      'tipo': 'mxl',
      'nome': nome,
      'url': 'https://exemplo.invalid/$nome',
      'inicio': 0,
      'tamanho': 1,
      'crc': 0,
      'situacao': situacao,
      'tentativas': situacao == 'erro' ? 3 : 0,
      'erro': situacao == 'erro' ? 'HTTP 503' : null,
    });
    n++;
  }
  return fila;
}

void main() {
  final saida = Directory(_env('TELAS_SAIDA', p.join('..', 'dist', 'telas')))
      .absolute;
  final indiceReal = File(p.join('..', 'dist', 'index.sqlite'));
  final indice = File(
    _env(
      'TELAS_INDICE',
      indiceReal.existsSync() ? indiceReal.path : _indiceDeTeste,
    ),
  ).absolute;
  final idiomas = [
    for (final i in _env('TELAS_IDIOMAS', 'pt,en').split(','))
      if (i.trim().isNotEmpty) Locale(i.trim()),
  ];
  final temas = temasDasTelas(Platform.environment['TELAS_TEMAS']);
  final temVerovio = _env('VEROVIO_LIBRARY_PATH', '').isNotEmpty;

  late Catalog cat;
  late Directory temp;
  late List<Work> mutopia;
  late List<Work> pdmx;
  late List<Metodo> metodos;
  late List<Work> doMetodo;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _carregarFontes();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Partituras Livres',
      packageName: 'io.github.mkanada.partituraslivres',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    temp = Directory.systemTemp.createTempSync('telas');
    // O Verovio extrai as fontes de gravação para o diretório de suporte.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => temp.path,
        );
    cat = await Catalog.open(indice.path);
    mutopia = await cat.worksByLevel(1, 100, origin: kOrigemMutopia, limit: 40);
    pdmx = await cat.worksByLevel(1, 100, origin: kOrigemPdmx, limit: 40);
    metodos = await cat.methods();
    doMetodo = metodos.isEmpty
        ? const []
        : await cat.worksOfMethod(metodos.first.name, limit: 1);
    // Só as pastas desta rodada; as de outros idiomas e temas ficam.
    for (final pasta in pastasALimpar(saida.path, [
      for (final l in idiomas) l.languageCode,
    ], temas)) {
      final d = Directory(pasta);
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
    saida.createSync(recursive: true);
  });

  tearDownAll(() async {
    await cat.close();
    temp.deleteSync(recursive: true);
  });

  for (final locale in idiomas) {
    for (final tema in temas) {
      final brilho = tema == 'escuro' ? Brightness.dark : Brightness.light;
      for (final (orientacao, dp) in [
        ('vertical', _emPe),
        ('horizontal', _deitado),
      ]) {
        testWidgets('${locale.languageCode} · $tema · $orientacao', (t) async {
          addTearDown(t.view.reset);
          _tela(t, dp);
          final fotos = _Fotos(
            Directory(
              pastaDasTelas(saida.path, locale.languageCode, tema, orientacao),
            ),
          );
          final l = lookupAppLocalizations(locale);

          // --- Abertura: baixando o catálogo, e o erro com "tentar de novo".
          final abertura = EstadoApp()
            ..fase = FaseCatalogo.baixando
            ..recebido = 18 * 1024 * 1024
            ..total = 41 * 1024 * 1024;
          await t.pumpWidget(
            _app(locale, brilho, CascaPrincipal(estado: abertura)),
          );
          await fotos.tirar(t, 'abertura-baixando');

          abertura
            ..fase = FaseCatalogo.erro
            ..erro = 'SocketException: Failed host lookup';
          // ignore: invalid_use_of_protected_member
          abertura.notifyListeners();
          await t.pump();
          await fotos.tirar(t, 'abertura-erro');

          // --- Catálogo pronto: as cinco abas.
          // Uma pasta por teste: a fila é um banco, e cada rodada recomeça vazia.
          final pastaFila = Directory(
            p.join(temp.path, 'fila-${locale.languageCode}-$tema-$orientacao'),
          )..createSync(recursive: true);
          final estado = EstadoApp(
            abrirFila: () =>
                _filaDeExemplo(pastaFila, [...mutopia.take(2), ...pdmx]),
          );
          final meta = await t.runAsync(cat.meta);
          estado
            ..catalogo = cat
            ..fase = FaseCatalogo.pronto
            ..versaoDados = meta!['dataset_version']
            ..obras = int.tryParse(meta['works'] ?? '') ?? 0
            ..compositores = int.tryParse(meta['composers'] ?? '') ?? 0;
          await t.pumpWidget(
            _app(locale, brilho, CascaPrincipal(estado: estado)),
          );
          await _esperaAte(
            t,
            find.byType(ListTile),
            o: 'lista de compositores',
          );
          await fotos.tirar(t, 'compositores');

          // Em pé as abas ficam na barra de baixo; deitado, na lateral.
          Future<void> aba(String rotulo) async {
            await t.tap(
              find.descendant(
                of: find.byWidgetPredicate(
                  (w) => w is NavigationBar || w is NavigationRail,
                ),
                matching: find.text(rotulo),
              ),
            );
            await _espera(t);
          }

          await aba(l.navLevels);
          await _esperaAte(t, find.byType(Card), o: 'cartões de nível');
          await fotos.tirar(t, 'niveis');

          await aba(l.navMethods);
          await _esperaAte(
            t,
            metodos.isEmpty ? find.text(l.metodosVazio) : find.byType(Card),
            o: 'aba de métodos',
          );
          await fotos.tirar(t, 'metodos');
          if (metodos.isNotEmpty) {
            await t.tap(find.byType(Card).first);
            await _esperaAte(t, find.byType(LinhaObra), o: 'peças do método');
            // O botão do método carrega depois das linhas.
            await _esperaAte(
              t,
              find.byWidgetPredicate((w) => w is OutlinedButton),
              o: 'botão do método',
            );
            await fotos.tirar(t, 'metodo');
            await t.runAsync(() async => _navegador(t).pop());
            await _espera(t);
            await _assentar(t); // a volta ainda anima, e a aba não pega o toque
          }

          await aba(l.navSearch);
          await fotos.tirar(t, 'buscar-vazia');
          await t.enterText(find.byType(TextField), 'bach');
          await _esperaAte(t, find.byType(LinhaObra), o: 'resultados da busca');
          await fotos.tirar(t, 'buscar-resultados');

          await aba(l.navDownloads);
          await _esperaAte(t, find.byType(ListTile), o: 'lista de baixados');
          await fotos.tirar(t, 'baixados');

          // --- Folha de filtros (na aba de obras), com origem e nível.
          await aba(l.navComposersAba);
          await t.tap(find.byTooltip(l.filtrosTitulo));
          await _espera(t);
          await fotos.tirar(t, 'filtros');
          // Em tela baixa (deitado) a folha rola: mostra também o fim dela.
          final rolagem = find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          );
          if (t.state<ScrollableState>(rolagem.first).position.maxScrollExtent >
              0) {
            await t.drag(rolagem.first, const Offset(0, -3000));
            await fotos.tirar(t, 'filtros-fim');
          }
          // Com a origem Mutopia, a lista mostra o filtro ativo num chip.
          await t.tap(find.widgetWithText(ChoiceChip, l.filtrosOrigemMutopia));
          await t.pump();
          await t.tap(find.text(l.filtrosPronto));
          await _espera(t);
          await _esperaAte(t, find.byType(InputChip), o: 'chip do filtro');
          await fotos.tirar(t, 'compositores-filtrados');

          // --- Obras de um compositor e a ficha de uma obra.
          await t.tap(find.byType(ListTile).first);
          await _esperaAte(t, find.byType(LinhaObra), o: 'obras do compositor');
          await fotos.tirar(t, 'obras-do-compositor');

          final nav = _navegador(t);
          Future<void> ficha(Work w, String nome) async {
            nav.push(
              MaterialPageRoute<void>(
                builder: (_) => TelaDetalhe(estado: estado, obra: w),
              ),
            );
            await t.pump(); // monta a ficha, que então lê a fila de downloads
            await _espera(t);
            await fotos.tirar(t, nome);
            await t.runAsync(() async => nav.pop());
            await _espera(t);
          }

          if (pdmx.isNotEmpty) await ficha(pdmx.first, 'ficha-pdmx');
          if (mutopia.isNotEmpty) await ficha(mutopia.first, 'ficha-mutopia');
          if (doMetodo.isNotEmpty) await ficha(doMetodo.first, 'ficha-metodo');
          // A sonatina de Clementi tem duas semelhantes (D29).
          final sonatina = pdmx.isEmpty
              ? const <Work>[]
              : (await t.runAsync(() => cat.worksByIds([2335])))!;
          if (sonatina.isNotEmpty) {
            await ficha(sonatina.first, 'ficha-semelhantes');
          }
          nav.pop(); // volta das obras do compositor
          await _espera(t);

          // --- Ajustes e Sobre, pelo menu ⋮ da barra.
          Future<void> menu(String opcao) async {
            await t.tap(find.byIcon(Icons.more_vert));
            await _assentar(t);
            await t.tap(find.text(opcao).last);
            await _espera(t, ms: 400);
          }

          await menu(l.ajustesTitulo);
          await fotos.tirar(t, 'ajustes');
          nav.pop();
          await _espera(t);

          await menu(l.sobreTitulo);
          await fotos.tirar(t, 'sobre');
          nav.pop();
          await _espera(t);

          // --- A partitura (precisa do Verovio do Linux). O Verovio roda num
          // isolate e não anda no relógio simulado do testWidgets: o Cubit grava
          // a partitura aqui, no relógio de verdade, e a tela só a mostra.
          if (temVerovio) {
            final visualizador = VisualizadorCubit(
              caminho: File(_mxlDeTeste).absolute.path,
              respiro: Duration.zero,
              abrirSom: () async => null,
            );
            addTearDown(visualizador.close);
            await t.runAsync(() async {
              // A caixa que a tela vai medir: sem a coluna de controles e sem a
              // faixa do topo. Igual à medida, a tela não pede outra gravação.
              visualizador.caixa(
                Size(
                      dp.width - larguraColunaControles,
                      dp.height - alturaFaixaPartitura,
                    ) *
                    _pixelsPorDp,
              );
              final limite = DateTime.now().add(const Duration(seconds: 90));
              while (visualizador.state.situacao ==
                  SituacaoVisualizador.carregando) {
                if (DateTime.now().isAfter(limite)) {
                  fail('a partitura não gravou');
                }
                await Future<void>.delayed(const Duration(milliseconds: 50));
              }
            });
            expect(visualizador.state.situacao, SituacaoVisualizador.pronta);
            nav.push(
              MaterialPageRoute<void>(
                builder: (_) => TelaPartitura(
                  caminho: File(_mxlDeTeste).absolute.path,
                  titulo: 'Minueto em Sol',
                  cubit: visualizador,
                ),
              ),
            );
            await _espera(t, ms: 400);
            await fotos.tirar(t, 'partitura');
            await t.tap(find.byKey(const Key('botao-andamento')));
            await _espera(t, ms: 400);
            visualizador.mudarAndamento(96);
            await _espera(t);
            await fotos.tirar(t, 'andamento');
            nav.pop();
            await _espera(t, ms: 400);
          }

          // Fecha tudo antes do teste acabar (timers do respiro e da gravação).
          await t.pumpWidget(const SizedBox.shrink());
          await t.pump(const Duration(seconds: 1));

          // ignore: avoid_print
          print('${fotos.feitas.length} telas em ${fotos.pasta.path}');
        }, timeout: const Timeout(Duration(minutes: 10)));
      }
    }
  }
}
