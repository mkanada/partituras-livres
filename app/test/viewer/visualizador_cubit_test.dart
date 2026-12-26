// Testes do passo 16b com a renderização de verdade (Verovio). Precisam do
// libverovio.so do Linux: rode com
//   VEROVIO_LIBRARY_PATH=<.../verovio/bindings/dart/libverovio.so> flutter test
// Sem a variável, o grupo é pulado (no celular a lib vem no APK).

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/andamento/andamento_mxl.dart';
import 'package:partituras_livres/andamento/andamentos_gravados.dart';
import 'package:partituras_livres/viewer/articulacao.dart';
import 'package:partituras_livres/viewer/visualizador_cubit.dart';
import 'package:partituras_livres/viewer/visualizador_estado.dart';
import 'package:path/path.dart' as p;
import 'package:score_bridge/score_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zywny_comum/leitura/course/ui/screen_awake.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_audio/silent_sound_engine.dart';
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_clock/zywny_clock.dart';

String _fixture(String nome) =>
    p.join(Directory.current.path, 'test', 'fixtures', nome);

/// Caixa de um celular em pé, em pixels.
const _caixaEmPe = Size(1080, 1920);

VisualizadorCubit _criar(
  String caminho, {
  Future<SoundEngine?> Function()? abrirSom,
  AppClock? relogio,
  bool tocarAoAbrir = false,
}) => VisualizadorCubit(
  caminho: caminho,
  abrirSom: abrirSom,
  relogio: relogio,
  tocarAoAbrir: tocarAoAbrir,
  // Sem respiro nos testes: a gravação sai logo após a caixa.
  respiro: Duration.zero,
);

/// Espera o [cond] valer (até 60 s): a gravação roda no isolate do Verovio.
Future<void> _ate(bool Function() cond) async {
  final limite = DateTime.now().add(const Duration(seconds: 60));
  while (!cond()) {
    if (DateTime.now().isAfter(limite)) {
      fail('a condição não valeu a tempo');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// Dá a caixa à tela e espera a gravação ficar pronta (ou falhar).
Future<void> _abrir(VisualizadorCubit cubit, Size caixa) async {
  cubit.caixa(caixa);
  await _ate(() => cubit.state.situacao != SituacaoVisualizador.carregando);
}

void main() {
  final libVerovio = Platform.environment['VEROVIO_LIBRARY_PATH'];

  group(
    'VisualizadorCubit (Verovio de verdade)',
    skip: libVerovio == null || libVerovio.isEmpty
        ? 'defina VEROVIO_LIBRARY_PATH com o libverovio.so do Linux'
        : null,
    () {
      late Directory suporte;

      setUpAll(() {
        TestWidgetsFlutterBinding.ensureInitialized();
        // O Verovio extrai as fontes para o diretório de suporte do app.
        suporte = Directory.systemTemp.createTempSync('visualizador_teste');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'),
              (_) async => suporte.path,
            );
      });

      tearDownAll(() => suporte.deleteSync(recursive: true));

      test('com a caixa, grava e fica pronta, com música', () async {
        final cubit = _criar(_fixture('minueto_petzold.mxl'));
        addTearDown(cubit.close);

        await _abrir(cubit, _caixaEmPe);

        expect(cubit.state.situacao, SituacaoVisualizador.pronta);
        expect(cubit.state.temMusica, isTrue);
        expect(cubit.documento, isNotNull);
        expect(cubit.documento!.pages, isNotEmpty);
        expect(cubit.state.versao, 1);
        expect(cubit.state.tocando, isFalse);
        // A haste de virada do player, para a tela desenhar a página varrendo.
        expect(cubit.cortina, isNotNull);
        expect(cubit.cortina!.state, isNull);
      });

      test(
        'tocarAoAbrir: começa a tocar quando a primeira gravação fica pronta',
        () async {
          final cubit = _criar(
            _fixture('minueto_petzold.mxl'),
            abrirSom: () async => null,
            tocarAoAbrir: true,
          );
          addTearDown(cubit.close);

          cubit.caixa(_caixaEmPe);
          await _ate(() => cubit.state.tocando);

          expect(cubit.state.situacao, SituacaoVisualizador.pronta);
          expect(cubit.state.tocando, isTrue);
        },
      );

      test('staccato encurta o som, nas duas passagens da repetição', () async {
        final cubit = _criar(_fixture('staccato.mxl'));
        addTearDown(cubit.close);
        await _abrir(cubit, _caixaEmPe);

        final doc = cubit.documento!;
        List<double> duracoes(VsbDocument d) => [
          for (final e in PerformanceTrack.fromDocument(d).events)
            (e.offMs - e.onMs).roundToDouble(),
        ];
        final antes = duracoes(doc);
        final depois = duracoes(comStaccatoNoSom(doc));
        // 120 por minuto: semínima de 500 ms. Dó com ponto, Ré sem nada, Mi com
        // cunha, Fá com ponto e tenuto; acorde com ponto; Sol ligado; Lá.
        const compassos = [250, 500, 125, 375, 250, 250, 1000, 500];
        expect(antes, [
          for (var i = 0; i < 2; i++) ...[
            500,
            500,
            500,
            500,
            500,
            500,
            1000,
            500,
          ],
        ]);
        expect(depois, [...compassos, ...compassos]);
      });

      test('sem staccato, o documento do som é o mesmo', () async {
        final cubit = _criar(_fixture('minueto_petzold.mxl'));
        addTearDown(cubit.close);
        await _abrir(cubit, _caixaEmPe);
        final doc = cubit.documento!;
        expect(comStaccatoNoSom(doc), same(doc));
      });

      test('MXL corrompido vira erro, sem travar', () async {
        final cubit = _criar(_fixture('corrompido.mxl'));
        addTearDown(cubit.close);

        await _abrir(cubit, _caixaEmPe);

        expect(cubit.state.situacao, SituacaoVisualizador.erro);
        expect(cubit.documento, isNull);
      });

      test('girar o aparelho regrava a partitura na caixa nova', () async {
        final cubit = _criar(_fixture('minueto_petzold.mxl'));
        addTearDown(cubit.close);
        await _abrir(cubit, _caixaEmPe);
        final emPe = cubit.documento;

        // Deitado: a caixa muda bem mais que 2%, então regrava.
        cubit.caixa(_caixaEmPe.flipped);
        await _ate(() => cubit.state.versao == 2);

        expect(cubit.documento, isNot(same(emPe)));
        expect(cubit.state.situacao, SituacaoVisualizador.pronta);
      });

      test('caixa que mudou menos de 2% não regrava', () async {
        final cubit = _criar(_fixture('minueto_petzold.mxl'));
        addTearDown(cubit.close);
        await _abrir(cubit, _caixaEmPe);

        cubit.caixa(const Size(1080, 1921));
        await Future<void>.delayed(const Duration(milliseconds: 300));

        expect(cubit.state.versao, 1);
      });

      test(
        'paginação: caixa baixa separa a música em várias páginas',
        () async {
          final cubit = _criar(_fixture('minueto_petzold.mxl'));
          addTearDown(cubit.close);
          await _abrir(cubit, const Size(600, 380));

          expect(cubit.state.paginas, greaterThan(1));
          expect(cubit.state.pagina, 0);

          // A ScoreView avisa a página que está na tela.
          cubit.paginaMudou(1);
          expect(cubit.state.pagina, 1);
        },
      );

      test('sem som no aparelho: a partitura toca mudo e pausa', () async {
        final cubit = _criar(
          _fixture('minueto_petzold.mxl'),
          abrirSom: () async => null,
        );
        addTearDown(cubit.close);
        await _abrir(cubit, _caixaEmPe);

        await cubit.alternarTocar();
        expect(cubit.state.tocando, isTrue);
        expect(cubit.state.semSom, isTrue);

        await cubit.alternarTocar();
        expect(cubit.state.tocando, isFalse);
      });

      test('a tela fica acesa só enquanto toca', () async {
        final telas = <bool>[];
        ScreenAwake.debugReset((acesa) async => telas.add(acesa));
        addTearDown(ScreenAwake.debugReset);
        final relogio = ManualClock(DateTime(2026, 12, 24));
        final cubit = _criar(
          _fixture('minueto_petzold.mxl'),
          abrirSom: () async => SilentSoundEngine(clock: relogio),
          relogio: relogio,
        );
        await _abrir(cubit, _caixaEmPe);
        expect(telas, isEmpty); // só ver a partitura não segura a tela

        await cubit.tocar();
        expect(telas, [true]);
        cubit.pausar();
        expect(telas, [true, false]);

        // No fim da música, que para sozinha.
        await cubit.tocar();
        expect(telas, [true, false, true]);
        relogio.advance(const Duration(hours: 1));
        // O player anda a cada quadro, e aqui não há tela para pedi-los.
        for (var ms = 0; ms <= 32; ms += 16) {
          WidgetsBinding.instance
            ..handleBeginFrame(Duration(milliseconds: ms))
            ..handleDrawFrame();
        }
        await _ate(() => !cubit.state.tocando);
        expect(telas, [true, false, true, false]);

        // Fechar a partitura tocando também solta.
        await cubit.tocar();
        await cubit.close();
        expect(telas, [true, false, true, false, true, false]);
        expect(ScreenAwake.holds, 0);
      });

      test('com motor de som: toca pelo relógio do áudio e pausa', () async {
        final relogio = ManualClock(DateTime(2026, 12, 18));
        final cubit = _criar(
          _fixture('minueto_petzold.mxl'),
          abrirSom: () async => SilentSoundEngine(clock: relogio),
          relogio: relogio,
        );
        addTearDown(cubit.close);
        await _abrir(cubit, _caixaEmPe);

        await cubit.tocar();
        expect(cubit.state.tocando, isTrue);
        expect(cubit.state.semSom, isFalse);

        cubit.pausar();
        expect(cubit.state.tocando, isFalse);
      });

      test('andamento: muda em batidas e volta ao original', () async {
        SharedPreferences.setMockInitialValues({});
        final relogio = ManualClock(DateTime(2026, 12, 26));
        final cubit = _criar(
          _fixture('minueto_petzold.mxl'),
          abrirSom: () async => SilentSoundEngine(clock: relogio),
          relogio: relogio,
        );
        addTearDown(cubit.close);
        await _abrir(cubit, _caixaEmPe);
        // Sem marca na partitura: 120 semínimas por minuto.
        expect(cubit.state.batida, Batida.seminima);
        expect(cubit.state.batidasPorMinuto, 120);
        expect(cubit.state.andamentoPorGravar, isFalse);

        await cubit.tocar();
        cubit.mudarAndamento(60);
        expect(cubit.state.velocidade, 0.5);
        expect(cubit.state.tocando, isTrue);
        expect(cubit.state.andamentoPorGravar, isTrue);

        cubit.mudarAndamento(5);
        expect(cubit.state.batidasPorMinuto, kBatidasMinimas);
        cubit.voltarAndamentoOriginal();
        expect(cubit.state.velocidade, 1);
      });

      test('andamento gravado volta ao reabrir e sobrevive ao giro', () async {
        SharedPreferences.setMockInitialValues({});
        final caminho = _fixture('minueto_petzold.mxl');
        final um = _criar(caminho);
        await _abrir(um, _caixaEmPe);
        um.mudarAndamento(90);
        expect(await um.gravarAndamento(), isTrue);
        expect(um.state.andamentoPorGravar, isFalse);
        await um.close();

        final outro = _criar(caminho);
        addTearDown(outro.close);
        await _abrir(outro, _caixaEmPe);
        expect(outro.state.batidasPorMinuto, 90);
        expect(outro.state.batidasOriginais, 120);
        outro.mudarAndamento(100);
        outro.caixa(_caixaEmPe.flipped);
        await _ate(() => outro.state.versao == 2);
        expect(outro.state.batidasPorMinuto, 100);

        // Gravar o original apaga a escolha.
        outro.voltarAndamentoOriginal();
        await outro.gravarAndamento();
        expect(await AndamentosGravados().ler(caminho), isNull);
      });

      test('o arquivo exportado toca no andamento gravado', () async {
        SharedPreferences.setMockInitialValues({});
        final caminho = _fixture('minueto_petzold.mxl');
        await AndamentosGravados().gravar(
          caminho,
          const AndamentoGravado(novo: 84, original: 120),
        );
        final copia = await arquivoParaExportar(caminho);
        expect(p.basename(copia), p.basename(caminho));
        expect(copia, isNot(caminho));

        SharedPreferences.setMockInitialValues({});
        final cubit = _criar(copia);
        addTearDown(cubit.close);
        await _abrir(cubit, _caixaEmPe);
        expect(cubit.state.andamentoOriginal, closeTo(84, 0.01));
      });
    },
  );

  test('estado: copyWith mantém o que não mudou', () {
    const inicial = VisualizadorEstado();
    final tocando = inicial.copyWith(
      situacao: SituacaoVisualizador.pronta,
      tocando: true,
    );
    expect(tocando.situacao, SituacaoVisualizador.pronta);
    expect(tocando.tocando, isTrue);
    expect(tocando.velocidade, 1.0);
    expect(tocando, isNot(equals(inicial)));
  });
}
