import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../ajustes/armazenamento_ajustes.dart';
import '../remote/manifest.dart';
import 'destino_publico.dart';
import 'queue.dart';

/// Abre a fila do app: banco e cópias privadas em `Application Support`, cópia
/// pública em Download (só no Android; no computador, só a cópia privada).
Future<FilaDownload> abrirFilaDownload() async {
  final dir = (await getApplicationSupportDirectory()).path;
  return FilaDownload.abrir(
    caminhoBanco: p.join(dir, 'downloads.db'),
    dirDestino: p.join(dir, 'baixados'),
    destino: Platform.isAndroid
        ? CanalDestinoPublico(ajustes: ArmazenamentoAjustes())
        : null,
  );
}

/// Manifest para montar os endereços dos downloads: a cópia local (a mesma do
/// catálogo instalado); se não houver, lê da rede.
Future<Manifest> manifestParaDownload() async {
  final dir = (await getApplicationSupportDirectory()).path;
  final servico = ManifestService(dir: dir);
  return (await servico.lerCache()) ?? (await servico.carregar()).manifest;
}
