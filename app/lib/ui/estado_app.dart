import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../catalog/abrir_catalogo.dart';
import '../catalog/catalog.dart';
import '../catalog/index_store.dart';
import '../diag/diag_log.dart';
import '../download/abrir_fila.dart';
import '../download/compartilhar.dart';
import '../download/queue.dart';
import '../remote/manifest.dart';

/// Etapa de abertura do catálogo, para a tela inicial.
enum FaseCatalogo { preparando, baixando, atualizando, pronto, erro }

/// O que baixar de cada obra (passo 16: a escolha fica lembrada).
enum FormatoDownload {
  mxl('mxl'),
  mid('mid'),
  ambos('ambos');

  const FormatoDownload(this.chave);

  /// Valor guardado nas preferências.
  final String chave;

  static FormatoDownload deChave(String? chave) => switch (chave) {
    'mxl' => mxl,
    'mid' => mid,
    _ => ambos,
  };

  bool get temMxl => this != mid;
  bool get temMid => this != mxl;
}

/// Filtros das listas (passo 16): faixa de nível, nota mínima (estrelas),
/// origem, sem duplicatas e ordem. `ordem == null` usa a ordem padrão de cada
/// lista; `origem == null` mostra todas as origens.
class FiltroObras {
  const FiltroObras({
    this.nivelMin = 1,
    this.nivelMax = 100,
    this.estrelasMin = 0,
    this.semDuplicatas = true,
    this.ordem,
    this.origem,
  });

  final int nivelMin;
  final int nivelMax;

  /// Nota mínima em estrelas (0 a 5); 0 = qualquer nota.
  final double estrelasMin;
  final bool semDuplicatas;
  final Ordem? ordem;

  /// [kOrigemPdmx] ou [kOrigemMutopia]; `null` = todas.
  final String? origem;

  /// Faixa inteira (1 a 100): não filtra nível, e obras sem nível aparecem.
  bool get faixaCompleta => nivelMin <= 1 && nivelMax >= 100;

  int? get minNivel => faixaCompleta ? null : nivelMin;
  int? get maxNivel => faixaCompleta ? null : nivelMax;

  /// `null` = sem filtro de nota (obras sem nota também aparecem).
  double? get minEstrelas => estrelasMin > 0 ? estrelasMin : null;

  /// Algum filtro diferente do padrão.
  bool get ativo =>
      !faixaCompleta ||
      !semDuplicatas ||
      ordem != null ||
      estrelasMin > 0 ||
      origem != null;

  FiltroObras copiarCom({
    int? nivelMin,
    int? nivelMax,
    double? estrelasMin,
    bool? semDuplicatas,
    Ordem? ordem,
    bool semOrdem = false,
    String? origem,
    bool todasOrigens = false,
  }) => FiltroObras(
    nivelMin: nivelMin ?? this.nivelMin,
    nivelMax: nivelMax ?? this.nivelMax,
    estrelasMin: estrelasMin ?? this.estrelasMin,
    semDuplicatas: semDuplicatas ?? this.semDuplicatas,
    ordem: semOrdem ? null : (ordem ?? this.ordem),
    origem: todasOrigens ? null : (origem ?? this.origem),
  );
}

/// Estado do app inteiro: catálogo, filtros, downloads e formato escolhido.
/// As telas leem daqui e não guardam o catálogo por conta própria.
class EstadoApp extends ChangeNotifier {
  /// [abrirFila] troca a abertura da fila de downloads (testes e o gerador de
  /// telas, que não usam a pasta do app); o padrão é a fila de verdade.
  /// [buscarVersaoNova] e [lerManifest] trocam, nos testes, a busca na rede;
  /// [compartilhar], o "Compartilhar" do sistema.
  EstadoApp({
    Future<FilaDownload> Function()? abrirFila,
    Future<Catalog?> Function({required ProgressoIndice onProgresso})?
    buscarVersaoNova,
    Future<Manifest> Function()? lerManifest,
    Future<void> Function(List<ItemDownload> itens)? compartilhar,
  }) : compartilhar = compartilhar ?? compartilharArquivos,
       _abrirFila = abrirFila ?? abrirFilaDownload,
       _buscarVersaoNova = buscarVersaoNova ?? atualizarEmSegundoPlano,
       _lerManifest = lerManifest ?? manifestParaDownload;

  /// Abre o "Compartilhar" do sistema com arquivos já baixados.
  final Future<void> Function(List<ItemDownload> itens) compartilhar;

  final Future<FilaDownload> Function() _abrirFila;
  final Future<Catalog?> Function({required ProgressoIndice onProgresso})
  _buscarVersaoNova;
  final Future<Manifest> Function() _lerManifest;

  Catalog? catalogo;
  FaseCatalogo fase = FaseCatalogo.preparando;

  /// Detalhe técnico do erro (texto do exceção).
  String? erro;
  int recebido = 0;
  int total = 0;
  String? versaoDados;
  int obras = 0;
  int compositores = 0;

  FiltroObras filtro = const FiltroObras();
  FormatoDownload formato = FormatoDownload.ambos;

  /// IDs das obras que já têm arquivo na fila (para marcar nas listas).
  final Set<int> baixadas = {};

  /// Quantas obras salvas foram trocadas pela versão corrigida na última checagem.
  final ValueNotifier<int> salvasAtualizadas = ValueNotifier(0);

  Future<FilaDownload>? _fila;
  bool _abrindo = false;
  bool _verificando = false;

  /// Abre o catálogo (baixa na primeira vez) e busca versão nova em segundo
  /// plano. Chamar de novo depois de um erro tenta de novo.
  Future<void> iniciar() async {
    if (_abrindo) return;
    _abrindo = true;
    fase = FaseCatalogo.preparando;
    erro = null;
    recebido = 0;
    total = 0;
    notifyListeners();
    unawaited(_lerFormatoSalvo());
    try {
      final cat = await DiagLog.medir(
        'abrir catálogo (até a tela ficar pronta)',
        () => abrirCatalogo(
          onStatus: (_) {},
          onProgresso: (r, t) => _progresso(FaseCatalogo.baixando, r, t),
        ),
      );
      await _definirCatalogo(cat);
      unawaited(verificarAtualizacao());
    } catch (e, pilha) {
      DiagLog.erro('catálogo', e, pilha);
      fase = FaseCatalogo.erro;
      erro = e.toString();
      notifyListeners();
    } finally {
      _abrindo = false;
    }
  }

  Future<void> _definirCatalogo(Catalog cat) async {
    final meta = await cat.meta();
    final antigo = catalogo;
    catalogo = cat;
    versaoDados = meta['dataset_version'];
    obras = int.tryParse(meta['works'] ?? '') ?? 0;
    compositores = int.tryParse(meta['composers'] ?? '') ?? 0;
    fase = FaseCatalogo.pronto;
    notifyListeners();
    await antigo?.close();
  }

  /// Chamado quando o app volta para a frente. O Android pode manter o processo
  /// vivo por dias, então checar só ao abrir do zero não basta.
  Future<void> aoVoltar() async {
    if (catalogo != null) {
      await verificarAtualizacao();
    } else if (fase == FaseCatalogo.erro) {
      await iniciar(); // a primeira abertura tinha falhado (sem rede)
    }
  }

  /// Versão nova dos dados: baixa em segundo plano e troca o catálogo. Depois,
  /// baixa de novo as partituras salvas que mudaram. Sem rede ou sem novidade,
  /// não faz nada. Uma checagem em curso vale pelas pedidas enquanto ela roda.
  Future<void> verificarAtualizacao() async {
    if (catalogo == null || _verificando) return;
    _verificando = true;
    try {
      try {
        final nova = await _buscarVersaoNova(
          onProgresso: (r, t) => _progresso(FaseCatalogo.atualizando, r, t),
        );
        if (nova != null) await _definirCatalogo(nova);
      } catch (e, pilha) {
        DiagLog.erro('atualizar catálogo', e, pilha);
      }
      // O download que falha no meio não deixa o app "atualizando".
      if (fase != FaseCatalogo.pronto) {
        fase = FaseCatalogo.pronto;
        notifyListeners();
      }
      await atualizarSalvas(_lerManifest);
    } finally {
      _verificando = false;
    }
  }

  /// Troca as partituras salvas que foram corrigidas no catálogo e guarda em
  /// [salvasAtualizadas] quantas foram, para a tela avisar.
  Future<void> atualizarSalvas(Future<Manifest> Function() manifest) async {
    final cat = catalogo;
    if (cat == null) return;
    try {
      final n = await (await fila()).atualizarSalvos(
        buscarObras: cat.worksByIds,
        manifest: await manifest(),
      );
      if (n > 0) {
        // Zera antes: o ValueNotifier não avisa se o número repete o anterior.
        salvasAtualizadas.value = 0;
        salvasAtualizadas.value = n;
      }
    } catch (e, pilha) {
      DiagLog.erro('atualizar partituras salvas', e, pilha);
    }
  }

  void _progresso(FaseCatalogo f, int r, int t) {
    fase = f;
    recebido = r;
    total = t;
    notifyListeners();
  }

  void definirFiltro(FiltroObras novo) {
    filtro = novo;
    notifyListeners();
  }

  void definirFormato(FormatoDownload novo) {
    formato = novo;
    notifyListeners();
    unawaited(_gravarFormato(novo));
  }

  Future<FilaDownload> fila() => _fila ??= _abrirFila();

  /// Relê, da fila, quais obras (das listas na tela) já foram baixadas.
  Future<void> atualizarBaixadas(Iterable<int> ids) async {
    try {
      final nova = await (await fila()).obrasBaixadas(ids);
      baixadas.addAll(nova);
      notifyListeners();
    } catch (e, pilha) {
      DiagLog.erro('marcar baixadas', e, pilha);
    }
  }

  /// As mesmas obras, relidas do catálogo em uso: a lista na tela pode ser de
  /// antes de uma atualização, quando os arquivos ficavam em outra posição.
  Future<List<Work>> obrasAtuais(List<Work> obras) async {
    final cat = catalogo;
    if (cat == null) return obras;
    final atuais = {
      for (final o in await cat.worksByIds(obras.map((o) => o.id))) o.id: o,
    };
    return [
      for (final o in obras)
        if (atuais[o.id] case final a? when a.hash == o.hash) a else o,
    ];
  }

  /// Põe as obras na fila no [formato] (ou no escolhido) e começa a baixar.
  /// Devolve quantos arquivos entraram agora; 0 = já estavam na fila.
  Future<int> baixar(List<Work> obras, {FormatoDownload? formato}) async {
    final f = await fila();
    final manifest = await _lerManifest();
    final fmt = formato ?? this.formato;
    final novos = await f.adicionar(
      await obrasAtuais(obras),
      manifest: manifest,
      mxl: fmt.temMxl,
      mid: fmt.temMid,
    );
    if (novos > 0) {
      unawaited(
        f.iniciar().then((_) => atualizarBaixadas(obras.map((o) => o.id))),
      );
    }
    return novos;
  }

  /// Os MXL destas obras no aparelho, na ordem pedida: o que falta é baixado
  /// antes (e fica salvo, como qualquer download). Quem não chegar fica de fora.
  Future<List<ItemDownload>> mxlDasObras(List<Work> obras) async {
    await baixar(obras, formato: FormatoDownload.mxl);
    final ids = [for (final o in obras) o.id];
    final itens = await (await fila()).esperar(ids);
    await atualizarBaixadas(ids);
    return itens;
  }

  Future<void> _lerFormatoSalvo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final salvo = FormatoDownload.deChave(prefs.getString(_chaveFormato));
      if (salvo != formato) {
        formato = salvo;
        notifyListeners();
      }
    } catch (e, pilha) {
      DiagLog.erro('preferências', e, pilha);
    }
  }

  Future<void> _gravarFormato(FormatoDownload f) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_chaveFormato, f.chave);
    } catch (e, pilha) {
      DiagLog.erro('preferências', e, pilha);
    }
  }

  static const _chaveFormato = 'formato_download';

  /// Estado da tela para o relatório (`estado.json`).
  Map<String, Object?> paraDiagnostico() => {
    'catalogo_pronto': catalogo != null,
    'fase': fase.name,
    'erro': erro,
    'versao_dos_dados': versaoDados,
    'obras': obras,
    'compositores': compositores,
    'filtro_ativo': filtro.ativo,
    'formato': formato.chave,
  };

  @override
  void dispose() {
    catalogo?.close();
    _fila?.then((f) => f.fechar());
    salvasAtualizadas.dispose();
    super.dispose();
  }
}
