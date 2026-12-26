// Ver e ouvir uma partitura (passo 16b): lê o MXL baixado, pede a gravura ao
// `zywny-comum` (Verovio), monta o player (`ScorePlayer`) e o som
// (`ScoreAudioScheduler` sobre o `SoundEngine` do app). Nenhum renderizador,
// painter ou motor de áudio próprio: só a ligação entre essas peças.
//
// A gravura segue a caixa da tela (em pixels do aparelho): ao abrir e a cada
// rotação, a partitura é gravada de novo, depois de um respiro, como no zywny.

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/audio_playback_clock.dart';
import 'package:zywny_audio/engine_opener.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_audio/score_audio_scheduler.dart';
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/leitura/course/ui/screen_awake.dart';
import 'package:zywny_comum/render/layout_options.dart';
import 'package:zywny_comum/render/score_renderer.dart';

import '../andamento/andamento_mxl.dart';
import '../andamento/andamentos_gravados.dart';
import '../diag/diag_log.dart';
import 'articulacao.dart';
import 'visualizador_estado.dart';

/// Abre o motor de som. Injetável para os testes (que não têm áudio).
typedef AbrirSom = Future<SoundEngine?> Function();

/// De quanto em quanto tempo a tela confere se a música acabou. O player para
/// sozinho no fim, sem avisar, então é preciso perguntar.
const _intervaloFim = Duration(milliseconds: 200);

/// O respiro entre a caixa mudar e a partitura ser gravada de novo (o giro do
/// aparelho passa por caixas intermediárias).
const kRespiroGravacao = Duration(milliseconds: 400);

/// Mudança mínima da caixa para regravar (como no zywny: 2%).
const _mudancaMinima = 0.02;

class VisualizadorCubit extends Cubit<VisualizadorEstado> {
  VisualizadorCubit({
    required this.caminho,
    ScoreRenderer? renderer,
    AbrirSom? abrirSom,
    AppClock? relogio,
    AndamentosGravados? andamentos,
    this.respiro = kRespiroGravacao,
    this.tocarAoAbrir = false,
  }) : _renderer = renderer ?? createScoreRenderer(),
       _abrirSom = abrirSom ?? openAppSoundEngine,
       _relogio = relogio ?? SystemClock(),
       _andamentos = andamentos ?? AndamentosGravados(),
       super(const VisualizadorEstado()) {
    // Tirar o app da frente (ligação, outro app) pausa a música.
    _ciclo = AppLifecycleListener(onHide: pausar, onPause: pausar);
  }

  /// O MXL baixado (cópia do app, ver a fila de downloads).
  final String caminho;
  final Duration respiro;

  /// Começa a tocar assim que a primeira gravação fica pronta (botão de tocar
  /// na lista de Baixados e na ficha da obra).
  final bool tocarAoAbrir;

  final ScoreRenderer _renderer;
  final AbrirSom _abrirSom;
  final AppClock _relogio;
  final AndamentosGravados _andamentos;

  /// O estado que a `ScoreView` da tela mostra e destaca. Criados aqui para a
  /// tela ter o que ligar antes de a gravura chegar.
  final ScoreCubit scoreCubit = ScoreCubit();
  final ScoreViewCubit viewCubit = ScoreViewCubit();

  /// A caixa da partitura, em pixels do aparelho. Fica fora do estado: a tela
  /// a informa do `build` e não precisa ser avisada.
  Size? _caixa;
  Timer? _respiroTimer;
  bool _gravando = false;
  bool _gravarDeNovo = false;
  Uint8List? _bytes;

  VsbDocument? _documento;
  PerformanceTrack? _track;
  ScorePlayer? _player;
  ScoreAudioScheduler? _scheduler;
  SoundEngine? _motor;
  Future<SoundEngine?>? _abrindoSom;
  bool _somFalhou = false;
  Timer? _vigia;
  AppLifecycleListener? _ciclo;
  bool _fechado = false;

  /// A gravura na tela; `null` até a primeira gravação terminar.
  VsbDocument? get documento => _documento;

  /// A haste de virada que o player conduz enquanto a música toca; a `ScoreView`
  /// a desenha (a página varre em vez de trocar seca). `null` se a partitura não
  /// tem música para tocar. Parado, as setas viram a página na hora.
  StateStreamable<SweepCurtain?>? get cortina => _player?.curtain;

  /// Opções do Verovio para o celular: o que difere do padrão do zywny-comum
  /// (a notação em [kPhoneUnit]), sem o tamanho da página, que vai à parte.
  Map<String, Object> get _opcoes =>
      layoutOptionsToSend(initialLayoutValues(phone: true));

  /// A tela informa a caixa (pixels do aparelho) a cada build. Se ela mudou
  /// mais que [_mudancaMinima], a partitura é gravada de novo depois do
  /// respiro. Não mexe no estado na hora: pode ser chamado do `build`.
  void caixa(Size devicePx) {
    if (_fechado) return;
    final anterior = _caixa;
    if (anterior != null && !_mudouMuito(anterior, devicePx)) return;
    _caixa = devicePx;
    _respiroTimer?.cancel();
    _respiroTimer = Timer(respiro, () => unawaited(gravar()));
  }

  static bool _mudouMuito(Size a, Size b) =>
      (a.width - b.width).abs() / a.width > _mudancaMinima ||
      (a.height - b.height).abs() / a.height > _mudancaMinima;

  /// Grava (ou regrava) a partitura na caixa atual. Com uma gravação em
  /// curso, pede outra logo depois, em vez de rodar duas ao mesmo tempo.
  Future<void> gravar() async {
    if (_fechado || _caixa == null) return;
    if (_gravando) {
      _gravarDeNovo = true;
      return;
    }
    _gravando = true;
    final caixa = _caixa!;
    final primeira = _documento == null;
    final posicaoMs = (_player?.position.inMicroseconds ?? 0) / 1000;
    final tocava = state.tocando;
    _pausar();
    if (primeira) {
      emit(state.copyWith(situacao: SituacaoVisualizador.carregando));
    }
    try {
      _bytes ??= Uint8List.fromList(await File(caminho).readAsBytes());
      final gravada = await _renderer.render(
        ScoreRenderRequest(
          source: _bytes!,
          fileName: p.basename(caminho),
          // Página do tamanho da caixa: a notação ocupa a largura da tela.
          pageWidth: caixa.width.round(),
          pageHeight: caixa.height.round(),
          options: _opcoes,
        ),
      );
      if (primeira) await _iniciarAndamento(gravada.document);
      if (_fechado) return;
      _instalar(gravada.document, posicaoMs);
      if (tocava || (primeira && tocarAoAbrir)) await tocar();
    } catch (e, pilha) {
      DiagLog.erro('ver partitura', e, pilha);
      // Se já havia uma gravação na tela, ela continua; só uma primeira
      // gravação que falha vira erro.
      if (!_fechado && primeira) {
        emit(state.copyWith(situacao: SituacaoVisualizador.erro));
      }
    } finally {
      _gravando = false;
      if (_gravarDeNovo && !_fechado) {
        _gravarDeNovo = false;
        unawaited(gravar());
      }
    }
  }

  /// O andamento da partitura e, se o usuário gravou outro, o dele.
  Future<void> _iniciarAndamento(VsbDocument doc) async {
    var original = kAndamentoPadrao;
    for (final e in doc.timemap ?? const <TimemapEntry>[]) {
      if (e.tempo case final t? when t > 0) {
        original = t;
        break;
      }
    }
    final batida = await _lerBatida(_bytes!);
    AndamentoGravado? gravado;
    try {
      gravado = await _andamentos.ler(caminho);
      if (gravado != null && gravado.original != original) {
        // A partitura foi corrigida (D23) e o andamento dela mudou: o do
        // usuário continua, agora em relação ao novo.
        gravado = AndamentoGravado(novo: gravado.novo, original: original);
        await _andamentos.gravar(caminho, gravado);
      }
    } catch (e, pilha) {
      DiagLog.erro('ler andamento', e, pilha);
    }
    if (_fechado) return;
    emit(
      state.copyWith(
        batida: batida,
        andamentoOriginal: original,
        andamento: gravado?.novo ?? original,
        andamentoGravado: () => gravado?.novo,
      ),
    );
  }

  // Estática: o isolate não pode levar o Cubit junto.
  static Future<Batida> _lerBatida(Uint8List bytes) =>
      Isolate.run(() => batidaDoMxl(bytes));

  /// Troca a gravação na tela: o player e o agendador da anterior saem, e o
  /// novo volta à mesma posição da música.
  void _instalar(VsbDocument doc, double posicaoMs) {
    _player?.close();
    _player = null;
    _scheduler?.close();
    _scheduler = null;
    _track = null;
    _documento = doc;
    scoreCubit.clearAll();
    scoreCubit.attachDocument(doc);
    final temTimemap = doc.timemap?.isNotEmpty ?? false;
    if (temTimemap) {
      _track = PerformanceTrack.fromDocument(comStaccatoNoSom(doc));
      final player = ScorePlayer(
        document: doc,
        controller: scoreCubit,
        view: viewCubit,
        // Ligadura é uma tecla só: a cadeia acende junta.
        mergeTies: true,
      );
      if (posicaoMs > 0) {
        player.seek(Duration(microseconds: (posicaoMs * 1000).round()));
      }
      _player = player;
    }
    final paginas = doc.pages.length;
    emit(
      state.copyWith(
        situacao: SituacaoVisualizador.pronta,
        temMusica: temTimemap,
        paginas: paginas,
        // A página não passa do fim da nova gravação.
        pagina: state.pagina.clamp(0, paginas > 0 ? paginas - 1 : 0),
        versao: state.versao + 1,
      ),
    );
  }

  /// A `ScoreView` avisa a página que está na tela.
  void paginaMudou(int pagina) {
    if (pagina == state.pagina || _fechado) return;
    emit(state.copyWith(pagina: pagina));
  }

  // As setas trocam de página na hora, sem animação: a animação da virada
  // fica só para quando a música está tocando (quem a dirige é o player).
  void paginaAnterior() {
    if (state.pagina <= 0) return;
    viewCubit.previousPage(animate: false);
  }

  void proximaPagina() {
    if (state.pagina >= state.paginas - 1) return;
    viewCubit.nextPage(animate: false);
  }

  /// Play/pausa.
  Future<void> alternarTocar() async {
    if (state.tocando) {
      _pausar();
    } else {
      await tocar();
    }
  }

  /// Toca a partir de onde a partitura está (ou do começo, se acabou).
  Future<void> tocar() async {
    final player = _player;
    if (player == null || !state.temMusica || _fechado) return;
    if (state.tocando) return;
    final motor = await _garantirSom();
    if (_fechado || player.isPlaying) return;
    if (motor != null && _scheduler == null && _track != null) {
      final scheduler = ScoreAudioScheduler(
        engine: motor,
        track: _track!,
        clock: _relogio,
      );
      _scheduler = scheduler;
      // Com som, o relógio é o do áudio: a partitura anda onde a nota soa.
      player.clock = AudioPlaybackClock(scheduler);
    }
    if (player.position >= player.duration) {
      player.seek(Duration.zero);
      _scheduler?.seek(0);
    }
    final ms = player.position.inMicroseconds / 1000;
    final scheduler = _scheduler;
    if (scheduler != null) {
      scheduler.play(ms, speed: state.velocidade);
    } else {
      player.speed = state.velocidade;
    }
    player.play();
    _iniciarVigia();
    emit(state.copyWith(tocando: true));
  }

  /// Para e solta as notas acesas. Também chamado quando o app vai para o
  /// segundo plano.
  void pausar() => _pausar();

  void _pausar() {
    final player = _player;
    if (player == null) return;
    _pararVigia();
    player.pause();
    _scheduler?.pause();
    scoreCubit.releaseAll();
    if (!state.tocando) return;
    emit(state.copyWith(tocando: false));
  }

  /// Volta ao começo e para.
  void voltarAoInicio() {
    final player = _player;
    if (player == null) return;
    _pausar();
    player.seek(Duration.zero);
    _scheduler?.seek(0);
  }

  /// Muda o andamento, em batidas ([VisualizadorEstado.batida]) por minuto.
  void mudarAndamento(int batidas) {
    final n = batidas.clamp(state.batidasMinimas, state.batidasMaximas);
    _usarAndamento(
      // O original pode não ser inteiro: voltar ao número dele é voltar a ele.
      n == state.batidasOriginais
          ? state.andamentoOriginal
          : n * state.batida.seminimas,
    );
  }

  void voltarAndamentoOriginal() => _usarAndamento(state.andamentoOriginal);

  void _usarAndamento(double andamento) {
    if (_fechado || andamento == state.andamento) return;
    emit(state.copyWith(andamento: andamento));
    _scheduler?.setSpeed(state.velocidade);
    _player?.speed = state.velocidade;
  }

  /// Guarda no celular o andamento na tela, para esta partitura. O original
  /// não é guardado: apaga o que havia. `false` = não deu para gravar.
  Future<bool> gravarAndamento() async {
    final original = state.andamentoOriginal;
    final novo = state.noOriginal ? null : state.andamento;
    try {
      if (novo == null) {
        await _andamentos.esquecer(caminho);
      } else {
        await _andamentos.gravar(
          caminho,
          AndamentoGravado(novo: novo, original: original),
        );
      }
    } catch (e, pilha) {
      DiagLog.erro('gravar andamento', e, pilha);
      return false;
    }
    if (!_fechado) emit(state.copyWith(andamentoGravado: () => novo));
    return true;
  }

  /// Abre o motor de som na primeira vez que se toca. Se não abrir, a
  /// partitura segue sem áudio ([VisualizadorEstado.semSom]).
  Future<SoundEngine?> _garantirSom() {
    final aberto = _motor;
    if (aberto != null) return Future.value(aberto);
    if (_somFalhou) return Future.value(null);
    return _abrindoSom ??= _abrirSomSeguro();
  }

  Future<SoundEngine?> _abrirSomSeguro() async {
    try {
      final motor = await _abrirSom();
      if (_fechado) {
        await motor?.dispose();
        return null;
      }
      if (motor == null) {
        _marcarSemSom();
        return null;
      }
      _motor = motor;
      return motor;
    } catch (e, pilha) {
      DiagLog.erro('motor de som', e, pilha);
      _marcarSemSom();
      return null;
    } finally {
      _abrindoSom = null;
    }
  }

  /// Tocando, a tela do celular não apaga; parada, volta a valer o ajuste dele.
  @override
  void onChange(Change<VisualizadorEstado> change) {
    super.onChange(change);
    final toca = change.nextState.tocando;
    if (toca == change.currentState.tocando) return;
    toca ? ScreenAwake.acquire() : ScreenAwake.release();
  }

  void _marcarSemSom() {
    _somFalhou = true;
    if (!_fechado) emit(state.copyWith(semSom: true));
  }

  void _iniciarVigia() {
    _vigia ??= Timer.periodic(_intervaloFim, (_) => _checarFim());
  }

  void _pararVigia() {
    _vigia?.cancel();
    _vigia = null;
  }

  /// O player para sozinho no fim da música: a tela acompanha.
  void _checarFim() {
    final player = _player;
    if (player == null || _fechado) return;
    if (!player.isPlaying && state.tocando) _pausar();
  }

  @override
  Future<void> close() async {
    _fechado = true;
    if (state.tocando) ScreenAwake.release();
    _respiroTimer?.cancel();
    _pararVigia();
    _ciclo?.dispose();
    _ciclo = null;
    _player?.close();
    _player = null;
    await _scheduler?.close();
    _scheduler = null;
    await scoreCubit.close();
    await viewCubit.close();
    await _motor?.dispose();
    _motor = null;
    return super.close();
  }
}
