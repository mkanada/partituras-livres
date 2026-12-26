// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Partituras Livres';

  @override
  String get navComposers => 'Composers';

  @override
  String get navComposersAba => 'Composers';

  @override
  String get navLevels => 'Levels';

  @override
  String get navMethods => 'Methods';

  @override
  String get navSearch => 'Search';

  @override
  String get navDownloads => 'Downloads';

  @override
  String get inicioTitulo => 'Getting the catalog ready';

  @override
  String get inicioExplica =>
      'The catalog lists the piano scores and their levels. It is downloaded once, about 40 MB, and only updated when there is a new version. Wi-Fi is recommended.';

  @override
  String get inicioPreparando => 'Checking the catalog…';

  @override
  String inicioBaixando(Object recebido, Object total) {
    return 'Downloading the catalog: $recebido of $total';
  }

  @override
  String inicioAtualizando(Object recebido, Object total) {
    return 'Updating the catalog: $recebido of $total';
  }

  @override
  String inicioErro(Object detalhe) {
    return 'Could not open the catalog: $detalhe';
  }

  @override
  String get tentarDeNovo => 'Try again';

  @override
  String cabecalhoResumo(int obras, int compositores) {
    return '$obras works • $compositores composers';
  }

  @override
  String get catalogoAtualizado => 'Catalog updated.';

  @override
  String get compFiltrar => 'Filter composer…';

  @override
  String get compOrdenarNome => 'Sort A–Z';

  @override
  String get compOrdenarContagem => 'Sort by number of works';

  @override
  String get compDesconhecido => 'Unknown';

  @override
  String obrasCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count works',
      one: '1 work',
    );
    return '$_temp0';
  }

  @override
  String get niveisExplica =>
      'The level goes from 1 to 100. It is an automatic estimate of how hard a piece is to read at sight: close levels mean similar difficulty, and 1 is the easiest.';

  @override
  String fase(int n) {
    return 'Phase $n';
  }

  @override
  String faixaNiveis(int min, int max) {
    return 'Levels $min to $max';
  }

  @override
  String get buscaDica => 'Piece, title, composer or artist';

  @override
  String get buscaInicio =>
      'Type to search by piece, title, composer or artist.';

  @override
  String buscaVazia(Object termo) {
    return 'No results for \"$termo\".';
  }

  @override
  String buscaResultados(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get buscar => 'Search';

  @override
  String get filtrosTitulo => 'Filters';

  @override
  String get filtrosNivel => 'Level';

  @override
  String filtrosFaixa(int min, int max) {
    return 'From $min to $max';
  }

  @override
  String get filtrosSemDuplicatas => 'Hide duplicates';

  @override
  String get filtrosEstrelas => 'Minimum rating';

  @override
  String get filtrosEstrelasQualquer => 'Any rating';

  @override
  String filtrosEstrelasMin(String nota) {
    return '$nota stars or more';
  }

  @override
  String get filtrosOrigem => 'Source';

  @override
  String get filtrosOrigemTodas => 'All';

  @override
  String get filtrosOrigemPdmx => 'PDMX (MuseScore)';

  @override
  String get filtrosOrigemMutopia => 'Mutopia';

  @override
  String get filtrosOrigemPianoMidi => 'piano-midi.de';

  @override
  String get filtrosOrigemInstitutoChopin => 'Chopin Institute';

  @override
  String get filtrosEstrelasDica =>
      'Works without a rating are hidden when there is a minimum';

  @override
  String get ajustesTitulo => 'Settings';

  @override
  String get ajustesPasta => 'Folder for scores';

  @override
  String get ajustesPastaPadrao => 'Download/Partituras Livres (default)';

  @override
  String get ajustesPastaExplica =>
      'Downloads are copied to this folder. Files already saved stay where they are.';

  @override
  String get ajustesEscolher => 'Choose';

  @override
  String get ajustesUsarPadrao => 'Use default';

  @override
  String get ajustesSoundFont => 'SoundFont';

  @override
  String get ajustesSoundFontPadrao => 'TimGM6mb (built into the app)';

  @override
  String get ajustesSoundFontPropria => 'Your own .sf2 file';

  @override
  String get ajustesSoundFontExplica => 'Applies to the next scores you open.';

  @override
  String get ajustesErroEscolha => 'Could not open the file picker.';

  @override
  String get ajustesErroSoundFont =>
      'This file is not a valid SoundFont (.sf2).';

  @override
  String get ajustesErroGravar => 'Could not save the change.';

  @override
  String get filtrosSemDuplicatasDica => 'Shows one copy of each piece';

  @override
  String get filtrosOrdem => 'Sort by';

  @override
  String get ordemPadrao => 'Default';

  @override
  String get ordemNome => 'Name';

  @override
  String get ordemNivel => 'Level';

  @override
  String get ordemPopularidade => 'Popularity';

  @override
  String get ordemNota => 'Rating';

  @override
  String get filtrosLimpar => 'Clear';

  @override
  String get filtrosPronto => 'Done';

  @override
  String get filtrosAtivos => 'Filters on';

  @override
  String get obrasFiltrar => 'Filter works by title…';

  @override
  String get carregarMais => 'Load more';

  @override
  String nivelLinha(int nivel) {
    return 'Level $nivel';
  }

  @override
  String get semNivel => 'No level';

  @override
  String get baixadaMarca => 'downloaded';

  @override
  String get baixarRapido => 'Download';

  @override
  String get jaNaFila => 'This work is already in downloads.';

  @override
  String baixandoObra(Object titulo) {
    return 'Downloading $titulo…';
  }

  @override
  String baixarErro(Object erro) {
    return 'Could not download: $erro';
  }

  @override
  String salvasAtualizadas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloaded scores were updated to the corrected version',
      one: '1 downloaded score was updated to the corrected version',
    );
    return '$_temp0';
  }

  @override
  String baixarObrasN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count works sent to downloads',
      one: '1 work sent to downloads',
    );
    return '$_temp0';
  }

  @override
  String get baixarNadaNovo =>
      'Nothing new: these works were already in downloads.';

  @override
  String selecionadas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get cancelarSelecao => 'Cancel selection';

  @override
  String baixarN(int count) {
    return 'Download $count';
  }

  @override
  String get selecionarDica => 'Long press a work to select several.';

  @override
  String get formatoMxl => 'MXL';

  @override
  String get formatoMidi => 'MIDI';

  @override
  String get detCompositor => 'Composer';

  @override
  String get detTitulo => 'Title';

  @override
  String get detArtista => 'Artist';

  @override
  String get detGenero => 'Genre';

  @override
  String get detVisualizacoes => 'Views (PDMX)';

  @override
  String get detNota => 'Rating';

  @override
  String get detLicenca => 'License';

  @override
  String get detFormatos => 'Formats';

  @override
  String get detNivel => 'Level';

  @override
  String detNivelValor(int nivel, int fase) {
    return '$nivel of 100 (phase $fase)';
  }

  @override
  String get detPorque => 'Why it has this level';

  @override
  String get detSemMotivo => 'No details.';

  @override
  String get detJaBaixada => 'Already downloaded';

  @override
  String get detBaixarMxl => 'Download MXL';

  @override
  String get detSemArquivo => 'No file in this format.';

  @override
  String get licPublicDomain => 'Public domain';

  @override
  String get licCc0 => 'CC0 1.0 (public domain dedication)';

  @override
  String licCcBy(String versao) {
    return 'Creative Commons Attribution $versao';
  }

  @override
  String licCcBySa(String versao) {
    return 'Creative Commons Attribution-ShareAlike $versao';
  }

  @override
  String licCcBySaDe(Object versao) {
    return 'Creative Commons Attribution-ShareAlike $versao Germany';
  }

  @override
  String get detOrigem => 'Source';

  @override
  String get detCredito => 'Credit';

  @override
  String get detLinkPeca => 'Piece page';

  @override
  String get motivoRecursoLinhasSuplementares => 'ledger lines';

  @override
  String get motivoRecursoAcidentes => 'accidentals';

  @override
  String get motivoRecursoTomMenor => 'minor key';

  @override
  String get motivoRecursoLigaduras => 'ties';

  @override
  String get motivoRecursoTercinas => 'triplets';

  @override
  String get motivoRecursoNotasDuplas => 'double notes';

  @override
  String get motivoRecursoOitavas => 'octaves';

  @override
  String get motivoRecursoAcordes4 => 'four-note chords';

  @override
  String get motivoRecursoDuasVozes => 'two voices in one staff';

  @override
  String get motivoRecursoContraponto => 'counterpoint';

  @override
  String get motivoRecursoArticulacao => 'articulation';

  @override
  String get motivoRecursoDinamica => 'dynamics';

  @override
  String get motivoRecursoPedal => 'pedal';

  @override
  String get motivoRecursoOrnamentos => 'ornaments';

  @override
  String get motivoRecursoApojaturas => 'grace notes';

  @override
  String get motivoRecursoMudancaClave => 'clef change';

  @override
  String get motivoRecursoOitavaNaPauta => 'octave shift';

  @override
  String get motivoRecursoFusas => 'thirty-second notes';

  @override
  String get motivoRecursoDoisContraTres => 'two against three';

  @override
  String get motivoRecursoTresContraQuatro => 'three against four';

  @override
  String get motivoRecursoQuialteras => 'irregular tuplets';

  @override
  String get motivoRecursoMaosCruzadas => 'crossed hands';

  @override
  String get motivoRecursoSaltosRapidos => 'fast leaps';

  @override
  String get motivoRecursoCompassoComposto => 'compound meter';

  @override
  String get motivoRecursoAcordesCromaticos => 'chromatic chords';

  @override
  String get motivoRecursoModulacao => 'modulation';

  @override
  String get motivoRecursoNotasRepetidas => 'repeated notes';

  @override
  String get motivoRecursoTremolo => 'tremolo';

  @override
  String get motivoRecursoArpejoLargo => 'wide arpeggio';

  @override
  String get motivoRecursoCadencia => 'free cadenza';

  @override
  String motivoCarga(Object item) {
    return 'load: $item';
  }

  @override
  String get motivoCargaVelocidade => 'fast notes';

  @override
  String get motivoCargaPolifonia => 'notes at once';

  @override
  String get motivoCargaDensidade => 'dense notes';

  @override
  String get motivoCargaAbertura => 'hand span';

  @override
  String get motivoCargaSaltos => 'leaps';

  @override
  String get motivoCargaAcidentes => 'accidentals per bar';

  @override
  String get motivoCargaArmadura => 'key signature';

  @override
  String get motivoCargaLinhas => 'ledger lines';

  @override
  String get motivoCargaRitmos => 'note values';

  @override
  String get motivoCargaIndependencia => 'independent hands';

  @override
  String get motivoCargaVozes => 'voices on one staff';

  @override
  String get motivoCargaPartes => 'voices on both staves';

  @override
  String motivoAbertura(int n) {
    return 'hand span of $n semitones';
  }

  @override
  String motivoAcordes(int n) {
    return '$n notes in one hand at once';
  }

  @override
  String motivoCompasso(Object f) {
    return '$f time';
  }

  @override
  String motivoArmadura(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'key with $n accidentals',
      one: 'key with 1 accidental',
    );
    return '$_temp0';
  }

  @override
  String get motivoFiguraRara => 'rare note values';

  @override
  String get motivoSemRecursoNovo => 'no new feature';

  @override
  String get sobreTitulo => 'About';

  @override
  String get sobreNivelTitulo => 'About the level';

  @override
  String get sobreDados =>
      'Scores and data: PDMX dataset, CC BY 4.0. When sharing it, credit the dataset and the paper:';

  @override
  String get sobreCitacao =>
      'Long et al., PDMX: A Large-Scale Public Domain MusicXML Dataset for Symbolic Music Processing, arXiv:2409.10831. Zenodo, DOI 10.5281/zenodo.15571083.';

  @override
  String get sobreOrigem =>
      'Origin: scores from MuseScore (PDMX) and the Mutopia Project, only with free licenses. Each work shows its license and credit.';

  @override
  String sobreVersaoDados(Object versao) {
    return 'Dataset version: $versao';
  }

  @override
  String sobreVersaoApp(Object versao) {
    return 'App version: $versao';
  }

  @override
  String get sobreCodigo => 'Source code (MIT)';

  @override
  String get sobreRelatorio => 'Send diagnostic report';

  @override
  String get relTitulo => 'Send report';

  @override
  String get relCorpo =>
      'The report has opening times, recent errors and the state of the screen. You choose who to send it to.';

  @override
  String get relOQue => 'What were you doing? (optional)';

  @override
  String get cancelar => 'Cancel';

  @override
  String get enviar => 'Send';

  @override
  String relErro(Object erro) {
    return 'Could not build the report: $erro';
  }

  @override
  String get baixadosVazio =>
      'Nothing downloaded yet. Open a work and tap \"Download\".';

  @override
  String get baixadosCompartilharSel => 'Share selected';

  @override
  String get baixadosTentarNovo => 'Retry the ones with errors';

  @override
  String get baixadosAbrirCom => 'Open with…';

  @override
  String get baixadosCompartilhar => 'Share';

  @override
  String get baixadosApagar => 'Delete';

  @override
  String get baixadosAcoes => 'Actions';

  @override
  String get baixadosApagarTitulo => 'Delete file?';

  @override
  String baixadosApagarCorpo(Object nome) {
    return 'The file leaves the app and the Download folder. You can download it again later.\n\n$nome';
  }

  @override
  String get situacaoNaFila => 'Queued';

  @override
  String get situacaoBaixando => 'Downloading…';

  @override
  String get situacaoSalvoApp => 'Saved in the app';

  @override
  String get situacaoSalvoDownload => 'Saved in Download/Partituras Livres';

  @override
  String situacaoErro(Object erro) {
    return 'Error: $erro';
  }

  @override
  String get erroDesconhecido => 'unknown';

  @override
  String get abrirNenhumApp =>
      'No installed app opens this file. Install MuseScore or another editor.';

  @override
  String get abrirSumiu =>
      'The file is no longer in the app. Download it again.';

  @override
  String get abrirNegado => 'Android did not let us open the file.';

  @override
  String abrirErro(Object erro) {
    return 'Could not open: $erro';
  }

  @override
  String compartilharErro(Object erro) {
    return 'Could not share: $erro';
  }

  @override
  String get compartilharMetodo => 'Share method';

  @override
  String get baixarMetodo => 'Download method';

  @override
  String apagarErro(Object erro) {
    return 'Could not delete: $erro';
  }

  @override
  String get metodosVazio => 'No methods in the catalog.';

  @override
  String metodoLicoes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lessons',
      one: '1 lesson',
    );
    return '$_temp0';
  }

  @override
  String metodoPecas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pieces',
      one: '1 piece',
    );
    return '$_temp0';
  }

  @override
  String licaoLinha(int licao) {
    return 'Lesson $licao';
  }

  @override
  String get detMetodo => 'Method';

  @override
  String detMetodoValor(String metodo, int licao) {
    return '$metodo, lesson $licao';
  }

  @override
  String get semObras => 'No works here.';

  @override
  String get verPartitura => 'View score';

  @override
  String get verPlay => 'Play';

  @override
  String get verPausa => 'Pause';

  @override
  String get verVoltarInicio => 'Back to the start';

  @override
  String get verAndamento => 'Tempo';

  @override
  String get andamentoMenos => 'Slower';

  @override
  String get andamentoMais => 'Faster';

  @override
  String andamentoPorMinuto(int n) {
    return '$n per minute';
  }

  @override
  String andamentoOriginal(int n) {
    return 'Back to the original ($n)';
  }

  @override
  String get andamentoGravar => 'Save on this phone';

  @override
  String get andamentoGravado => 'Saved';

  @override
  String get andamentoErro => 'Could not save the tempo.';

  @override
  String get andamentoExplica =>
      'The saved tempo applies to this score and goes with it when you share it or open it in another app.';

  @override
  String get verCarregando => 'Preparing the score…';

  @override
  String get verErro => 'This score could not be shown.';

  @override
  String get verTentar => 'Try again';

  @override
  String get verSemSom =>
      'No sound on this device: the score moves, but there is no audio.';

  @override
  String get verSemMusica =>
      'This score has no playable music data, so it can only be read.';

  @override
  String get baixadosVerPartitura => 'View score';

  @override
  String get sobreCreditos => 'Credits';

  @override
  String get sobreVerovio =>
      'Engraving: Verovio 6.4.1, LGPL-3.0, through the verovio_flutter_bridge fork.';

  @override
  String get sobreZywny =>
      'Rendering and sound: zywny-comum, BSD 2-Clause (mkanada).';

  @override
  String get sobreSoundFont =>
      'Sound: SoundFont TimGM6mb, GPL-2.0 (Tim Brechbill and David Bolton).';

  @override
  String get sobreMutopia =>
      'Scores from the Mutopia Project, with the license and credit of each work.';

  @override
  String get sobrePianoMidi =>
      'Piano scores generated automatically from the MIDI files of Bernd Krueger (piano-midi.de), CC BY-SA 3.0 DE license. They may have spelling or rhythm errors.';

  @override
  String get sobreInstitutoChopin =>
      'Chopin first editions and Polish piano music: digital scores by the Fryderyk Chopin Institute (chopinscores.org and polishscores.org), CC BY 4.0 license, converted from Humdrum to MusicXML.';

  @override
  String verPagina(Object atual, Object total) {
    return 'Page $atual of $total';
  }

  @override
  String get verPaginaAnterior => 'Previous page';

  @override
  String get verProximaPagina => 'Next page';

  @override
  String get sobreAbrirCodigo => 'View the code on GitHub';

  @override
  String get maisOpcoes => 'More options';

  @override
  String get verFechar => 'Close';

  @override
  String get inicioErroTitulo => 'Couldn\'t download the catalog';

  @override
  String get inicioSemRede =>
      'No internet connection. Check Wi-Fi or mobile data and try again.';

  @override
  String get inicioErroOutro =>
      'Something went wrong while preparing the catalog. Try again; if it keeps happening, send the report from the About screen.';

  @override
  String get detAbrirPagina => 'Open the piece\'s page';

  @override
  String chipNivel(int min, int max) {
    return 'Level $min–$max';
  }

  @override
  String chipAvaliacao(String nota) {
    return 'Rating $nota+';
  }

  @override
  String get chipComDuplicatas => 'With duplicates';

  @override
  String get buscaSugestoes => 'Try:';

  @override
  String get buscaSugestaoMinueto => 'Minuet';

  @override
  String get baixadosSecaoFila => 'To download';

  @override
  String get baixadosSecaoErro => 'Failed';

  @override
  String get baixadosSecaoSalvos => 'Saved';

  @override
  String get ajustesTema => 'Theme';

  @override
  String get ajustesTemaSistema => 'System';

  @override
  String get ajustesTemaClaro => 'Light';

  @override
  String get ajustesTemaEscuro => 'Dark';

  @override
  String get semelhantesTitulo => 'Similar scores';

  @override
  String get semelhantesExplica =>
      'How much of the melody they share. It may be another version of this piece.';

  @override
  String semelhantesVerTodas(int n) {
    return 'See all ($n)';
  }
}
