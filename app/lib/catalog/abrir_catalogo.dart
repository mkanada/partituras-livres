import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../diag/diag_log.dart';
import '../remote/manifest.dart';
import 'catalog.dart';
import 'index_store.dart';

/// Falha ao preparar o catálogo, com mensagem para o usuário.
class CatalogoException implements Exception {
  final String message;
  CatalogoException(this.message);

  @override
  String toString() => message;
}

/// Abre o catálogo ao iniciar o app. Ver [abrirCatalogoEm].
Future<Catalog> abrirCatalogo({
  required void Function(String status) onStatus,
  required ProgressoIndice onProgresso,
  http.Client? client,
}) async {
  final dir = (await getApplicationSupportDirectory()).path;
  return abrirCatalogoEm(
    dir,
    onStatus: onStatus,
    onProgresso: onProgresso,
    client: client,
  );
}

/// Abre o índice instalado em [dir].
///
/// - Com o índice instalado e a cópia do manifest conferindo, abre na hora, sem
///   rede. A checagem de versão nova fica para [atualizarEm].
/// - Senão (primeira abertura, ou algo fora do lugar): lê o manifest (da rede, ou a
///   cópia), baixa o índice com progresso e instala. Se o download falhar e houver
///   um índice antigo, usa o antigo.
///
/// Cada etapa fica no registro (`[tempo]`), para saber onde a abertura gasta.
Future<Catalog> abrirCatalogoEm(
  String dir, {
  required void Function(String status) onStatus,
  required ProgressoIndice onProgresso,
  http.Client? client,
}) async {
  final store = IndexStore(dir: dir, client: client);
  final servico = ManifestService(dir: dir, client: client);

  final cache = await DiagLog.medir(
    'ler cópia do manifest',
    servico.lerCache,
    resumo: (m) => m == null ? 'sem cópia' : 'versão ${m.datasetVersion}',
  );
  if (cache != null &&
      await DiagLog.medir(
        'conferir índice instalado',
        () => store.estaAtualizado(cache),
      )) {
    return DiagLog.medir(
      'abrir índice instalado',
      () => Catalog.open(store.caminho),
    );
  }

  onStatus('Verificando o catálogo...');
  final Manifest m;
  try {
    final r = await DiagLog.medir(
      'carregar manifest',
      servico.carregar,
      resumo: (r) =>
          '${r.daRede ? 'da rede' : 'da cópia local'}, '
          'versão ${r.manifest.datasetVersion}',
    );
    m = r.manifest;
  } on ManifestException catch (e) {
    throw CatalogoException(e.message);
  }

  if (!await store.estaAtualizado(m)) {
    onStatus('Baixando o catálogo...');
    try {
      await store.instalar(m, onProgresso: onProgresso);
    } catch (e, pilha) {
      DiagLog.erro('instalar catálogo', e, pilha);
      if (!await File(store.caminho).exists()) {
        throw CatalogoException(
          'Não foi possível baixar o catálogo. Confira a conexão e tente de novo.\n\n$e',
        );
      }
      onStatus('Não foi possível atualizar o catálogo; usando o anterior.');
    }
  }
  return DiagLog.medir('abrir índice', () => Catalog.open(store.caminho));
}

/// Checa, em segundo plano, se há versão nova dos dados. Se houver, baixa,
/// instala e devolve o catálogo novo. Devolve `null` se não há nada novo, se não
/// há rede ou se algo falhou (a versão atual continua valendo).
Future<Catalog?> atualizarEmSegundoPlano({
  required ProgressoIndice onProgresso,
  http.Client? client,
}) async {
  final dir = (await getApplicationSupportDirectory()).path;
  return atualizarEm(dir, onProgresso: onProgresso, client: client);
}

/// Ver [atualizarEmSegundoPlano].
Future<Catalog?> atualizarEm(
  String dir, {
  required ProgressoIndice onProgresso,
  http.Client? client,
}) async {
  try {
    final r = await ManifestService(dir: dir, client: client).carregar();
    if (!r.daRede) {
      DiagLog.log('atualizacao', 'sem rede; catálogo atual mantido');
      return null;
    }
    final store = IndexStore(dir: dir, client: client);
    if (await store.estaAtualizado(r.manifest)) {
      DiagLog.log(
        'atualizacao',
        'já está na versão ${r.manifest.datasetVersion}',
      );
      return null;
    }
    DiagLog.log('atualizacao', 'versão nova ${r.manifest.datasetVersion}');
    await store.instalar(r.manifest, onProgresso: onProgresso);
    return await DiagLog.medir(
      'abrir índice novo',
      () => Catalog.open(store.caminho),
    );
  } catch (e, pilha) {
    DiagLog.erro('atualização em segundo plano', e, pilha);
    return null;
  }
}
