import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/ui/chips_filtro.dart';
import 'package:partituras_livres/ui/estado_app.dart';
import 'package:partituras_livres/ui/filtros.dart';

/// A folha de filtros com a origem (PDMX e Mutopia), em 360 dp.
Future<void> _abrir(
  WidgetTester tester,
  EstadoApp estado, {
  Locale locale = const Locale('pt'),
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => mostrarFiltros(context, estado),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('escolher Mutopia e confirmar liga o filtro de origem', (
    tester,
  ) async {
    final estado = EstadoApp();
    await _abrir(tester, estado);

    expect(find.text('Origem'), findsOneWidget);
    expect(find.text('Todas'), findsOneWidget);
    expect(find.text('PDMX (MuseScore)'), findsOneWidget);
    expect(find.text('Mutopia'), findsOneWidget);

    await tester.tap(find.text('Mutopia'));
    await tester.pump();
    await tester.tap(find.text('Pronto'));
    await tester.pumpAndSettle();

    expect(estado.filtro.origem, kOrigemMutopia);
    expect(estado.filtro.ativo, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('escolher piano-midi.de e confirmar liga o filtro de origem', (
    tester,
  ) async {
    final estado = EstadoApp();
    await _abrir(tester, estado);

    expect(find.text('piano-midi.de'), findsOneWidget);

    // O chip fica no fim da folha, que rola: sobe até ele antes do toque.
    await tester.ensureVisible(find.text('piano-midi.de'));
    await tester.tap(find.text('piano-midi.de'));
    await tester.pump();
    await tester.tap(find.text('Pronto'));
    await tester.pumpAndSettle();

    expect(estado.filtro.origem, kOrigemPianoMidi);
    expect(estado.filtro.ativo, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('escolher Instituto Chopin e confirmar liga o filtro de origem', (
    tester,
  ) async {
    final estado = EstadoApp();
    await _abrir(tester, estado);

    await tester.ensureVisible(find.text('Instituto Chopin'));
    await tester.tap(find.text('Instituto Chopin'));
    await tester.pump();
    await tester.tap(find.text('Pronto'));
    await tester.pumpAndSettle();

    expect(estado.filtro.origem, kOrigemInstitutoChopin);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'o chip da origem piano-midi.de mostra o rótulo e desfaz o filtro',
    (tester) async {
      final estado = EstadoApp()
        ..filtro = const FiltroObras(origem: kOrigemPianoMidi);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          supportedLocales: const [Locale('en'), Locale('pt')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: ChipsFiltro(estado: estado)),
        ),
      );

      expect(find.widgetWithText(InputChip, 'piano-midi.de'), findsOneWidget);

      await tester.tap(find.widgetWithText(InputChip, 'piano-midi.de'));
      await tester.pump();
      expect(estado.filtro.origem, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('voltar para Todas desliga o filtro; Limpar também', (
    tester,
  ) async {
    final estado = EstadoApp()..filtro = const FiltroObras(origem: kOrigemPdmx);
    await _abrir(tester, estado);

    final pdmx = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'PDMX (MuseScore)'),
    );
    expect(pdmx.selected, isTrue);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Todas'));
    await tester.pump();
    await tester.tap(find.text('Pronto'));
    await tester.pumpAndSettle();
    expect(estado.filtro.origem, isNull);

    estado.filtro = const FiltroObras(origem: kOrigemMutopia);
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limpar'));
    await tester.pump();
    await tester.tap(find.text('Pronto'));
    await tester.pumpAndSettle();
    expect(estado.filtro.origem, isNull);
  });

  testWidgets('em inglês, a folha mostra Source / All / Mutopia', (
    tester,
  ) async {
    final estado = EstadoApp();
    await _abrir(tester, estado, locale: const Locale('en'));

    expect(find.text('Source'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Mutopia'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
