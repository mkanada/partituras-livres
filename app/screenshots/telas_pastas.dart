// Pastas das capturas do `just telas` (passo 20, R18): uma por idioma, tema e
// orientação. Gerar só um idioma ou só um tema limpa só as pastas dele.

import 'package:path/path.dart' as p;

/// Os temas gerados quando TELAS_TEMAS não diz nada.
const temasPadrao = ['claro', 'escuro'];

/// Os temas pedidos em TELAS_TEMAS ("claro,escuro"); vazio = [temasPadrao].
List<String> temasDasTelas(String? pedido) {
  final temas = (pedido ?? '')
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  return temas.isEmpty ? temasPadrao : temas;
}

/// Onde ficam as capturas de um idioma, tema e orientação.
String pastaDasTelas(
  String saida,
  String idioma,
  String tema,
  String orientacao,
) => p.join(saida, idioma, tema, orientacao);

/// As pastas que uma rodada apaga antes de gerar: só as dos idiomas e temas
/// pedidos, nunca a pasta de saída inteira.
List<String> pastasALimpar(
  String saida,
  List<String> idiomas,
  List<String> temas,
) => [
  for (final idioma in idiomas)
    for (final tema in temas) p.join(saida, idioma, tema),
];
