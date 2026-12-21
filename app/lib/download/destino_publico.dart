import 'package:flutter/services.dart';

import '../ajustes/armazenamento_ajustes.dart';

/// Falha ao gravar ou apagar na pasta pública de Downloads (passo 15). A
/// [message] já sai em português, para mostrar ao usuário.
class DestinoException implements Exception {
  DestinoException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Pasta pública onde o app deixa uma cópia dos arquivos baixados, para o
/// usuário achar no app "Arquivos" (passo 15).
///
/// A cópia privada (a da fila) continua existindo: é dela que saem "Abrir com"
/// e "Compartilhar", porque o Android 10+ não dá caminho de arquivo para o
/// que o MediaStore guarda.
abstract class DestinoPublico {
  /// Copia [caminho] para `Download/Partituras Livres/[nome]` e devolve onde
  /// ficou: um `content://` no Android 10+, um caminho de arquivo antes disso.
  Future<String> salvar(String caminho, String nome, String mime);

  /// Apaga o que [salvar] devolveu. Se o arquivo já não existe, não faz nada.
  Future<void> apagar(String destino);
}

/// Implementação pelo canal nativo (`MainActivity.kt`). Se o usuário escolheu
/// uma pasta em Ajustes, a cópia vai para ela; senão, para Download.
class CanalDestinoPublico implements DestinoPublico {
  CanalDestinoPublico({this.ajustes});

  final ArmazenamentoAjustes? ajustes;

  static const _canal = MethodChannel(
    'io.github.mkanada.partituraslivres/downloads',
  );

  @override
  Future<String> salvar(String caminho, String nome, String mime) async {
    try {
      final pasta = await ajustes?.pasta();
      final destino = await _canal.invokeMethod<String>('salvar', {
        'caminho': caminho,
        'nome': nome,
        'mime': mime,
        'pasta': pasta?.uri,
      });
      if (destino == null) {
        throw DestinoException('O Android não informou onde o arquivo ficou.');
      }
      return destino;
    } on PlatformException catch (e) {
      throw DestinoException(
        e.message ?? 'Não foi possível salvar em Download.',
      );
    }
  }

  @override
  Future<void> apagar(String destino) async {
    try {
      await _canal.invokeMethod<void>('apagar', {'destino': destino});
    } on PlatformException catch (e) {
      throw DestinoException(
        e.message ?? 'Não foi possível apagar a cópia em Download.',
      );
    }
  }
}

/// Tipo MIME de cada tipo de arquivo da fila (`mxl` ou `mid`).
String mimeDoTipo(String tipo) => switch (tipo) {
  'mxl' => 'application/vnd.recordare.musicxml',
  'mid' => 'audio/midi',
  _ => 'application/octet-stream',
};
