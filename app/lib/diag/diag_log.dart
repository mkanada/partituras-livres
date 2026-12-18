import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'diag_storage.dart';

/// Registro de diagnóstico, sempre ligado (como no zywny-aprendizado, sem
/// Firebase). Cada linha vai para o `app.log` (que sobrevive entre aberturas) e
/// para o arquivo da sessão atual (`s…`, uma por abertura do app). Só as duas
/// últimas sessões encerradas são mantidas.
///
/// Formato da linha:
///   `2026-12-18T10:15:30.123 +1234ms [tempo] abrir catálogo: 56 ms`
///
/// Tags usadas: `app`, `tempo` (medições), `erro`, `download`, `atualizacao`,
/// `quadro` (frames lentos), `ciclo` (pausa/volta), `vivo` (batimento a cada
/// 10 s, com memória), `debug` (debugPrint), `relatorio`.
///
/// Sem [init], todas as chamadas são no-op (útil nos testes).
class DiagLog {
  DiagLog._();

  /// Sessões encerradas mantidas além da atual.
  static const int sessoesEncerradas = 2;

  static const Duration intervaloVivo = Duration(seconds: 10);

  static const String chaveApp = 'app';

  static DiagStorage? _armazenamento;
  static String? _chaveSessao;
  static Timer? _batimento;
  static final Stopwatch _relogio = Stopwatch()..start();
  static final Map<String, Object? Function()> _retratos = {};

  /// Onde os registros estão sendo gravados, ou `null` sem [init].
  static DiagStorage? get armazenamento => _armazenamento;

  /// Chave da sessão atual (`s…`), ou `null` sem [init].
  static String? get chaveSessao => _chaveSessao;

  static bool get ativo => _armazenamento != null;

  /// Liga o registro. Chamadas repetidas não fazem nada.
  ///
  /// - [instalarHandlers]: captura erros do Flutter e da plataforma, `debugPrint`,
  ///   frames lentos e pausa/volta do app.
  /// - [batimentos]: linha `[vivo]` a cada [intervaloVivo] (com memória em uso).
  static void init({
    required DiagStorage armazenamento,
    bool instalarHandlers = true,
    bool batimentos = true,
  }) {
    if (_armazenamento != null) return;
    _armazenamento = armazenamento;
    _podarSessoes(armazenamento);
    _chaveSessao = 's${_carimbo(DateTime.now())}';
    log(chaveApp, 'iniciou; sessão $_chaveSessao');

    retrato(
      'aparelho',
      () => {
        'sistema':
            '${Platform.operatingSystem} '
            '${Platform.operatingSystemVersion}',
        'dart': Platform.version.split(' ').first,
        'idioma': PlatformDispatcher.instance.locale.toLanguageTag(),
        'telas': [
          for (final v in PlatformDispatcher.instance.views)
            {
              'largura': (v.physicalSize.width / v.devicePixelRatio).round(),
              'altura': (v.physicalSize.height / v.devicePixelRatio).round(),
              'densidade': v.devicePixelRatio,
            },
        ],
      },
    );

    if (instalarHandlers) _instalarHandlers();
    if (batimentos) {
      _batimento = Timer.periodic(intervaloVivo, (_) {
        final mb = ProcessInfo.currentRss ~/ (1024 * 1024);
        log('vivo', 'ok; memória $mb MB');
      });
    }
  }

  /// Acrescenta uma linha ao registro.
  static void log(String tag, String msg) {
    final s = _armazenamento;
    if (s == null) return;
    final linha =
        '${DateTime.now().toIso8601String()} '
        '+${_relogio.elapsedMilliseconds}ms [$tag] '
        '${msg.replaceAll('\n', '\n    ')}';
    s.append(chaveApp, linha);
    final sessao = _chaveSessao;
    if (sessao != null) s.append(sessao, linha);
  }

  /// Registra um erro com a pilha (a tag é a da área onde ocorreu).
  static void erro(String tag, Object e, [StackTrace? pilha]) {
    log('erro', '$tag: $e${pilha == null ? '' : '\n$pilha'}');
  }

  /// Mede uma operação assíncrona e registra `rotulo: N ms` (tag `tempo`).
  /// Se falhar, registra o tempo até a falha e relança o erro.
  static Future<T> medir<T>(
    String rotulo,
    Future<T> Function() operacao, {
    String Function(T valor)? resumo,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final valor = await operacao();
      final extra = resumo == null ? '' : ' — ${resumo(valor)}';
      log('tempo', '$rotulo: ${sw.elapsedMilliseconds} ms$extra');
      return valor;
    } catch (e, pilha) {
      log('tempo', '$rotulo FALHOU após ${sw.elapsedMilliseconds} ms');
      erro(rotulo, e, pilha);
      rethrow;
    }
  }

  /// Retrato do estado: um trecho de `estado.json` no relatório. Chamado na
  /// hora de montar o relatório; se o valor não puder ser lido, vira o erro.
  static void retrato(String chave, Object? Function() estado) {
    _retratos[chave] = estado;
  }

  static void soltarRetrato(String chave) => _retratos.remove(chave);

  /// Estado atual de todos os retratos.
  static Map<String, Object?> snapshot() {
    return {
      for (final e in _retratos.entries)
        e.key: () {
          try {
            return e.value();
          } catch (err) {
            return 'erro ao ler: $err';
          }
        }(),
    };
  }

  static String snapshotJson() =>
      JsonEncoder.withIndent('  ', (o) => o.toString()).convert(snapshot());

  /// Usado só nos testes: desliga tudo e esquece o estado.
  @visibleForTesting
  static void desligarParaTeste() {
    _batimento?.cancel();
    _batimento = null;
    _armazenamento = null;
    _chaveSessao = null;
    _retratos.clear();
  }

  // ---- internos ----

  static void _instalarHandlers() {
    final antigoFlutter = FlutterError.onError;
    FlutterError.onError = (detalhes) {
      erro('flutter', detalhes.exception, detalhes.stack);
      antigoFlutter?.call(detalhes);
    };

    final dispatcher = PlatformDispatcher.instance;
    final antigoPlataforma = dispatcher.onError;
    dispatcher.onError = (e, pilha) {
      erro('plataforma', e, pilha);
      return antigoPlataforma?.call(e, pilha) ?? true;
    };

    final antigoPrint = debugPrint;
    debugPrint = (String? msg, {int? wrapWidth}) {
      if (msg != null) log('debug', msg);
      antigoPrint(msg, wrapWidth: wrapWidth);
    };

    SchedulerBinding.instance.addTimingsCallback(_quadros);
    WidgetsBinding.instance.addObserver(_Ciclo());
  }

  static void _quadros(List<FrameTiming> tempos) {
    for (final t in tempos) {
      final total = t.totalSpan.inMilliseconds;
      if (total < 100) continue;
      log(
        'quadro',
        'lento: total $total ms (construção ${t.buildDuration.inMilliseconds} '
            'ms, desenho ${t.rasterDuration.inMilliseconds} ms)',
      );
    }
  }

  /// Apaga as sessões antigas, mantendo as [sessoesEncerradas] mais novas.
  static void _podarSessoes(DiagStorage s) {
    final sessoes = s.keys().where((k) => k.startsWith('s')).toList()..sort();
    final apagar = sessoes.length - sessoesEncerradas;
    for (var i = 0; i < apagar; i++) {
      s.remove(sessoes[i]);
    }
  }

  static String _carimbo(DateTime d) {
    String dois(int n) => n.toString().padLeft(2, '0');
    return '${d.year}${dois(d.month)}${dois(d.day)}-${dois(d.hour)}'
        '${dois(d.minute)}${dois(d.second)}'
        '${d.millisecond.toString().padLeft(3, '0')}';
  }
}

class _Ciclo with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    DiagLog.log('ciclo', estado.name);
  }

  @override
  void didHaveMemoryPressure() {
    DiagLog.log('memoria', 'pressão de memória do sistema');
  }
}
