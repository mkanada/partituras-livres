// Os andamentos que o usuário gravou no celular, um por partitura (D30), e o
// arquivo que sai ao exportar uma partitura com andamento gravado.

import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'andamento_mxl.dart';

/// Um andamento gravado, em semínimas por minuto, e o da partitura quando ele
/// foi gravado (a exportação muda as marcas nessa proporção).
class AndamentoGravado {
  const AndamentoGravado({required this.novo, required this.original});

  final double novo;
  final double original;
}

class AndamentosGravados {
  /// A chave é o nome do arquivo, que traz o hash da obra (`nomeLegivel`).
  static String _chave(String caminho) => 'andamento.${p.basename(caminho)}';

  Future<AndamentoGravado?> ler(String caminho) async {
    final prefs = await SharedPreferences.getInstance();
    final partes = prefs.getString(_chave(caminho))?.split('/');
    if (partes == null || partes.length != 2) return null;
    final novo = double.tryParse(partes[0]);
    final original = double.tryParse(partes[1]);
    if (novo == null || original == null || novo <= 0 || original <= 0) {
      return null;
    }
    return AndamentoGravado(novo: novo, original: original);
  }

  Future<void> gravar(String caminho, AndamentoGravado a) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chave(caminho), '${a.novo}/${a.original}');
  }

  /// Volta a valer o andamento da partitura.
  Future<void> esquecer(String caminho) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chave(caminho));
  }
}

/// O arquivo a entregar para outro app: o próprio [caminho] ou, se há andamento
/// gravado para ele, uma cópia temporária, com o mesmo nome, que o carrega.
Future<String> arquivoParaExportar(String caminho) async {
  if (p.extension(caminho).toLowerCase() != '.mxl') return caminho;
  final gravado = await AndamentosGravados().ler(caminho);
  if (gravado == null) return caminho;
  final (:novo, :original) = (novo: gravado.novo, original: gravado.original);
  final pasta = Directory(
    p.join((await getTemporaryDirectory()).path, 'com-andamento'),
  );
  await pasta.create(recursive: true);
  final copia = p.join(pasta.path, p.basename(caminho));
  await Isolate.run(() async {
    final bytes = await File(caminho).readAsBytes();
    await File(copia).writeAsBytes(
      mxlComAndamento(bytes, original: original, novo: novo),
      flush: true,
    );
  });
  return copia;
}
