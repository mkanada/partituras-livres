import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'baixados/tela_baixados.dart';
import 'catalog/abrir_catalogo.dart';
import 'catalog/catalog.dart';
import 'diag/diag_entrega.dart';
import 'diag/diag_log.dart';
import 'diag/diag_relatorio.dart';
import 'diag/diag_storage.dart';
import 'download/abrir_fila.dart';
import 'download/queue.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _iniciarDiagnostico();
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

class ScoreBrowserApp extends StatelessWidget {
  const ScoreBrowserApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Partituras Livres',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const BrowserPage(),
    );
  }
}

class BrowserPage extends StatefulWidget {
  const BrowserPage({super.key});

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  Catalog? catalog;
  String? error;
  String status = 'Preparando o catálogo...';
  double? progress; // null = indeterminado
  bool busy = false;

  String? datasetVersion;
  int workCount = 0;
  int composerCount = 0;

  // downloads (passo 15): a fila abre na primeira vez que for preciso
  Future<FilaDownload>? _abrindoFila;
  // obras da lista que já têm arquivo baixado
  Set<int> baixadas = {};

  // navegação por compositor
  String composerFilter = '';
  bool sortComposersByCount = false;
  List<Composer> composers = [];
  String? selectedComposer;
  String workFilter = '';
  List<Work> works = [];
  int worksTotal = 0;
  bool worksHasMore = false;
  static const _pageSize = 300;

  // busca global
  String globalQuery = '';
  List<Work> globalResults = [];
  bool globalMode = false;

  final _composerSearchCtrl = TextEditingController();
  final _workSearchCtrl = TextEditingController();
  final _globalSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    DiagLog.retrato('catalogo', _estadoParaDiagnostico);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      DiagLog.log('tela', 'primeiro quadro');
      _iniciar();
    });
  }

  @override
  void dispose() {
    DiagLog.soltarRetrato('catalogo');
    _composerSearchCtrl.dispose();
    catalog?.close();
    _abrindoFila?.then((fila) => fila.fechar());
    _workSearchCtrl.dispose();
    _globalSearchCtrl.dispose();
    super.dispose();
  }

  /// Estado da tela para o relatório (`estado.json`).
  Map<String, Object?> _estadoParaDiagnostico() => {
    'catalogo_pronto': catalog != null,
    'status': status,
    'erro': error,
    'versao_dos_dados': datasetVersion,
    'obras': workCount,
    'compositores': composerCount,
    'compositor_selecionado': selectedComposer,
    'obras_na_lista': works.length,
    'obras_total_do_compositor': worksTotal,
    'busca_global': globalMode,
    'resultados_globais': globalResults.length,
  };

  Future<void> _iniciar() async {
    setState(() {
      busy = true;
      error = null;
      progress = null;
      status = 'Preparando o catálogo...';
    });
    try {
      final cat = await DiagLog.medir(
        'abrir catálogo (até a tela ficar pronta)',
        () => abrirCatalogo(
          onStatus: (s) {
            if (mounted) setState(() => status = s);
          },
          onProgresso: (recebidos, total) {
            if (mounted) {
              setState(() {
                progress = total > 0 ? recebidos / total : null;
                status =
                    'Baixando o catálogo: ${_mb(recebidos)} de ${_mb(total)}';
              });
            }
          },
        ),
      );
      final meta = await cat.meta();
      final works = int.tryParse(meta['works'] ?? '') ?? 0;
      final comps = int.tryParse(meta['composers'] ?? '') ?? 0;
      if (!mounted) return;
      setState(() {
        catalog = cat;
        datasetVersion = meta['dataset_version'];
        workCount = works;
        composerCount = comps;
        status = 'Pronto.';
      });
      _reloadComposers();
      _atualizarDepois();
      _atualizarBaixadas();
    } catch (e, pilha) {
      DiagLog.erro('catálogo', e, pilha);
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Monta e envia o relatório de diagnóstico pela folha de compartilhar. Fica
  /// disponível mesmo com o catálogo ainda carregando (é nessa hora que ele
  /// costuma ser útil).
  Future<void> _enviarRelatorio() async {
    final ctrl = TextEditingController();
    final enviar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enviar relatório'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'O relatório traz os tempos de abertura, erros recentes e o '
              'estado da tela. Você escolhe para quem enviar.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'O que você estava fazendo? (opcional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    // Sem dispose(): o diálogo ainda anima a saída e usa o controlador.
    final texto = ctrl.text;
    if (enviar != true) return;

    try {
      final storage = DiagLog.armazenamento;
      if (storage == null) {
        throw StateError('o registro de diagnóstico não está ligado');
      }
      final agora = DateTime.now();
      final zip = montarRelatorioZip(
        em: agora,
        oQueAconteceu: texto,
        storage: storage,
        estado: DiagLog.snapshot(),
      );
      DiagLog.log('relatorio', 'montado: ${zip.length} bytes; enviando');
      await enviarRelatorio(zip, nomeRelatorio(agora));
    } catch (e, pilha) {
      DiagLog.erro('relatório', e, pilha);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível montar o relatório: $e')),
        );
      }
    }
  }

  /// Versão nova dos dados: baixa em segundo plano e troca o catálogo. Sem rede
  /// ou sem versão nova, não faz nada.
  Future<void> _atualizarDepois() async {
    final nova = await atualizarEmSegundoPlano(
      onProgresso: (recebidos, total) {
        if (mounted) {
          setState(
            () => status =
                'Atualizando o catálogo: ${_mb(recebidos)} de ${_mb(total)}',
          );
        }
      },
    );
    if (nova == null || !mounted) return;
    final meta = await nova.meta();
    if (!mounted) return;
    final antigo = catalog;
    setState(() {
      catalog = nova;
      datasetVersion = meta['dataset_version'];
      workCount = int.tryParse(meta['works'] ?? '') ?? 0;
      composerCount = int.tryParse(meta['composers'] ?? '') ?? 0;
      status = 'Catálogo atualizado.';
    });
    await antigo?.close();
    _reloadComposers();
  }

  static String _mb(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';

  Future<void> _reloadComposers() async {
    final cat = catalog;
    if (cat == null) return;
    final list = await cat.composers(
      filter: composerFilter,
      sortByCount: sortComposersByCount,
    );
    if (mounted) setState(() => composers = list);
  }

  Future<void> _selectComposer(String name) async {
    setState(() {
      selectedComposer = name;
      workFilter = '';
      _workSearchCtrl.clear();
      globalMode = false;
    });
    await _reloadWorks(reset: true);
  }

  Future<void> _reloadWorks({bool reset = false}) async {
    final cat = catalog;
    final comp = selectedComposer;
    if (cat == null || comp == null) return;
    final offset = reset ? 0 : works.length;
    final page = await cat.worksOfComposer(
      comp,
      filter: workFilter,
      limit: _pageSize,
      offset: offset,
    );
    final total = await cat.countWorksOfComposer(comp, filter: workFilter);
    if (!mounted) return;
    setState(() {
      works = reset ? page : [...works, ...page];
      worksTotal = total;
      worksHasMore = works.length < total;
    });
    _atualizarBaixadas();
  }

  Future<void> _runGlobalSearch() async {
    final cat = catalog;
    if (cat == null || globalQuery.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      final res = await cat.search(globalQuery, limit: 300);
      if (!mounted) return;
      setState(() {
        globalResults = res;
        status = res.isEmpty
            ? 'Nenhum resultado para "$globalQuery".'
            : '${res.length} resultado(s).';
      });
      _atualizarBaixadas();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<FilaDownload> _obterFila() => _abrindoFila ??= abrirFilaDownload();

  /// Relê, da fila, quais obras das listas na tela já foram baixadas.
  Future<void> _atualizarBaixadas() async {
    try {
      final fila = await _obterFila();
      final ids = {
        for (final w in works) w.id,
        for (final w in globalResults) w.id,
      };
      final nova = await fila.obrasBaixadas(ids);
      if (mounted) setState(() => baixadas = nova);
    } catch (e, pilha) {
      DiagLog.erro('marcar baixadas', e, pilha);
    }
  }

  /// Põe a obra na fila (MXL e MIDI) e começa a baixar. Quem já está na fila
  /// não entra de novo.
  Future<void> _baixar(Work w) async {
    try {
      final fila = await _obterFila();
      final manifest = await manifestParaDownload();
      final novos = await fila.adicionar([w], manifest: manifest);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            novos == 0
                ? 'Esta obra já está nos downloads.'
                : 'Baixando ${w.song}...',
          ),
        ),
      );
      unawaited(fila.iniciar().then((_) => _atualizarBaixadas()));
    } catch (e, pilha) {
      DiagLog.erro('baixar obra', e, pilha);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Não foi possível baixar: $e')));
      }
    }
  }

  Future<void> _abrirBaixados() async {
    try {
      final fila = await _obterFila();
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TelaBaixados(fila: fila)),
      );
      _atualizarBaixadas();
    } catch (e, pilha) {
      DiagLog.erro('abrir baixados', e, pilha);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível abrir os downloads: $e')),
        );
      }
    }
  }

  void _showWorkDetail(Work w) {
    final jaBaixada = baixadas.contains(w.id);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(w.song),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _kv('Compositor', w.composerDisplay),
              _kv('Título', w.title.isEmpty ? '—' : w.title),
              _kv('Artista', w.artist.isEmpty ? '—' : w.artist),
              _kv('Gênero', w.genres.isEmpty ? '—' : w.genres),
              _kv('Nível', w.level == null ? 'sem nível' : '${w.level} de 100'),
              _kv('Visualizações', '${w.nViews ?? '—'}'),
              _kv(
                'Nota',
                w.rating == null ? '—' : w.rating!.toStringAsFixed(1),
              ),
              _kv('Licença', w.license.isEmpty ? '—' : w.license),
              _kv(
                'Formatos',
                [
                  if (w.mxl != null) 'MXL',
                  if (w.mid != null) 'MIDI',
                ].join(', '),
              ),
              _kv('Hash', w.hash),
            ],
          ),
        ),
        actions: [
          if (jaBaixada)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Text('Já baixada'),
            )
          else
            FilledButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Baixar'),
              onPressed: () {
                Navigator.pop(ctx);
                _baixar(w);
              },
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: RichText(
      text: TextSpan(
        style: DefaultTextStyle.of(context).style,
        children: [
          TextSpan(
            text: '$k: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          TextSpan(text: v),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Partituras Livres'),
        actions: [
          IconButton(
            tooltip: 'Baixados',
            icon: const Icon(Icons.download_done_outlined),
            onPressed: _abrirBaixados,
          ),
          IconButton(
            tooltip: 'Enviar relatório de diagnóstico',
            icon: const Icon(Icons.bug_report_outlined),
            onPressed: _enviarRelatorio,
          ),
        ],
      ),
      body: catalog == null ? _loadingOrError() : _catalogBody(),
    );
  }

  Widget _loadingOrError() {
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off,
                size: 48,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy ? null : _iniciar,
                child: const Text('Tentar de novo'),
              ),
            ],
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 280,
              child: LinearProgressIndicator(value: progress),
            ),
            const SizedBox(height: 12),
            Text(status, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _catalogBody() {
    final wide = MediaQuery.of(context).size.width > 750;
    return Column(
      children: [
        Card(
          margin: const EdgeInsets.all(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.library_music, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$workCount obras • $composerCount compositores'
                    '${datasetVersion != null ? ' • $datasetVersion' : ''}',
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
        _searchModeBar(),
        Expanded(
          child: wide
              ? Row(
                  children: [
                    SizedBox(width: 320, child: _composerPanel()),
                    const VerticalDivider(width: 1),
                    Expanded(child: _worksPanel()),
                  ],
                )
              : (globalMode || selectedComposer != null
                    ? _worksPanel()
                    : _composerPanel()),
        ),
        _statusBar(),
      ],
    );
  }

  Widget _searchModeBar() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        ChoiceChip(
          label: const Text('Por compositor'),
          selected: !globalMode,
          onSelected: (_) => setState(() => globalMode = false),
        ),
        const SizedBox(width: 8),
        ChoiceChip(
          label: const Text('Busca global'),
          selected: globalMode,
          onSelected: (_) => setState(() => globalMode = true),
        ),
        const SizedBox(width: 8),
        if (globalMode)
          Expanded(
            child: TextField(
              controller: _globalSearchCtrl,
              decoration: const InputDecoration(
                hintText: 'Buscar em título, música, compositor...',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => globalQuery = v,
              onSubmitted: (_) => _runGlobalSearch(),
            ),
          ),
        if (globalMode)
          IconButton(
            tooltip: 'Buscar',
            icon: const Icon(Icons.search),
            onPressed: busy ? null : _runGlobalSearch,
          ),
      ],
    ),
  );

  Widget _composerPanel() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _composerSearchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Filtrar compositor...',
                  isDense: true,
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) {
                  composerFilter = v;
                  _reloadComposers();
                },
              ),
            ),
            IconButton(
              tooltip: sortComposersByCount
                  ? 'Ordenar A–Z'
                  : 'Ordenar por nº de obras',
              icon: Icon(
                sortComposersByCount
                    ? Icons.sort_by_alpha
                    : Icons.format_list_numbered,
              ),
              onPressed: () {
                setState(() => sortComposersByCount = !sortComposersByCount);
                _reloadComposers();
              },
            ),
          ],
        ),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: composers.length,
          itemBuilder: (_, i) {
            final c = composers[i];
            final sel = c.name == selectedComposer;
            return ListTile(
              dense: true,
              selected: sel,
              selectedTileColor: Colors.indigo.shade50,
              title: Text(
                c.displayName,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              trailing: Text(
                '${c.count}',
                style: const TextStyle(fontSize: 12),
              ),
              onTap: () => _selectComposer(c.name),
            );
          },
        ),
      ),
    ],
  );

  Widget _worksPanel() {
    final wide = MediaQuery.of(context).size.width > 750;
    final list = globalMode ? globalResults : works;
    final title = globalMode
        ? 'Resultados (${list.length})'
        : (selectedComposer == null
              ? 'Selecione um compositor'
              : '${selectedComposer!.isEmpty ? 'Desconhecido' : selectedComposer} — $worksTotal obra(s)');
    final showMore = worksHasMore && !globalMode;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        if (!globalMode && selectedComposer != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: TextField(
              controller: _workSearchCtrl,
              decoration: const InputDecoration(
                hintText: 'Filtrar obra neste compositor...',
                isDense: true,
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) {
                workFilter = v;
                _reloadWorks(reset: true);
              },
            ),
          ),
        if (!globalMode && selectedComposer != null && !wide)
          TextButton(
            onPressed: () => setState(() {
              selectedComposer = null;
              works = [];
            }),
            child: const Text('‹ Voltar aos compositores'),
          ),
        Expanded(
          child: ListView.builder(
            itemCount: list.length + (showMore ? 1 : 0),
            itemBuilder: (_, i) {
              if (i >= list.length) {
                return Center(
                  child: TextButton(
                    onPressed: () => _reloadWorks(),
                    child: const Text('Carregar mais...'),
                  ),
                );
              }
              final w = list[i];
              final baixada = baixadas.contains(w.id);
              return ListTile(
                dense: true,
                title: Text(
                  w.song,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
                subtitle: Text(
                  [
                    if (globalMode) w.composerDisplay,
                    if (w.title.isNotEmpty && w.title != w.song) w.title,
                    w.level == null ? 'sem nível' : 'nível ${w.level}',
                    if (baixada) 'baixada',
                  ].join(' • '),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (baixada) const Icon(Icons.download_done, size: 18),
                    IconButton(
                      tooltip: 'Detalhes',
                      icon: const Icon(Icons.info_outline),
                      onPressed: () => _showWorkDetail(w),
                    ),
                  ],
                ),
                onTap: () => _showWorkDetail(w),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _statusBar() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    color: Colors.grey.shade100,
    child: Text(
      status,
      style: const TextStyle(fontSize: 12),
      overflow: TextOverflow.ellipsis,
    ),
  );
}
