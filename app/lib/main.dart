import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'ajustes/tema_app.dart';
import 'diag/diag_entrega.dart';
import 'diag/diag_log.dart';
import 'diag/diag_storage.dart';
import 'l10n/gerado/app_localizations.dart';
import 'ui/casca.dart';
import 'ui/estado_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _iniciarDiagnostico();
  try {
    await TemaApp.instancia.carregar();
  } catch (e, pilha) {
    // Sem o tema guardado, fica o do sistema.
    DiagLog.erro('ler tema', e, pilha);
  }
  runApp(const ScoreBrowserApp());
}

/// Versão do app para o relatório. Preenchida em segundo plano, para não atrasar
/// a primeira tela (a primeira leitura leva cerca de 0,7 s no emulador).
String _versaoApp = '?';

/// Liga o registro antes de tudo, para os tempos da abertura entrarem nele.
/// Se a pasta não puder ser usada, o registro fica só na memória.
Future<void> _iniciarDiagnostico() async {
  DiagStorage armazenamento;
  try {
    armazenamento = FileDiagStorage(await pastaDiagnostico());
  } catch (_) {
    armazenamento = MemoryDiagStorage();
  }
  DiagLog.init(armazenamento: armazenamento);
  DiagLog.log('app', 'sistema ${Platform.operatingSystem}');
  DiagLog.retrato('app', () => {'versao': _versaoApp});
  unawaited(_lerVersaoApp());
}

Future<void> _lerVersaoApp() async {
  try {
    final info = await DiagLog.medir(
      'ler versão do app',
      PackageInfo.fromPlatform,
    );
    _versaoApp = '${info.version}+${info.buildNumber}';
  } catch (_) {
    // Sem a versão, o relatório sai igual, só sem este dado.
  }
}

/// Idiomas da interface (D8): português e inglês. Outro idioma do celular cai
/// no inglês, que é o padrão.
const _idiomas = [Locale('en'), Locale('pt')];

class ScoreBrowserApp extends StatefulWidget {
  const ScoreBrowserApp({super.key, this.estado});

  /// Troca o estado nos testes; o app passa a ser o dono dele.
  final EstadoApp? estado;

  @override
  State<ScoreBrowserApp> createState() => _ScoreBrowserAppState();
}

class _ScoreBrowserAppState extends State<ScoreBrowserApp> {
  late final EstadoApp _estado = widget.estado ?? EstadoApp();
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    DiagLog.retrato('catalogo', _estado.paraDiagnostico);
    // Cada volta ao app confere a versão dos dados de novo.
    _ciclo = AppLifecycleListener(onShow: () => unawaited(_estado.aoVoltar()));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      DiagLog.log('tela', 'primeiro quadro');
      _estado.iniciar();
    });
  }

  @override
  void dispose() {
    _ciclo.dispose();
    DiagLog.soltarRetrato('catalogo');
    _estado.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // O tema escolhido em Ajustes (sistema, claro ou escuro) vale na hora.
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: TemaApp.instancia,
      builder: (context, modo, _) => MaterialApp(
        onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appTitle,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: _idiomas,
        localeListResolutionCallback: (locais, _) {
          for (final l in locais ?? const <Locale>[]) {
            if (l.languageCode == 'pt') return const Locale('pt');
            if (l.languageCode == 'en') return const Locale('en');
          }
          return const Locale('en');
        },
        theme: ThemeData(
          colorSchemeSeed: Colors.indigo,
          brightness: Brightness.light,
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorSchemeSeed: Colors.indigo,
          brightness: Brightness.dark,
          useMaterial3: true,
        ),
        themeMode: modo,
        home: CascaPrincipal(estado: _estado),
      ),
    );
  }
}
