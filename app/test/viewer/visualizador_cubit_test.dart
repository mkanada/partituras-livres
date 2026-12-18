// Testes do passo 16b com a renderização de verdade (Verovio). Precisam do
// libverovio.so do Linux: rode com
//   VEROVIO_LIBRARY_PATH=<.../verovio/bindings/dart/libverovio.so> flutter test
// Sem a variável, o grupo é pulado (no celular a lib vem no APK).

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/viewer/visualizador_cubit.dart';
import 'package:partituras_livres/viewer/visualizador_estado.dart';
import 'package:path/path.dart' as p;
import 'package:zywny_audio/silent_sound_engine.dart';
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_clock/zywny_clock.dart';

String _fixture(String nome) =>
    p.join(Directory.current.path, 'test', 'fixtures', nome);

VisualizadorCubit _criar(
  String caminho, {
  Future<SoundEngine?> Function()? abrirSom,
  AppClock? relogio,
}) => VisualizadorCubit(
  caminho: caminho,
  larguraPagina: 900,
  alturaPagina: 1600,
  abrirSom: abrirSom,
  relogio: relogio,
);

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

      test('abre um MXL e deixa a partitura pronta, com música', () async {
        final cubit = _criar(_fixture('minueto_petzold.mxl'));
        addTearDown(cubit.close);

        await cubit.abrir();

        expect(cubit.state.situacao, SituacaoVisualizador.pronta);
        expect(cubit.state.temMusica, isTrue);
        expect(cubit.documento, isNotNull);
        expect(cubit.documento!.pages, isNotEmpty);
        expect(cubit.state.tocando, isFalse);
      });

      test('MXL corrompido vira erro, sem travar', () async {
        final cubit = _criar(_fixture('corrompido.mxl'));
        addTearDown(cubit.close);

        await cubit.abrir();

        expect(cubit.state.situacao, SituacaoVisualizador.erro);
        expect(cubit.documento, isNull);
      });

      test('sem som no aparelho: a partitura toca mudo e pausa', () async {
        final cubit = _criar(
          _fixture('minueto_petzold.mxl'),
          abrirSom: () async => null,
        );
        addTearDown(cubit.close);
        await cubit.abrir();

        await cubit.alternarTocar();
        expect(cubit.state.tocando, isTrue);
        expect(cubit.state.semSom, isTrue);

        await cubit.alternarTocar();
        expect(cubit.state.tocando, isFalse);
      });

      test('com motor de som: toca pelo relógio do áudio e pausa', () async {
        final relogio = ManualClock(DateTime(2026, 12, 18));
        final cubit = _criar(
          _fixture('minueto_petzold.mxl'),
          abrirSom: () async => SilentSoundEngine(clock: relogio),
          relogio: relogio,
        );
        addTearDown(cubit.close);
        await cubit.abrir();

        await cubit.tocar();
        expect(cubit.state.tocando, isTrue);
        expect(cubit.state.semSom, isFalse);

        cubit.pausar();
        expect(cubit.state.tocando, isFalse);
      });

      test('velocidade: só os valores da barra', () async {
        final cubit = _criar(_fixture('minueto_petzold.mxl'));
        addTearDown(cubit.close);
        await cubit.abrir();

        cubit.mudarVelocidade(0.3);
        expect(cubit.state.velocidade, 1.0);

        cubit.mudarVelocidade(0.5);
        expect(cubit.state.velocidade, 0.5);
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
