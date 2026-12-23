import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/ui/estado_app.dart';
import 'package:partituras_livres/ui/tela_sobre.dart';

/// A tela Sobre cita o piano-midi.de e o autor dos MIDIs (passo 10), em pt e en.
Future<void> _abrir(WidgetTester tester, Locale locale) async {
  // Tela alta (360×1500 dp): a Sobre é longa e o crédito do piano-midi.de fica
  // perto do fim da lista, que só constrói o que está à vista.
  tester.view.physicalSize = const Size(1080, 4500);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  PackageInfo.setMockInitialValues(
    appName: 'Partituras Livres',
    packageName: 'io.github.mkanada.partituraslivres',
    version: '1.0.0',
    buildNumber: '1',
    buildSignature: '',
  );
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: TelaSobre(estado: EstadoApp()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('em português, a Sobre cita piano-midi.de e Bernd Krueger', (
    tester,
  ) async {
    await _abrir(tester, const Locale('pt'));

    expect(find.textContaining('Bernd Krueger'), findsOneWidget);
    expect(find.textContaining('piano-midi.de'), findsOneWidget);
    expect(find.textContaining('chopinscores.org'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('em inglês, a Sobre cita piano-midi.de e Bernd Krueger', (
    tester,
  ) async {
    await _abrir(tester, const Locale('en'));

    expect(find.textContaining('Bernd Krueger'), findsOneWidget);
    expect(find.textContaining('piano-midi.de'), findsOneWidget);
    expect(find.textContaining('chopinscores.org'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
