import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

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
Future<Catalog> abrirCatalogoEm(
  String dir, {
  required void Function(String status) onStatus,
  required ProgressoIndice onProgresso,
  http.Client? client,
}) async {
  final store = IndexStore(dir: dir, client: client);
  final cache = await ManifestService(dir: dir, client: client).lerCache();
  if (cache != null && await store.estaAtualizado(cache)) {
    return Catalog.open(store.caminho);
  }

  onStatus('Verificando o catálogo...');
  final Manifest m;
  try {
    m = (await ManifestService(dir: dir, client: client).carregar()).manifest;
  } on ManifestException catch (e) {
    throw CatalogoException(e.message);
  }

  if (!await store.estaAtualizado(m)) {
    onStatus('Baixando o catálogo...');
    try {
      await store.instalar(m, onProgresso: onProgresso);
    } catch (e) {
      if (!await File(store.caminho).exists()) {
        throw CatalogoException(
          'Não foi possível baixar o catálogo. Confira a conexão e tente de novo.\n\n$e',
        );
      }
      onStatus('Não foi possível atualizar o catálogo; usando o anterior.');
    }
  }
  return Catalog.open(store.caminho);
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
    if (!r.daRede) return null;
    final store = IndexStore(dir: dir, client: client);
    if (await store.estaAtualizado(r.manifest)) return null;
    await store.instalar(r.manifest, onProgresso: onProgresso);
    return await Catalog.open(store.caminho);
  } catch (_) {
    return null;
  }
}
