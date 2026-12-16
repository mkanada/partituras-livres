import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'extractor.dart';

void main() => runApp(const ScoreBrowserApp());

class ScoreBrowserApp extends StatelessWidget {
  const ScoreBrowserApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Navegador de Partituras',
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
  String libDir = '';
  String outDir = '';
  Catalog? catalog;
  String? csvPath;
  String? error;
  int workCount = 0;
  int composerCount = 0;

  // navegacao
  String composerFilter = '';
  bool sortComposersByCount = false;
  List<Composer> composers = [];
  String? selectedComposer;
  String workFilter = '';
  List<Work> works = [];
  int worksTotal = 0;
  bool worksHasMore = false;
  static const _pageSize = 300;

  String globalQuery = '';
  List<Work> globalResults = [];
  bool globalMode = false;
  bool busy = false;
  int loadedWorks = 0; // progresso da leitura do CSV

  final Set<String> selected = {};
  bool wantMxl = true;
  bool wantPdf = false;
  String statusMsg = '';

  final _composerSearchCtrl = TextEditingController();
  final _workSearchCtrl = TextEditingController();
  final _globalSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _composerSearchCtrl.dispose();
    _workSearchCtrl.dispose();
    _globalSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    var lib = prefs.getString('libDir') ?? '';
    var out = prefs.getString('outDir') ?? '';
    if (lib.isEmpty) lib = Catalog.detectLibDir();
    if (out.isEmpty) {
      out = p.join(lib.isEmpty ? Directory.current.path : lib, 'extraidas');
    }
    setState(() {
      libDir = lib;
      outDir = out;
    });
    if (lib.isNotEmpty) await _openCatalog();
  }

  Future<void> _openCatalog() async {
    setState(() {
      busy = true;
      error = null;
      loadedWorks = 0;
      statusMsg = 'Procurando PDMX.csv...';
    });
    try {
      catalog = null;
      final found = Catalog.findCsv(libDir);
      if (found == null) {
        final tried = Catalog.candidateDirs(libDir).take(6).join('\n• ');
        throw Exception(
            'PDMX.csv nao encontrado a partir de "$libDir".\n\nPastas procuradas:\n• $tried\n\n'
            'O app le o PDMX.csv direto para a memoria (sem banco de dados).\n'
            'Use Procurar e aponte a pasta com PDMX.csv, mxl.tar.gz e pdf.tar.gz.');
      }
      setState(() {
        csvPath = found;
        libDir = p.dirname(found);
        statusMsg = 'Lendo ${p.basename(found)}...';
      });
      final cat = await Catalog.loadCsv(
        found,
        onProgress: (n, done) {
          if (mounted) {
            setState(() {
              loadedWorks = n;
              statusMsg = done
                  ? 'Organizando ${n} obras...'
                  : 'Lendo CSV... ${n} obras...';
            });
          }
        },
      );
      setState(() {
        catalog = cat;
        workCount = cat.workCount;
        composerCount = cat.composerCount;
        selectedComposer = null;
        works = [];
        selected.clear();
        statusMsg = 'Pronto: $workCount obras em memoria.';
      });
      _reloadComposers();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('libDir', libDir);
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      setState(() => busy = false);
    }
  }

  void _reloadComposers() {
    if (catalog == null) return;
    final list = catalog!.composers(
      filter: composerFilter,
      sortByCount: sortComposersByCount,
      limit: 1000,
    );
    setState(() => composers = list);
  }

  void _selectComposer(String name) {
    setState(() {
      selectedComposer = name;
      workFilter = '';
      _workSearchCtrl.clear();
      selected.clear();
      globalMode = false;
    });
    _reloadWorks(reset: true);
  }

  void _reloadWorks({bool reset = false}) {
    if (catalog == null || selectedComposer == null) return;
    final offset = reset ? 0 : works.length;
    final page = catalog!.worksOfComposer(
      selectedComposer!,
      filter: workFilter,
      limit: _pageSize,
      offset: offset,
    );
    final total =
        catalog!.countWorksOfComposer(selectedComposer!, filter: workFilter);
    setState(() {
      works = reset ? page : [...works, ...page];
      worksTotal = total;
      worksHasMore = works.length < total;
    });
  }

  void _runGlobalSearch() {
    if (catalog == null || globalQuery.trim().isEmpty) return;
    setState(() {
      busy = true;
    });
    try {
      final res = catalog!.globalSearch(globalQuery, limit: 300);
      setState(() => globalResults = res);
      if (res.isEmpty) {
        statusMsg = 'Nenhum resultado para "$globalQuery".';
      } else {
        statusMsg = '${res.length} resultado(s).';
      }
    } finally {
      setState(() => busy = false);
    }
  }

  Future<void> _pickLibDir() async {
    final dir = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Pasta da biblioteca (PDMX.csv, mxl.tar.gz, pdf.tar.gz)',
      initialDirectory: libDir.isEmpty ? null : libDir,
    );
    if (dir == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('libDir', dir);
    setState(() => libDir = dir);
    await _openCatalog();
  }

  Future<void> _pickOutDir() async {
    final dir = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Pasta de destino das partituras extraidas',
      initialDirectory: outDir.isEmpty ? null : outDir,
    );
    if (dir == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('outDir', dir);
    setState(() => outDir = dir);
  }

  Future<void> _extractWorks(List<Work> list) async {
    if (list.isEmpty) return;
    if (!wantMxl && !wantPdf) {
      _snack('Marque MXL e/ou PDF para extrair.');
      return;
    }
    setState(() {
      busy = true;
      statusMsg = 'Extraindo ${list.length} obra(s)...';
    });
    final ex = Extractor(libDir);
    var ok = 0;
    final failures = <String>[];
    for (final w in list) {
      final base = Extractor.baseName(
        composerDisplay: w.composerDisplay,
        song: w.song,
        hash: w.hash,
      );
      try {
        final r = await ex.extractWork(
          mxlEntry: w.mxlPath,
          pdfEntry: w.pdfPath,
          destDir: outDir,
          destBaseName: base,
          wantMxl: wantMxl,
          wantPdf: wantPdf,
        );
        if (r.warning != null) {
          failures.add('${w.song}: ${r.warning}');
        }
        ok += 1;
      } catch (e) {
        failures.add('${w.song}: $e');
      }
    }
    setState(() {
      busy = false;
      statusMsg = 'Extraidas $ok/${list.length} para $outDir.'
          '${failures.isNotEmpty ? ' ${failures.length} falha(s).' : ''}';
    });
    if (failures.isNotEmpty) {
      _showFailures(failures);
    } else {
      _snack('Extracao concluida: $ok arquivo(s) em $outDir.');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  void _showFailures(List<String> failures) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Extracao com avisos'),
        content: SizedBox(
          width: 500,
          height: 300,
          child: ListView(
            children: [for (final f in failures.take(50)) Text('• $f')],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fechar')),
        ],
      ),
    );
  }

  void _showWorkDetail(Work w) {
    var mxl = wantMxl;
    var pdf = wantPdf;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(w.song),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _kv('Compositor', w.composerDisplay),
                _kv('Titulo', w.title.isEmpty ? '—' : w.title),
                _kv('Artista', w.artist.isEmpty ? '—' : w.artist),
                _kv('Genero', w.genres.isEmpty ? '—' : w.genres),
                _kv('Faixas', '${w.nTracks}'),
                _kv('Hash', w.hash),
                _kv('MXL', w.mxlPath.isEmpty ? '—' : w.mxlPath),
                _kv('PDF', w.pdfPath.isEmpty ? '—' : w.pdfPath),
                const SizedBox(height: 8),
                const Text('Arquivo de destino:'),
                Text(
                  Extractor.friendlyName(composerDisplay: w.composerDisplay, song: w.song, hash: w.hash, ext: 'mxl'),
                  style: const TextStyle(fontSize: 12),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('.mxl (MusicXML comprimido)'),
                  value: mxl,
                  onChanged: (v) => setDlg(() => mxl = v ?? true),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('.pdf (partitura)'),
                  value: pdf,
                  onChanged: (v) => setDlg(() => pdf = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fechar')),
            FilledButton(
              onPressed: () {
                setState(() {
                  wantMxl = mxl;
                  wantPdf = pdf;
                });
                Navigator.pop(ctx);
                _extractWorks([w]);
              },
              child: const Text('Extrair'),
            ),
          ],
        ),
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
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              TextSpan(text: v),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width > 750;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Navegador de Partituras'),
        actions: [
          IconButton(
            tooltip: 'Abrir pasta de destino',
            icon: const Icon(Icons.folder_open),
            onPressed: outDir.isEmpty
                ? null
                : () => Process.run('xdg-open', [outDir]),
          ),
          IconButton(
            tooltip: 'Recarregar catalogo',
            icon: const Icon(Icons.refresh),
            onPressed: busy ? null : _openCatalog,
          ),
        ],
      ),
      body: Column(
        children: [
          _configBar(),
          if (busy && catalog == null && loadedWorks > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  LinearProgressIndicator(
                      value: workCount > 0
                          ? loadedWorks / workCount
                          : null),
                  const SizedBox(height: 4),
                  Text('Lendo CSV... $loadedWorks obras...',
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          if (error != null)
            Container(
              width: double.infinity,
              color: Colors.red.shade50,
              padding: const EdgeInsets.all(8),
              child: Text(error!,
                  style: TextStyle(color: Colors.red.shade900)),
            ),
          _searchModeBar(),
          Expanded(
            child: catalog == null
                ? const Center(
                    child: Text('Configure a pasta da biblioteca acima.'))
                : (wide ? _wideBody() : _narrowBody()),
          ),
          _statusBar(),
        ],
      ),
    );
  }

  Widget _configBar() => Card(
        margin: const EdgeInsets.all(8),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Icons.library_music, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      libDir.isEmpty ? 'Biblioteca: (nao definida)' : 'Bib: $libDir',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                      onPressed: busy ? null : _pickLibDir,
                      child: const Text('Procurar')),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.save_alt, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      outDir.isEmpty ? 'Destino: (nao definido)' : 'Dest: $outDir',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                      onPressed: _pickOutDir,
                      child: const Text('Procurar')),
                ],
              ),
              Row(
                children: [
                  if (busy)
                    const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      catalog == null
                          ? (busy
                              ? statusMsg
                              : 'Catalogo nao carregado (lido do PDMX.csv).')
                          : '$workCount obras • $composerCount compositores'
                              '${csvPath != null ? ' • ${p.basename(csvPath!)} (memoria)' : ''}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  const Text('MXL', style: TextStyle(fontSize: 12)),
                  Checkbox(
                    value: wantMxl,
                    onChanged: (v) => setState(() => wantMxl = v ?? true),
                  ),
                  const Text('PDF', style: TextStyle(fontSize: 12)),
                  Checkbox(
                    value: wantPdf,
                    onChanged: (v) => setState(() => wantPdf = v ?? false),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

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
                    hintText: 'Buscar em titulo, musica, compositor...',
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
                onPressed: _runGlobalSearch,
              ),
          ],
        ),
      );

  Widget _wideBody() => Row(
        children: [
          SizedBox(width: 320, child: _composerPanel()),
          const VerticalDivider(width: 1),
          Expanded(child: _worksPanel()),
        ],
      );

  Widget _narrowBody() => globalMode
      ? _worksPanel()
      : (selectedComposer == null ? _composerPanel() : _worksPanel());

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
                  icon: Icon(sortComposersByCount
                      ? Icons.sort_by_alpha
                      : Icons.format_list_numbered),
                  onPressed: () {
                    setState(
                        () => sortComposersByCount = !sortComposersByCount);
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
                  title: Text(c.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight:
                              sel ? FontWeight.bold : FontWeight.normal)),
                  trailing: Text('${c.count}',
                      style: const TextStyle(fontSize: 12)),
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
            : '$selectedComposer — $worksTotal obra(s)');
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: Text(title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              if (selected.isNotEmpty)
                FilledButton.tonal(
                  onPressed: busy
                      ? null
                      : () {
                          final all = {
                            for (final w in list) w.hash: w
                          };
                          _extractWorks([
                            for (final h in selected)
                              if (all.containsKey(h)) all[h]!
                          ]);
                        },
                  child: Text('Extrair ${selected.length}'),
                ),
              if (selected.isNotEmpty)
                IconButton(
                  tooltip: 'Limpar selecao',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => selected.clear()),
                ),
            ],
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
              selected.clear();
            }),
            child: const Text('‹ Voltar aos compositores'),
          ),
        Expanded(
          child: ListView.builder(
            itemCount: list.length + ((worksHasMore && !globalMode) ? 1 : 0),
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
              final checked = selected.contains(w.hash);
              return CheckboxListTile(
                dense: true,
                value: checked,
                onChanged: (v) => setState(() {
                  if (v == true) {
                    selected.add(w.hash);
                  } else {
                    selected.remove(w.hash);
                  }
                }),
                title: Text(w.song,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14)),
                subtitle: Text(
                  globalMode
                      ? '${w.composerDisplay} • ${w.title}'
                      : (w.title.isEmpty || w.title == w.song
                          ? w.hash
                          : w.title),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
                secondary: IconButton(
                  tooltip: 'Detalhes / extrair',
                  icon: const Icon(Icons.info_outline),
                  onPressed: () => _showWorkDetail(w),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _statusBar() => Container(        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        color: Colors.grey.shade100,
        child: Text(
          statusMsg.isEmpty ? 'Pronto.' : statusMsg,
          style: const TextStyle(fontSize: 12),
          overflow: TextOverflow.ellipsis,
        ),
      );
}
