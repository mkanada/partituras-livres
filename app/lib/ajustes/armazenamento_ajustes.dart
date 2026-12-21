// O que Ajustes guarda (preferências do app): a pasta onde os downloads são
// copiados. A SoundFont própria fica em arquivo (ver `soundfont_ajustes.dart`).

import 'package:shared_preferences/shared_preferences.dart';

/// Pasta escolhida pelo usuário: a URI da árvore do Android (SAF) e o nome
/// para mostrar na tela.
class PastaEscolhida {
  const PastaEscolhida(this.uri, this.nome);

  final String uri;
  final String? nome;
}

class ArmazenamentoAjustes {
  static const _chaveUri = 'ajustes.pasta.uri';
  static const _chaveNome = 'ajustes.pasta.nome';

  /// `null` = a pasta padrão (`Download/Partituras Livres`).
  Future<PastaEscolhida?> pasta() async {
    final prefs = await SharedPreferences.getInstance();
    final uri = prefs.getString(_chaveUri);
    if (uri == null || uri.isEmpty) return null;
    return PastaEscolhida(uri, prefs.getString(_chaveNome));
  }

  Future<void> definirPasta(PastaEscolhida pasta) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveUri, pasta.uri);
    if (pasta.nome == null) {
      await prefs.remove(_chaveNome);
    } else {
      await prefs.setString(_chaveNome, pasta.nome!);
    }
  }

  Future<void> voltarPadraoPasta() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chaveUri);
    await prefs.remove(_chaveNome);
  }
}
