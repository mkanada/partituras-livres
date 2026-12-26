import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gerado/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pt'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Partituras Livres'**
  String get appTitle;

  /// No description provided for @navComposers.
  ///
  /// In en, this message translates to:
  /// **'Composers'**
  String get navComposers;

  /// No description provided for @navComposersAba.
  ///
  /// In en, this message translates to:
  /// **'Composers'**
  String get navComposersAba;

  /// No description provided for @navLevels.
  ///
  /// In en, this message translates to:
  /// **'Levels'**
  String get navLevels;

  /// No description provided for @navMethods.
  ///
  /// In en, this message translates to:
  /// **'Methods'**
  String get navMethods;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @navDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get navDownloads;

  /// No description provided for @inicioTitulo.
  ///
  /// In en, this message translates to:
  /// **'Getting the catalog ready'**
  String get inicioTitulo;

  /// No description provided for @inicioExplica.
  ///
  /// In en, this message translates to:
  /// **'The catalog lists the piano scores and their levels. It is downloaded once, about 40 MB, and only updated when there is a new version. Wi-Fi is recommended.'**
  String get inicioExplica;

  /// No description provided for @inicioPreparando.
  ///
  /// In en, this message translates to:
  /// **'Checking the catalog…'**
  String get inicioPreparando;

  /// No description provided for @inicioBaixando.
  ///
  /// In en, this message translates to:
  /// **'Downloading the catalog: {recebido} of {total}'**
  String inicioBaixando(Object recebido, Object total);

  /// No description provided for @inicioAtualizando.
  ///
  /// In en, this message translates to:
  /// **'Updating the catalog: {recebido} of {total}'**
  String inicioAtualizando(Object recebido, Object total);

  /// No description provided for @inicioErro.
  ///
  /// In en, this message translates to:
  /// **'Could not open the catalog: {detalhe}'**
  String inicioErro(Object detalhe);

  /// No description provided for @tentarDeNovo.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tentarDeNovo;

  /// No description provided for @cabecalhoResumo.
  ///
  /// In en, this message translates to:
  /// **'{obras} works • {compositores} composers'**
  String cabecalhoResumo(int obras, int compositores);

  /// No description provided for @catalogoAtualizado.
  ///
  /// In en, this message translates to:
  /// **'Catalog updated.'**
  String get catalogoAtualizado;

  /// No description provided for @compFiltrar.
  ///
  /// In en, this message translates to:
  /// **'Filter composer…'**
  String get compFiltrar;

  /// No description provided for @compOrdenarNome.
  ///
  /// In en, this message translates to:
  /// **'Sort A–Z'**
  String get compOrdenarNome;

  /// No description provided for @compOrdenarContagem.
  ///
  /// In en, this message translates to:
  /// **'Sort by number of works'**
  String get compOrdenarContagem;

  /// No description provided for @compDesconhecido.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get compDesconhecido;

  /// No description provided for @obrasCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 work} other{{count} works}}'**
  String obrasCount(int count);

  /// No description provided for @niveisExplica.
  ///
  /// In en, this message translates to:
  /// **'The level goes from 1 to 100. It is an automatic estimate of how hard a piece is to read at sight: close levels mean similar difficulty, and 1 is the easiest.'**
  String get niveisExplica;

  /// No description provided for @fase.
  ///
  /// In en, this message translates to:
  /// **'Phase {n}'**
  String fase(int n);

  /// No description provided for @faixaNiveis.
  ///
  /// In en, this message translates to:
  /// **'Levels {min} to {max}'**
  String faixaNiveis(int min, int max);

  /// No description provided for @buscaDica.
  ///
  /// In en, this message translates to:
  /// **'Piece, title, composer or artist'**
  String get buscaDica;

  /// No description provided for @buscaInicio.
  ///
  /// In en, this message translates to:
  /// **'Type to search by piece, title, composer or artist.'**
  String get buscaInicio;

  /// No description provided for @buscaVazia.
  ///
  /// In en, this message translates to:
  /// **'No results for \"{termo}\".'**
  String buscaVazia(Object termo);

  /// No description provided for @buscaResultados.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 result} other{{count} results}}'**
  String buscaResultados(int count);

  /// No description provided for @buscar.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get buscar;

  /// No description provided for @filtrosTitulo.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filtrosTitulo;

  /// No description provided for @filtrosNivel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get filtrosNivel;

  /// No description provided for @filtrosFaixa.
  ///
  /// In en, this message translates to:
  /// **'From {min} to {max}'**
  String filtrosFaixa(int min, int max);

  /// No description provided for @filtrosSemDuplicatas.
  ///
  /// In en, this message translates to:
  /// **'Hide duplicates'**
  String get filtrosSemDuplicatas;

  /// No description provided for @filtrosEstrelas.
  ///
  /// In en, this message translates to:
  /// **'Minimum rating'**
  String get filtrosEstrelas;

  /// No description provided for @filtrosEstrelasQualquer.
  ///
  /// In en, this message translates to:
  /// **'Any rating'**
  String get filtrosEstrelasQualquer;

  /// No description provided for @filtrosEstrelasMin.
  ///
  /// In en, this message translates to:
  /// **'{nota} stars or more'**
  String filtrosEstrelasMin(String nota);

  /// No description provided for @filtrosOrigem.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get filtrosOrigem;

  /// No description provided for @filtrosOrigemTodas.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filtrosOrigemTodas;

  /// No description provided for @filtrosOrigemPdmx.
  ///
  /// In en, this message translates to:
  /// **'PDMX (MuseScore)'**
  String get filtrosOrigemPdmx;

  /// No description provided for @filtrosOrigemMutopia.
  ///
  /// In en, this message translates to:
  /// **'Mutopia'**
  String get filtrosOrigemMutopia;

  /// No description provided for @filtrosOrigemPianoMidi.
  ///
  /// In en, this message translates to:
  /// **'piano-midi.de'**
  String get filtrosOrigemPianoMidi;

  /// No description provided for @filtrosOrigemInstitutoChopin.
  ///
  /// In en, this message translates to:
  /// **'Chopin Institute'**
  String get filtrosOrigemInstitutoChopin;

  /// No description provided for @filtrosEstrelasDica.
  ///
  /// In en, this message translates to:
  /// **'Works without a rating are hidden when there is a minimum'**
  String get filtrosEstrelasDica;

  /// No description provided for @ajustesTitulo.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get ajustesTitulo;

  /// No description provided for @ajustesPasta.
  ///
  /// In en, this message translates to:
  /// **'Folder for scores'**
  String get ajustesPasta;

  /// No description provided for @ajustesPastaPadrao.
  ///
  /// In en, this message translates to:
  /// **'Download/Partituras Livres (default)'**
  String get ajustesPastaPadrao;

  /// No description provided for @ajustesPastaExplica.
  ///
  /// In en, this message translates to:
  /// **'Downloads are copied to this folder. Files already saved stay where they are.'**
  String get ajustesPastaExplica;

  /// No description provided for @ajustesEscolher.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get ajustesEscolher;

  /// No description provided for @ajustesUsarPadrao.
  ///
  /// In en, this message translates to:
  /// **'Use default'**
  String get ajustesUsarPadrao;

  /// No description provided for @ajustesSoundFont.
  ///
  /// In en, this message translates to:
  /// **'SoundFont'**
  String get ajustesSoundFont;

  /// No description provided for @ajustesSoundFontPadrao.
  ///
  /// In en, this message translates to:
  /// **'TimGM6mb (built into the app)'**
  String get ajustesSoundFontPadrao;

  /// No description provided for @ajustesSoundFontPropria.
  ///
  /// In en, this message translates to:
  /// **'Your own .sf2 file'**
  String get ajustesSoundFontPropria;

  /// No description provided for @ajustesSoundFontExplica.
  ///
  /// In en, this message translates to:
  /// **'Applies to the next scores you open.'**
  String get ajustesSoundFontExplica;

  /// No description provided for @ajustesErroEscolha.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file picker.'**
  String get ajustesErroEscolha;

  /// No description provided for @ajustesErroSoundFont.
  ///
  /// In en, this message translates to:
  /// **'This file is not a valid SoundFont (.sf2).'**
  String get ajustesErroSoundFont;

  /// No description provided for @ajustesErroGravar.
  ///
  /// In en, this message translates to:
  /// **'Could not save the change.'**
  String get ajustesErroGravar;

  /// No description provided for @filtrosSemDuplicatasDica.
  ///
  /// In en, this message translates to:
  /// **'Shows one copy of each piece'**
  String get filtrosSemDuplicatasDica;

  /// No description provided for @filtrosOrdem.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get filtrosOrdem;

  /// No description provided for @ordemPadrao.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get ordemPadrao;

  /// No description provided for @ordemNome.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get ordemNome;

  /// No description provided for @ordemNivel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get ordemNivel;

  /// No description provided for @ordemPopularidade.
  ///
  /// In en, this message translates to:
  /// **'Popularity'**
  String get ordemPopularidade;

  /// No description provided for @ordemNota.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get ordemNota;

  /// No description provided for @filtrosLimpar.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get filtrosLimpar;

  /// No description provided for @filtrosPronto.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get filtrosPronto;

  /// No description provided for @filtrosAtivos.
  ///
  /// In en, this message translates to:
  /// **'Filters on'**
  String get filtrosAtivos;

  /// No description provided for @obrasFiltrar.
  ///
  /// In en, this message translates to:
  /// **'Filter works by title…'**
  String get obrasFiltrar;

  /// No description provided for @carregarMais.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get carregarMais;

  /// No description provided for @nivelLinha.
  ///
  /// In en, this message translates to:
  /// **'Level {nivel}'**
  String nivelLinha(int nivel);

  /// No description provided for @semNivel.
  ///
  /// In en, this message translates to:
  /// **'No level'**
  String get semNivel;

  /// No description provided for @baixadaMarca.
  ///
  /// In en, this message translates to:
  /// **'downloaded'**
  String get baixadaMarca;

  /// No description provided for @baixarRapido.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get baixarRapido;

  /// No description provided for @jaNaFila.
  ///
  /// In en, this message translates to:
  /// **'This work is already in downloads.'**
  String get jaNaFila;

  /// No description provided for @baixandoObra.
  ///
  /// In en, this message translates to:
  /// **'Downloading {titulo}…'**
  String baixandoObra(Object titulo);

  /// No description provided for @baixarErro.
  ///
  /// In en, this message translates to:
  /// **'Could not download: {erro}'**
  String baixarErro(Object erro);

  /// No description provided for @salvasAtualizadas.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 downloaded score was updated to the corrected version} other{{count} downloaded scores were updated to the corrected version}}'**
  String salvasAtualizadas(int count);

  /// No description provided for @baixarObrasN.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 work sent to downloads} other{{count} works sent to downloads}}'**
  String baixarObrasN(int count);

  /// No description provided for @baixarNadaNovo.
  ///
  /// In en, this message translates to:
  /// **'Nothing new: these works were already in downloads.'**
  String get baixarNadaNovo;

  /// No description provided for @selecionadas.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 selected} other{{count} selected}}'**
  String selecionadas(int count);

  /// No description provided for @cancelarSelecao.
  ///
  /// In en, this message translates to:
  /// **'Cancel selection'**
  String get cancelarSelecao;

  /// No description provided for @baixarN.
  ///
  /// In en, this message translates to:
  /// **'Download {count}'**
  String baixarN(int count);

  /// No description provided for @selecionarDica.
  ///
  /// In en, this message translates to:
  /// **'Long press a work to select several.'**
  String get selecionarDica;

  /// No description provided for @formatoMxl.
  ///
  /// In en, this message translates to:
  /// **'MXL'**
  String get formatoMxl;

  /// No description provided for @formatoMidi.
  ///
  /// In en, this message translates to:
  /// **'MIDI'**
  String get formatoMidi;

  /// No description provided for @detCompositor.
  ///
  /// In en, this message translates to:
  /// **'Composer'**
  String get detCompositor;

  /// No description provided for @detTitulo.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get detTitulo;

  /// No description provided for @detArtista.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get detArtista;

  /// No description provided for @detGenero.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get detGenero;

  /// No description provided for @detVisualizacoes.
  ///
  /// In en, this message translates to:
  /// **'Views (PDMX)'**
  String get detVisualizacoes;

  /// No description provided for @detNota.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get detNota;

  /// No description provided for @detLicenca.
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get detLicenca;

  /// No description provided for @detFormatos.
  ///
  /// In en, this message translates to:
  /// **'Formats'**
  String get detFormatos;

  /// No description provided for @detNivel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get detNivel;

  /// No description provided for @detNivelValor.
  ///
  /// In en, this message translates to:
  /// **'{nivel} of 100 (phase {fase})'**
  String detNivelValor(int nivel, int fase);

  /// No description provided for @detPorque.
  ///
  /// In en, this message translates to:
  /// **'Why it has this level'**
  String get detPorque;

  /// No description provided for @detSemMotivo.
  ///
  /// In en, this message translates to:
  /// **'No details.'**
  String get detSemMotivo;

  /// No description provided for @detJaBaixada.
  ///
  /// In en, this message translates to:
  /// **'Already downloaded'**
  String get detJaBaixada;

  /// No description provided for @detBaixarMxl.
  ///
  /// In en, this message translates to:
  /// **'Download MXL'**
  String get detBaixarMxl;

  /// No description provided for @detSemArquivo.
  ///
  /// In en, this message translates to:
  /// **'No file in this format.'**
  String get detSemArquivo;

  /// No description provided for @licPublicDomain.
  ///
  /// In en, this message translates to:
  /// **'Public domain'**
  String get licPublicDomain;

  /// No description provided for @licCc0.
  ///
  /// In en, this message translates to:
  /// **'CC0 1.0 (public domain dedication)'**
  String get licCc0;

  /// No description provided for @licCcBy.
  ///
  /// In en, this message translates to:
  /// **'Creative Commons Attribution {versao}'**
  String licCcBy(String versao);

  /// No description provided for @licCcBySa.
  ///
  /// In en, this message translates to:
  /// **'Creative Commons Attribution-ShareAlike {versao}'**
  String licCcBySa(String versao);

  /// No description provided for @licCcBySaDe.
  ///
  /// In en, this message translates to:
  /// **'Creative Commons Attribution-ShareAlike {versao} Germany'**
  String licCcBySaDe(Object versao);

  /// No description provided for @detOrigem.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get detOrigem;

  /// No description provided for @detCredito.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get detCredito;

  /// No description provided for @detLinkPeca.
  ///
  /// In en, this message translates to:
  /// **'Piece page'**
  String get detLinkPeca;

  /// No description provided for @motivoRecursoLinhasSuplementares.
  ///
  /// In en, this message translates to:
  /// **'ledger lines'**
  String get motivoRecursoLinhasSuplementares;

  /// No description provided for @motivoRecursoAcidentes.
  ///
  /// In en, this message translates to:
  /// **'accidentals'**
  String get motivoRecursoAcidentes;

  /// No description provided for @motivoRecursoTomMenor.
  ///
  /// In en, this message translates to:
  /// **'minor key'**
  String get motivoRecursoTomMenor;

  /// No description provided for @motivoRecursoLigaduras.
  ///
  /// In en, this message translates to:
  /// **'ties'**
  String get motivoRecursoLigaduras;

  /// No description provided for @motivoRecursoTercinas.
  ///
  /// In en, this message translates to:
  /// **'triplets'**
  String get motivoRecursoTercinas;

  /// No description provided for @motivoRecursoNotasDuplas.
  ///
  /// In en, this message translates to:
  /// **'double notes'**
  String get motivoRecursoNotasDuplas;

  /// No description provided for @motivoRecursoOitavas.
  ///
  /// In en, this message translates to:
  /// **'octaves'**
  String get motivoRecursoOitavas;

  /// No description provided for @motivoRecursoAcordes4.
  ///
  /// In en, this message translates to:
  /// **'four-note chords'**
  String get motivoRecursoAcordes4;

  /// No description provided for @motivoRecursoDuasVozes.
  ///
  /// In en, this message translates to:
  /// **'two voices in one staff'**
  String get motivoRecursoDuasVozes;

  /// No description provided for @motivoRecursoContraponto.
  ///
  /// In en, this message translates to:
  /// **'counterpoint'**
  String get motivoRecursoContraponto;

  /// No description provided for @motivoRecursoArticulacao.
  ///
  /// In en, this message translates to:
  /// **'articulation'**
  String get motivoRecursoArticulacao;

  /// No description provided for @motivoRecursoDinamica.
  ///
  /// In en, this message translates to:
  /// **'dynamics'**
  String get motivoRecursoDinamica;

  /// No description provided for @motivoRecursoPedal.
  ///
  /// In en, this message translates to:
  /// **'pedal'**
  String get motivoRecursoPedal;

  /// No description provided for @motivoRecursoOrnamentos.
  ///
  /// In en, this message translates to:
  /// **'ornaments'**
  String get motivoRecursoOrnamentos;

  /// No description provided for @motivoRecursoApojaturas.
  ///
  /// In en, this message translates to:
  /// **'grace notes'**
  String get motivoRecursoApojaturas;

  /// No description provided for @motivoRecursoMudancaClave.
  ///
  /// In en, this message translates to:
  /// **'clef change'**
  String get motivoRecursoMudancaClave;

  /// No description provided for @motivoRecursoOitavaNaPauta.
  ///
  /// In en, this message translates to:
  /// **'octave shift'**
  String get motivoRecursoOitavaNaPauta;

  /// No description provided for @motivoRecursoFusas.
  ///
  /// In en, this message translates to:
  /// **'thirty-second notes'**
  String get motivoRecursoFusas;

  /// No description provided for @motivoRecursoDoisContraTres.
  ///
  /// In en, this message translates to:
  /// **'two against three'**
  String get motivoRecursoDoisContraTres;

  /// No description provided for @motivoRecursoTresContraQuatro.
  ///
  /// In en, this message translates to:
  /// **'three against four'**
  String get motivoRecursoTresContraQuatro;

  /// No description provided for @motivoRecursoQuialteras.
  ///
  /// In en, this message translates to:
  /// **'irregular tuplets'**
  String get motivoRecursoQuialteras;

  /// No description provided for @motivoRecursoMaosCruzadas.
  ///
  /// In en, this message translates to:
  /// **'crossed hands'**
  String get motivoRecursoMaosCruzadas;

  /// No description provided for @motivoRecursoSaltosRapidos.
  ///
  /// In en, this message translates to:
  /// **'fast leaps'**
  String get motivoRecursoSaltosRapidos;

  /// No description provided for @motivoRecursoCompassoComposto.
  ///
  /// In en, this message translates to:
  /// **'compound meter'**
  String get motivoRecursoCompassoComposto;

  /// No description provided for @motivoRecursoAcordesCromaticos.
  ///
  /// In en, this message translates to:
  /// **'chromatic chords'**
  String get motivoRecursoAcordesCromaticos;

  /// No description provided for @motivoRecursoModulacao.
  ///
  /// In en, this message translates to:
  /// **'modulation'**
  String get motivoRecursoModulacao;

  /// No description provided for @motivoRecursoNotasRepetidas.
  ///
  /// In en, this message translates to:
  /// **'repeated notes'**
  String get motivoRecursoNotasRepetidas;

  /// No description provided for @motivoRecursoTremolo.
  ///
  /// In en, this message translates to:
  /// **'tremolo'**
  String get motivoRecursoTremolo;

  /// No description provided for @motivoRecursoArpejoLargo.
  ///
  /// In en, this message translates to:
  /// **'wide arpeggio'**
  String get motivoRecursoArpejoLargo;

  /// No description provided for @motivoRecursoCadencia.
  ///
  /// In en, this message translates to:
  /// **'free cadenza'**
  String get motivoRecursoCadencia;

  /// No description provided for @motivoCarga.
  ///
  /// In en, this message translates to:
  /// **'load: {item}'**
  String motivoCarga(Object item);

  /// No description provided for @motivoCargaVelocidade.
  ///
  /// In en, this message translates to:
  /// **'fast notes'**
  String get motivoCargaVelocidade;

  /// No description provided for @motivoCargaPolifonia.
  ///
  /// In en, this message translates to:
  /// **'notes at once'**
  String get motivoCargaPolifonia;

  /// No description provided for @motivoCargaDensidade.
  ///
  /// In en, this message translates to:
  /// **'dense notes'**
  String get motivoCargaDensidade;

  /// No description provided for @motivoCargaAbertura.
  ///
  /// In en, this message translates to:
  /// **'hand span'**
  String get motivoCargaAbertura;

  /// No description provided for @motivoCargaSaltos.
  ///
  /// In en, this message translates to:
  /// **'leaps'**
  String get motivoCargaSaltos;

  /// No description provided for @motivoCargaAcidentes.
  ///
  /// In en, this message translates to:
  /// **'accidentals per bar'**
  String get motivoCargaAcidentes;

  /// No description provided for @motivoCargaArmadura.
  ///
  /// In en, this message translates to:
  /// **'key signature'**
  String get motivoCargaArmadura;

  /// No description provided for @motivoCargaLinhas.
  ///
  /// In en, this message translates to:
  /// **'ledger lines'**
  String get motivoCargaLinhas;

  /// No description provided for @motivoCargaRitmos.
  ///
  /// In en, this message translates to:
  /// **'note values'**
  String get motivoCargaRitmos;

  /// No description provided for @motivoCargaIndependencia.
  ///
  /// In en, this message translates to:
  /// **'independent hands'**
  String get motivoCargaIndependencia;

  /// No description provided for @motivoCargaVozes.
  ///
  /// In en, this message translates to:
  /// **'voices on one staff'**
  String get motivoCargaVozes;

  /// No description provided for @motivoCargaPartes.
  ///
  /// In en, this message translates to:
  /// **'voices on both staves'**
  String get motivoCargaPartes;

  /// No description provided for @motivoAbertura.
  ///
  /// In en, this message translates to:
  /// **'hand span of {n} semitones'**
  String motivoAbertura(int n);

  /// No description provided for @motivoAcordes.
  ///
  /// In en, this message translates to:
  /// **'{n} notes in one hand at once'**
  String motivoAcordes(int n);

  /// No description provided for @motivoCompasso.
  ///
  /// In en, this message translates to:
  /// **'{f} time'**
  String motivoCompasso(Object f);

  /// No description provided for @motivoArmadura.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{key with 1 accidental} other{key with {n} accidentals}}'**
  String motivoArmadura(int n);

  /// No description provided for @motivoFiguraRara.
  ///
  /// In en, this message translates to:
  /// **'rare note values'**
  String get motivoFiguraRara;

  /// No description provided for @motivoSemRecursoNovo.
  ///
  /// In en, this message translates to:
  /// **'no new feature'**
  String get motivoSemRecursoNovo;

  /// No description provided for @sobreTitulo.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get sobreTitulo;

  /// No description provided for @sobreNivelTitulo.
  ///
  /// In en, this message translates to:
  /// **'About the level'**
  String get sobreNivelTitulo;

  /// No description provided for @sobreDados.
  ///
  /// In en, this message translates to:
  /// **'Scores and data: PDMX dataset, CC BY 4.0. When sharing it, credit the dataset and the paper:'**
  String get sobreDados;

  /// No description provided for @sobreCitacao.
  ///
  /// In en, this message translates to:
  /// **'Long et al., PDMX: A Large-Scale Public Domain MusicXML Dataset for Symbolic Music Processing, arXiv:2409.10831. Zenodo, DOI 10.5281/zenodo.15571083.'**
  String get sobreCitacao;

  /// No description provided for @sobreOrigem.
  ///
  /// In en, this message translates to:
  /// **'Origin: scores from MuseScore (PDMX) and the Mutopia Project, only with free licenses. Each work shows its license and credit.'**
  String get sobreOrigem;

  /// No description provided for @sobreVersaoDados.
  ///
  /// In en, this message translates to:
  /// **'Dataset version: {versao}'**
  String sobreVersaoDados(Object versao);

  /// No description provided for @sobreVersaoApp.
  ///
  /// In en, this message translates to:
  /// **'App version: {versao}'**
  String sobreVersaoApp(Object versao);

  /// No description provided for @sobreCodigo.
  ///
  /// In en, this message translates to:
  /// **'Source code (MIT)'**
  String get sobreCodigo;

  /// No description provided for @sobreRelatorio.
  ///
  /// In en, this message translates to:
  /// **'Send diagnostic report'**
  String get sobreRelatorio;

  /// No description provided for @relTitulo.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get relTitulo;

  /// No description provided for @relCorpo.
  ///
  /// In en, this message translates to:
  /// **'The report has opening times, recent errors and the state of the screen. You choose who to send it to.'**
  String get relCorpo;

  /// No description provided for @relOQue.
  ///
  /// In en, this message translates to:
  /// **'What were you doing? (optional)'**
  String get relOQue;

  /// No description provided for @cancelar.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelar;

  /// No description provided for @enviar.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get enviar;

  /// No description provided for @relErro.
  ///
  /// In en, this message translates to:
  /// **'Could not build the report: {erro}'**
  String relErro(Object erro);

  /// No description provided for @baixadosVazio.
  ///
  /// In en, this message translates to:
  /// **'Nothing downloaded yet. Open a work and tap \"Download\".'**
  String get baixadosVazio;

  /// No description provided for @baixadosCompartilharSel.
  ///
  /// In en, this message translates to:
  /// **'Share selected'**
  String get baixadosCompartilharSel;

  /// No description provided for @baixadosTentarNovo.
  ///
  /// In en, this message translates to:
  /// **'Retry the ones with errors'**
  String get baixadosTentarNovo;

  /// No description provided for @baixadosAbrirCom.
  ///
  /// In en, this message translates to:
  /// **'Open with…'**
  String get baixadosAbrirCom;

  /// No description provided for @baixadosCompartilhar.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get baixadosCompartilhar;

  /// No description provided for @baixadosApagar.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get baixadosApagar;

  /// No description provided for @baixadosAcoes.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get baixadosAcoes;

  /// No description provided for @baixadosApagarTitulo.
  ///
  /// In en, this message translates to:
  /// **'Delete file?'**
  String get baixadosApagarTitulo;

  /// No description provided for @baixadosApagarCorpo.
  ///
  /// In en, this message translates to:
  /// **'The file leaves the app and the Download folder. You can download it again later.\n\n{nome}'**
  String baixadosApagarCorpo(Object nome);

  /// No description provided for @situacaoNaFila.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get situacaoNaFila;

  /// No description provided for @situacaoBaixando.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get situacaoBaixando;

  /// No description provided for @situacaoSalvoApp.
  ///
  /// In en, this message translates to:
  /// **'Saved in the app'**
  String get situacaoSalvoApp;

  /// No description provided for @situacaoSalvoDownload.
  ///
  /// In en, this message translates to:
  /// **'Saved in Download/Partituras Livres'**
  String get situacaoSalvoDownload;

  /// No description provided for @situacaoErro.
  ///
  /// In en, this message translates to:
  /// **'Error: {erro}'**
  String situacaoErro(Object erro);

  /// No description provided for @erroDesconhecido.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get erroDesconhecido;

  /// No description provided for @abrirNenhumApp.
  ///
  /// In en, this message translates to:
  /// **'No installed app opens this file. Install MuseScore or another editor.'**
  String get abrirNenhumApp;

  /// No description provided for @abrirSumiu.
  ///
  /// In en, this message translates to:
  /// **'The file is no longer in the app. Download it again.'**
  String get abrirSumiu;

  /// No description provided for @abrirNegado.
  ///
  /// In en, this message translates to:
  /// **'Android did not let us open the file.'**
  String get abrirNegado;

  /// No description provided for @abrirErro.
  ///
  /// In en, this message translates to:
  /// **'Could not open: {erro}'**
  String abrirErro(Object erro);

  /// No description provided for @compartilharErro.
  ///
  /// In en, this message translates to:
  /// **'Could not share: {erro}'**
  String compartilharErro(Object erro);

  /// No description provided for @compartilharMetodo.
  ///
  /// In en, this message translates to:
  /// **'Share method'**
  String get compartilharMetodo;

  /// No description provided for @baixarMetodo.
  ///
  /// In en, this message translates to:
  /// **'Download method'**
  String get baixarMetodo;

  /// No description provided for @apagarErro.
  ///
  /// In en, this message translates to:
  /// **'Could not delete: {erro}'**
  String apagarErro(Object erro);

  /// No description provided for @metodosVazio.
  ///
  /// In en, this message translates to:
  /// **'No methods in the catalog.'**
  String get metodosVazio;

  /// No description provided for @metodoLicoes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 lesson} other{{count} lessons}}'**
  String metodoLicoes(int count);

  /// No description provided for @metodoPecas.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 piece} other{{count} pieces}}'**
  String metodoPecas(int count);

  /// No description provided for @licaoLinha.
  ///
  /// In en, this message translates to:
  /// **'Lesson {licao}'**
  String licaoLinha(int licao);

  /// No description provided for @detMetodo.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get detMetodo;

  /// No description provided for @detMetodoValor.
  ///
  /// In en, this message translates to:
  /// **'{metodo}, lesson {licao}'**
  String detMetodoValor(String metodo, int licao);

  /// No description provided for @semObras.
  ///
  /// In en, this message translates to:
  /// **'No works here.'**
  String get semObras;

  /// No description provided for @verPartitura.
  ///
  /// In en, this message translates to:
  /// **'View score'**
  String get verPartitura;

  /// No description provided for @verPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get verPlay;

  /// No description provided for @verPausa.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get verPausa;

  /// No description provided for @verVoltarInicio.
  ///
  /// In en, this message translates to:
  /// **'Back to the start'**
  String get verVoltarInicio;

  /// No description provided for @verAndamento.
  ///
  /// In en, this message translates to:
  /// **'Tempo'**
  String get verAndamento;

  /// No description provided for @andamentoMenos.
  ///
  /// In en, this message translates to:
  /// **'Slower'**
  String get andamentoMenos;

  /// No description provided for @andamentoMais.
  ///
  /// In en, this message translates to:
  /// **'Faster'**
  String get andamentoMais;

  /// No description provided for @andamentoPorMinuto.
  ///
  /// In en, this message translates to:
  /// **'{n} per minute'**
  String andamentoPorMinuto(int n);

  /// No description provided for @andamentoOriginal.
  ///
  /// In en, this message translates to:
  /// **'Back to the original ({n})'**
  String andamentoOriginal(int n);

  /// No description provided for @andamentoGravar.
  ///
  /// In en, this message translates to:
  /// **'Save on this phone'**
  String get andamentoGravar;

  /// No description provided for @andamentoGravado.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get andamentoGravado;

  /// No description provided for @andamentoErro.
  ///
  /// In en, this message translates to:
  /// **'Could not save the tempo.'**
  String get andamentoErro;

  /// No description provided for @andamentoExplica.
  ///
  /// In en, this message translates to:
  /// **'The saved tempo applies to this score and goes with it when you share it or open it in another app.'**
  String get andamentoExplica;

  /// No description provided for @verCarregando.
  ///
  /// In en, this message translates to:
  /// **'Preparing the score…'**
  String get verCarregando;

  /// No description provided for @verErro.
  ///
  /// In en, this message translates to:
  /// **'This score could not be shown.'**
  String get verErro;

  /// No description provided for @verTentar.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get verTentar;

  /// No description provided for @verSemSom.
  ///
  /// In en, this message translates to:
  /// **'No sound on this device: the score moves, but there is no audio.'**
  String get verSemSom;

  /// No description provided for @verSemMusica.
  ///
  /// In en, this message translates to:
  /// **'This score has no playable music data, so it can only be read.'**
  String get verSemMusica;

  /// No description provided for @baixadosVerPartitura.
  ///
  /// In en, this message translates to:
  /// **'View score'**
  String get baixadosVerPartitura;

  /// No description provided for @sobreCreditos.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get sobreCreditos;

  /// No description provided for @sobreVerovio.
  ///
  /// In en, this message translates to:
  /// **'Engraving: Verovio 6.4.1, LGPL-3.0, through the verovio_flutter_bridge fork.'**
  String get sobreVerovio;

  /// No description provided for @sobreZywny.
  ///
  /// In en, this message translates to:
  /// **'Rendering and sound: zywny-comum, BSD 2-Clause (mkanada).'**
  String get sobreZywny;

  /// No description provided for @sobreSoundFont.
  ///
  /// In en, this message translates to:
  /// **'Sound: SoundFont TimGM6mb, GPL-2.0 (Tim Brechbill and David Bolton).'**
  String get sobreSoundFont;

  /// No description provided for @sobreMutopia.
  ///
  /// In en, this message translates to:
  /// **'Scores from the Mutopia Project, with the license and credit of each work.'**
  String get sobreMutopia;

  /// No description provided for @sobrePianoMidi.
  ///
  /// In en, this message translates to:
  /// **'Piano scores generated automatically from the MIDI files of Bernd Krueger (piano-midi.de), CC BY-SA 3.0 DE license. They may have spelling or rhythm errors.'**
  String get sobrePianoMidi;

  /// No description provided for @sobreInstitutoChopin.
  ///
  /// In en, this message translates to:
  /// **'Chopin first editions and Polish piano music: digital scores by the Fryderyk Chopin Institute (chopinscores.org and polishscores.org), CC BY 4.0 license, converted from Humdrum to MusicXML.'**
  String get sobreInstitutoChopin;

  /// No description provided for @verPagina.
  ///
  /// In en, this message translates to:
  /// **'Page {atual} of {total}'**
  String verPagina(Object atual, Object total);

  /// No description provided for @verPaginaAnterior.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get verPaginaAnterior;

  /// No description provided for @verProximaPagina.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get verProximaPagina;

  /// No description provided for @sobreAbrirCodigo.
  ///
  /// In en, this message translates to:
  /// **'View the code on GitHub'**
  String get sobreAbrirCodigo;

  /// No description provided for @maisOpcoes.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get maisOpcoes;

  /// No description provided for @verFechar.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get verFechar;

  /// No description provided for @inicioErroTitulo.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download the catalog'**
  String get inicioErroTitulo;

  /// No description provided for @inicioSemRede.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check Wi-Fi or mobile data and try again.'**
  String get inicioSemRede;

  /// No description provided for @inicioErroOutro.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while preparing the catalog. Try again; if it keeps happening, send the report from the About screen.'**
  String get inicioErroOutro;

  /// No description provided for @detAbrirPagina.
  ///
  /// In en, this message translates to:
  /// **'Open the piece\'s page'**
  String get detAbrirPagina;

  /// No description provided for @chipNivel.
  ///
  /// In en, this message translates to:
  /// **'Level {min}–{max}'**
  String chipNivel(int min, int max);

  /// No description provided for @chipAvaliacao.
  ///
  /// In en, this message translates to:
  /// **'Rating {nota}+'**
  String chipAvaliacao(String nota);

  /// No description provided for @chipComDuplicatas.
  ///
  /// In en, this message translates to:
  /// **'With duplicates'**
  String get chipComDuplicatas;

  /// No description provided for @buscaSugestoes.
  ///
  /// In en, this message translates to:
  /// **'Try:'**
  String get buscaSugestoes;

  /// No description provided for @buscaSugestaoMinueto.
  ///
  /// In en, this message translates to:
  /// **'Minuet'**
  String get buscaSugestaoMinueto;

  /// No description provided for @baixadosSecaoFila.
  ///
  /// In en, this message translates to:
  /// **'To download'**
  String get baixadosSecaoFila;

  /// No description provided for @baixadosSecaoErro.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get baixadosSecaoErro;

  /// No description provided for @baixadosSecaoSalvos.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get baixadosSecaoSalvos;

  /// No description provided for @ajustesTema.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get ajustesTema;

  /// No description provided for @ajustesTemaSistema.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get ajustesTemaSistema;

  /// No description provided for @ajustesTemaClaro.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get ajustesTemaClaro;

  /// No description provided for @ajustesTemaEscuro.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get ajustesTemaEscuro;

  /// No description provided for @semelhantesTitulo.
  ///
  /// In en, this message translates to:
  /// **'Similar scores'**
  String get semelhantesTitulo;

  /// No description provided for @semelhantesExplica.
  ///
  /// In en, this message translates to:
  /// **'How much of the melody they share. It may be another version of this piece.'**
  String get semelhantesExplica;

  /// No description provided for @semelhantesVerTodas.
  ///
  /// In en, this message translates to:
  /// **'See all ({n})'**
  String semelhantesVerTodas(int n);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
