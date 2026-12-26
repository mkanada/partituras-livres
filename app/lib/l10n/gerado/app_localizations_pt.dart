// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Partituras Livres';

  @override
  String get navComposers => 'Compositores';

  @override
  String get navComposersAba => 'Autores';

  @override
  String get navLevels => 'Níveis';

  @override
  String get navMethods => 'Métodos';

  @override
  String get navSearch => 'Buscar';

  @override
  String get navDownloads => 'Baixados';

  @override
  String get inicioTitulo => 'Preparando o catálogo';

  @override
  String get inicioExplica =>
      'O catálogo lista as partituras de piano e os níveis. Ele é baixado uma vez, cerca de 40 MB, e só é atualizado quando sai versão nova. Recomendamos o Wi-Fi.';

  @override
  String get inicioPreparando => 'Verificando o catálogo...';

  @override
  String inicioBaixando(Object recebido, Object total) {
    return 'Baixando o catálogo: $recebido de $total';
  }

  @override
  String inicioAtualizando(Object recebido, Object total) {
    return 'Atualizando o catálogo: $recebido de $total';
  }

  @override
  String inicioErro(Object detalhe) {
    return 'Não foi possível abrir o catálogo: $detalhe';
  }

  @override
  String get tentarDeNovo => 'Tentar de novo';

  @override
  String cabecalhoResumo(int obras, int compositores) {
    return '$obras obras • $compositores compositores';
  }

  @override
  String get catalogoAtualizado => 'Catálogo atualizado.';

  @override
  String get compFiltrar => 'Filtrar compositor...';

  @override
  String get compOrdenarNome => 'Ordenar A–Z';

  @override
  String get compOrdenarContagem => 'Ordenar por nº de obras';

  @override
  String get compDesconhecido => 'Desconhecido';

  @override
  String obrasCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count obras',
      one: '1 obra',
    );
    return '$_temp0';
  }

  @override
  String get niveisExplica =>
      'O nível vai de 1 a 100. É uma estimativa automática de quão difícil é ler a obra à primeira vista: níveis próximos têm dificuldade parecida, e o 1 é o mais fácil.';

  @override
  String fase(int n) {
    return 'Fase $n';
  }

  @override
  String faixaNiveis(int min, int max) {
    return 'Níveis $min a $max';
  }

  @override
  String get buscaDica => 'Música, título, compositor ou artista';

  @override
  String get buscaInicio =>
      'Digite para buscar por música, título, compositor ou artista.';

  @override
  String buscaVazia(Object termo) {
    return 'Nenhum resultado para \"$termo\".';
  }

  @override
  String buscaResultados(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count resultados',
      one: '1 resultado',
    );
    return '$_temp0';
  }

  @override
  String get buscar => 'Buscar';

  @override
  String get filtrosTitulo => 'Filtros';

  @override
  String get filtrosNivel => 'Nível';

  @override
  String filtrosFaixa(int min, int max) {
    return 'De $min a $max';
  }

  @override
  String get filtrosSemDuplicatas => 'Sem duplicatas';

  @override
  String get filtrosEstrelas => 'Avaliação mínima';

  @override
  String get filtrosEstrelasQualquer => 'Qualquer avaliação';

  @override
  String filtrosEstrelasMin(String nota) {
    return '$nota estrelas ou mais';
  }

  @override
  String get filtrosOrigem => 'Origem';

  @override
  String get filtrosOrigemTodas => 'Todas';

  @override
  String get filtrosOrigemPdmx => 'PDMX (MuseScore)';

  @override
  String get filtrosOrigemMutopia => 'Mutopia';

  @override
  String get filtrosOrigemPianoMidi => 'piano-midi.de';

  @override
  String get filtrosOrigemInstitutoChopin => 'Instituto Chopin';

  @override
  String get filtrosEstrelasDica =>
      'Obras sem avaliação somem quando há um mínimo';

  @override
  String get ajustesTitulo => 'Ajustes';

  @override
  String get ajustesPasta => 'Pasta das partituras';

  @override
  String get ajustesPastaPadrao => 'Download/Partituras Livres (padrão)';

  @override
  String get ajustesPastaExplica =>
      'Os downloads são copiados para esta pasta. Os arquivos já salvos ficam onde estão.';

  @override
  String get ajustesEscolher => 'Escolher';

  @override
  String get ajustesUsarPadrao => 'Usar o padrão';

  @override
  String get ajustesSoundFont => 'SoundFont';

  @override
  String get ajustesSoundFontPadrao => 'TimGM6mb (embutida no app)';

  @override
  String get ajustesSoundFontPropria => 'Arquivo .sf2 próprio';

  @override
  String get ajustesSoundFontExplica =>
      'Vale para as próximas partituras que você abrir.';

  @override
  String get ajustesErroEscolha => 'Não consegui abrir o seletor de arquivos.';

  @override
  String get ajustesErroSoundFont =>
      'Este arquivo não é uma SoundFont (.sf2) válida.';

  @override
  String get ajustesErroGravar => 'Não consegui salvar a alteração.';

  @override
  String get filtrosSemDuplicatasDica => 'Mostra uma cópia de cada obra';

  @override
  String get filtrosOrdem => 'Ordenar por';

  @override
  String get ordemPadrao => 'Padrão';

  @override
  String get ordemNome => 'Nome';

  @override
  String get ordemNivel => 'Nível';

  @override
  String get ordemPopularidade => 'Popularidade';

  @override
  String get ordemNota => 'Avaliação';

  @override
  String get filtrosLimpar => 'Limpar';

  @override
  String get filtrosPronto => 'Pronto';

  @override
  String get filtrosAtivos => 'Filtros ativos';

  @override
  String get obrasFiltrar => 'Filtrar obra pelo título...';

  @override
  String get carregarMais => 'Carregar mais';

  @override
  String nivelLinha(int nivel) {
    return 'Nível $nivel';
  }

  @override
  String get semNivel => 'Sem nível';

  @override
  String get baixadaMarca => 'baixada';

  @override
  String get baixarRapido => 'Baixar';

  @override
  String get jaNaFila => 'Esta obra já está nos downloads.';

  @override
  String baixandoObra(Object titulo) {
    return 'Baixando $titulo...';
  }

  @override
  String baixarErro(Object erro) {
    return 'Não foi possível baixar: $erro';
  }

  @override
  String salvasAtualizadas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count partituras baixadas foram atualizadas para a versão corrigida',
      one: '1 partitura baixada foi atualizada para a versão corrigida',
    );
    return '$_temp0';
  }

  @override
  String baixarObrasN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count obras foram para os downloads',
      one: '1 obra foi para os downloads',
    );
    return '$_temp0';
  }

  @override
  String get baixarNadaNovo =>
      'Nada novo: essas obras já estavam nos downloads.';

  @override
  String selecionadas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selecionadas',
      one: '1 selecionada',
    );
    return '$_temp0';
  }

  @override
  String get cancelarSelecao => 'Cancelar seleção';

  @override
  String baixarN(int count) {
    return 'Baixar $count';
  }

  @override
  String get selecionarDica => 'Toque longo numa obra para selecionar várias.';

  @override
  String get formatoMxl => 'MXL';

  @override
  String get formatoMidi => 'MIDI';

  @override
  String get detCompositor => 'Compositor';

  @override
  String get detTitulo => 'Título';

  @override
  String get detArtista => 'Artista';

  @override
  String get detGenero => 'Gênero';

  @override
  String get detVisualizacoes => 'Visualizações (PDMX)';

  @override
  String get detNota => 'Avaliação';

  @override
  String get detLicenca => 'Licença';

  @override
  String get detFormatos => 'Formatos';

  @override
  String get detNivel => 'Nível';

  @override
  String detNivelValor(int nivel, int fase) {
    return '$nivel de 100 (fase $fase)';
  }

  @override
  String get detPorque => 'Por que tem este nível';

  @override
  String get detSemMotivo => 'Sem detalhes.';

  @override
  String get detJaBaixada => 'Já baixada';

  @override
  String get detBaixarMxl => 'Baixar MXL';

  @override
  String get detSemArquivo => 'Sem arquivo neste formato.';

  @override
  String get licPublicDomain => 'Domínio público';

  @override
  String get licCc0 => 'CC0 1.0 (dedicação ao domínio público)';

  @override
  String licCcBy(String versao) {
    return 'Creative Commons Atribuição $versao';
  }

  @override
  String licCcBySa(String versao) {
    return 'Creative Commons Atribuição-CompartilhaIgual $versao';
  }

  @override
  String licCcBySaDe(Object versao) {
    return 'Creative Commons Atribuição-CompartilhaIgual $versao Alemanha';
  }

  @override
  String get detOrigem => 'Origem';

  @override
  String get detCredito => 'Crédito';

  @override
  String get detLinkPeca => 'Página da peça';

  @override
  String get motivoRecursoLinhasSuplementares => 'linhas suplementares';

  @override
  String get motivoRecursoAcidentes => 'acidentes';

  @override
  String get motivoRecursoTomMenor => 'tom menor';

  @override
  String get motivoRecursoLigaduras => 'ligaduras de valor';

  @override
  String get motivoRecursoTercinas => 'tercinas';

  @override
  String get motivoRecursoNotasDuplas => 'notas duplas';

  @override
  String get motivoRecursoOitavas => 'oitavas';

  @override
  String get motivoRecursoAcordes4 => 'acordes de quatro notas';

  @override
  String get motivoRecursoDuasVozes => 'duas vozes numa pauta';

  @override
  String get motivoRecursoContraponto => 'contraponto';

  @override
  String get motivoRecursoArticulacao => 'articulação';

  @override
  String get motivoRecursoDinamica => 'dinâmica';

  @override
  String get motivoRecursoPedal => 'pedal';

  @override
  String get motivoRecursoOrnamentos => 'ornamentos';

  @override
  String get motivoRecursoApojaturas => 'apojaturas';

  @override
  String get motivoRecursoMudancaClave => 'mudança de clave';

  @override
  String get motivoRecursoOitavaNaPauta => 'oitava na pauta';

  @override
  String get motivoRecursoFusas => 'fusas';

  @override
  String get motivoRecursoDoisContraTres => 'dois contra três';

  @override
  String get motivoRecursoTresContraQuatro => 'três contra quatro';

  @override
  String get motivoRecursoQuialteras => 'quiálteras';

  @override
  String get motivoRecursoMaosCruzadas => 'mãos cruzadas';

  @override
  String get motivoRecursoSaltosRapidos => 'saltos rápidos';

  @override
  String get motivoRecursoCompassoComposto => 'compasso composto';

  @override
  String get motivoRecursoAcordesCromaticos => 'acordes cromáticos';

  @override
  String get motivoRecursoModulacao => 'modulação';

  @override
  String get motivoRecursoNotasRepetidas => 'notas repetidas';

  @override
  String get motivoRecursoTremolo => 'trêmolo';

  @override
  String get motivoRecursoArpejoLargo => 'arpejo largo';

  @override
  String get motivoRecursoCadencia => 'cadência livre';

  @override
  String motivoCarga(Object item) {
    return 'carga: $item';
  }

  @override
  String get motivoCargaVelocidade => 'notas por segundo';

  @override
  String get motivoCargaPolifonia => 'notas ao mesmo tempo';

  @override
  String get motivoCargaDensidade => 'notas juntas';

  @override
  String get motivoCargaAbertura => 'abertura da mão';

  @override
  String get motivoCargaSaltos => 'saltos';

  @override
  String get motivoCargaAcidentes => 'acidentes por compasso';

  @override
  String get motivoCargaArmadura => 'armadura';

  @override
  String get motivoCargaLinhas => 'linhas suplementares';

  @override
  String get motivoCargaRitmos => 'figuras diferentes';

  @override
  String get motivoCargaIndependencia => 'mãos independentes';

  @override
  String get motivoCargaVozes => 'vozes numa pauta';

  @override
  String get motivoCargaPartes => 'vozes nas duas pautas';

  @override
  String motivoAbertura(int n) {
    return 'abertura de $n semitons';
  }

  @override
  String motivoAcordes(int n) {
    return '$n notas numa mão ao mesmo tempo';
  }

  @override
  String motivoCompasso(Object f) {
    return 'compasso $f';
  }

  @override
  String motivoArmadura(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'armadura de $n alterações',
      one: 'armadura de 1 alteração',
    );
    return '$_temp0';
  }

  @override
  String get motivoFiguraRara => 'figuras raras';

  @override
  String get motivoSemRecursoNovo => 'sem recurso novo';

  @override
  String get sobreTitulo => 'Sobre';

  @override
  String get sobreNivelTitulo => 'Sobre o nível';

  @override
  String get sobreDados =>
      'Partituras e dados: acervo PDMX, CC BY 4.0. Ao redistribuir, dê crédito ao dataset e ao artigo:';

  @override
  String get sobreCitacao =>
      'Long et al., PDMX: A Large-Scale Public Domain MusicXML Dataset for Symbolic Music Processing, arXiv:2409.10831. Zenodo, DOI 10.5281/zenodo.15571083.';

  @override
  String get sobreOrigem =>
      'Origem: partituras do MuseScore (PDMX) e do Mutopia Project, só com licenças livres. Cada obra mostra a licença e o crédito.';

  @override
  String sobreVersaoDados(Object versao) {
    return 'Versão dos dados: $versao';
  }

  @override
  String sobreVersaoApp(Object versao) {
    return 'Versão do app: $versao';
  }

  @override
  String get sobreCodigo => 'Código-fonte (MIT)';

  @override
  String get sobreRelatorio => 'Enviar relatório de diagnóstico';

  @override
  String get relTitulo => 'Enviar relatório';

  @override
  String get relCorpo =>
      'O relatório traz os tempos de abertura, erros recentes e o estado da tela. Você escolhe para quem enviar.';

  @override
  String get relOQue => 'O que você estava fazendo? (opcional)';

  @override
  String get cancelar => 'Cancelar';

  @override
  String get enviar => 'Enviar';

  @override
  String relErro(Object erro) {
    return 'Não foi possível montar o relatório: $erro';
  }

  @override
  String get baixadosVazio =>
      'Nada baixado ainda. Abra uma obra e toque em \"Baixar\".';

  @override
  String get baixadosCompartilharSel => 'Compartilhar selecionados';

  @override
  String get baixadosTentarNovo => 'Tentar de novo os que deram erro';

  @override
  String get baixadosAbrirCom => 'Abrir com…';

  @override
  String get baixadosCompartilhar => 'Compartilhar';

  @override
  String get baixadosApagar => 'Apagar';

  @override
  String get baixadosAcoes => 'Ações';

  @override
  String get baixadosApagarTitulo => 'Apagar arquivo?';

  @override
  String baixadosApagarCorpo(Object nome) {
    return 'O arquivo sai do app e da pasta Download. Dá para baixar de novo depois.\n\n$nome';
  }

  @override
  String get situacaoNaFila => 'Na fila';

  @override
  String get situacaoBaixando => 'Baixando...';

  @override
  String get situacaoSalvoApp => 'Salvo no app';

  @override
  String get situacaoSalvoDownload => 'Salvo em Download/Partituras Livres';

  @override
  String situacaoErro(Object erro) {
    return 'Erro: $erro';
  }

  @override
  String get erroDesconhecido => 'desconhecido';

  @override
  String get abrirNenhumApp =>
      'Nenhum app instalado abre este arquivo. Instale o MuseScore ou outro editor.';

  @override
  String get abrirSumiu => 'O arquivo não está mais no app. Baixe de novo.';

  @override
  String get abrirNegado => 'O Android não deixou abrir o arquivo.';

  @override
  String abrirErro(Object erro) {
    return 'Não foi possível abrir: $erro';
  }

  @override
  String compartilharErro(Object erro) {
    return 'Não foi possível compartilhar: $erro';
  }

  @override
  String get compartilharMetodo => 'Compartilhar método';

  @override
  String get baixarMetodo => 'Baixar método';

  @override
  String apagarErro(Object erro) {
    return 'Não foi possível apagar: $erro';
  }

  @override
  String get metodosVazio => 'Nenhum método no catálogo.';

  @override
  String metodoLicoes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lições',
      one: '1 lição',
    );
    return '$_temp0';
  }

  @override
  String metodoPecas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count peças',
      one: '1 peça',
    );
    return '$_temp0';
  }

  @override
  String licaoLinha(int licao) {
    return 'Lição $licao';
  }

  @override
  String get detMetodo => 'Método';

  @override
  String detMetodoValor(String metodo, int licao) {
    return '$metodo, lição $licao';
  }

  @override
  String get semObras => 'Nenhuma obra aqui.';

  @override
  String get verPartitura => 'Ver partitura';

  @override
  String get verPlay => 'Tocar';

  @override
  String get verPausa => 'Pausar';

  @override
  String get verVoltarInicio => 'Voltar ao início';

  @override
  String get verAndamento => 'Andamento';

  @override
  String get andamentoMenos => 'Mais lento';

  @override
  String get andamentoMais => 'Mais rápido';

  @override
  String andamentoPorMinuto(int n) {
    return '$n por minuto';
  }

  @override
  String andamentoOriginal(int n) {
    return 'Voltar ao original ($n)';
  }

  @override
  String get andamentoGravar => 'Gravar no celular';

  @override
  String get andamentoGravado => 'Gravado';

  @override
  String get andamentoErro => 'Não foi possível gravar o andamento.';

  @override
  String get andamentoExplica =>
      'O andamento gravado vale para esta partitura e vai junto quando você a compartilha ou abre em outro app.';

  @override
  String get verCarregando => 'Preparando a partitura…';

  @override
  String get verErro => 'Não foi possível mostrar esta partitura.';

  @override
  String get verTentar => 'Tentar de novo';

  @override
  String get verSemSom =>
      'Sem som neste aparelho: a partitura anda, mas não toca.';

  @override
  String get verSemMusica =>
      'Esta partitura não tem dados de música para tocar; dá só para ler.';

  @override
  String get baixadosVerPartitura => 'Ver partitura';

  @override
  String get sobreCreditos => 'Créditos';

  @override
  String get sobreVerovio =>
      'Gravação da notação: Verovio 6.4.1, LGPL-3.0, pelo fork verovio_flutter_bridge.';

  @override
  String get sobreZywny =>
      'Desenho da partitura e som: zywny-comum, BSD 2 cláusulas (mkanada).';

  @override
  String get sobreSoundFont =>
      'Som: SoundFont TimGM6mb, GPL-2.0 (Tim Brechbill e David Bolton).';

  @override
  String get sobreMutopia =>
      'Partituras do Mutopia Project, com a licença e o crédito de cada obra.';

  @override
  String get sobrePianoMidi =>
      'Partituras de piano geradas automaticamente a partir dos MIDIs de Bernd Krueger (piano-midi.de), licença CC BY-SA 3.0 DE. Podem ter erros de grafia ou de ritmo.';

  @override
  String get sobreInstitutoChopin =>
      'Primeiras edições de Chopin e música polonesa para piano: partituras digitais do Instituto Fryderyk Chopin (chopinscores.org e polishscores.org), licença CC BY 4.0, convertidas de Humdrum para MusicXML.';

  @override
  String verPagina(Object atual, Object total) {
    return 'Página $atual de $total';
  }

  @override
  String get verPaginaAnterior => 'Página anterior';

  @override
  String get verProximaPagina => 'Próxima página';

  @override
  String get sobreAbrirCodigo => 'Ver o código no GitHub';

  @override
  String get maisOpcoes => 'Mais opções';

  @override
  String get verFechar => 'Fechar';

  @override
  String get inicioErroTitulo => 'Não foi possível baixar o catálogo';

  @override
  String get inicioSemRede =>
      'Sem conexão com a internet. Verifique o Wi-Fi ou os dados móveis e tente de novo.';

  @override
  String get inicioErroOutro =>
      'Algo deu errado ao preparar o catálogo. Tente de novo; se continuar, envie o relatório pela tela Sobre.';

  @override
  String get detAbrirPagina => 'Abrir a página da peça';

  @override
  String chipNivel(int min, int max) {
    return 'Nível $min–$max';
  }

  @override
  String chipAvaliacao(String nota) {
    return 'Avaliação $nota+';
  }

  @override
  String get chipComDuplicatas => 'Com duplicatas';

  @override
  String get buscaSugestoes => 'Experimente:';

  @override
  String get buscaSugestaoMinueto => 'Minueto';

  @override
  String get baixadosSecaoFila => 'Para baixar';

  @override
  String get baixadosSecaoErro => 'Com erro';

  @override
  String get baixadosSecaoSalvos => 'Salvos';

  @override
  String get ajustesTema => 'Tema';

  @override
  String get ajustesTemaSistema => 'Sistema';

  @override
  String get ajustesTemaClaro => 'Claro';

  @override
  String get ajustesTemaEscuro => 'Escuro';

  @override
  String get semelhantesTitulo => 'Partituras semelhantes';

  @override
  String get semelhantesExplica =>
      'Quanto da melodia elas têm em comum. Pode ser outra versão desta música.';

  @override
  String semelhantesVerTodas(int n) {
    return 'Ver todas ($n)';
  }
}
