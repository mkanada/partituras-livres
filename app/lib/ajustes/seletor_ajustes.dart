// Os seletores do sistema (pasta e arquivo), pelo canal nativo de
// `MainActivity.kt`. Fora do Android não há canal: o chamador trata a exceção.

import 'package:flutter/services.dart';

import 'armazenamento_ajustes.dart';

abstract class SeletorAjustes {
  /// A pasta que o usuário escolheu, ou `null` se cancelou.
  Future<PastaEscolhida?> escolherPasta();

  /// Caminho de uma cópia do arquivo escolhido (no cache do app), ou `null`
  /// se cancelou. Quem chama apaga a cópia depois de usar.
  Future<String?> escolherArquivo();
}

class CanalSeletorAjustes implements SeletorAjustes {
  static const _canal = MethodChannel(
    'io.github.mkanada.partituraslivres/ajustes',
  );

  @override
  Future<PastaEscolhida?> escolherPasta() async {
    final resposta = await _canal.invokeMapMethod<String, Object?>(
      'escolherPasta',
    );
    if (resposta == null) return null;
    return PastaEscolhida(
      resposta['uri']! as String,
      resposta['nome'] as String?,
    );
  }

  @override
  Future<String?> escolherArquivo() =>
      _canal.invokeMethod<String>('escolherArquivo');
}
