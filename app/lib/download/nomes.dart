/// Nome legível do arquivo baixado (passo 14, herdado do `Extractor`):
/// `J. S. Bach - Air__Qmabc123.mxl`. O hash curto no fim evita colisão entre
/// obras com o mesmo título. Só o hash do PDMX (`Qm…`) é encurtado: nas outras
/// fontes o começo é igual em muitas obras (`mutopia-99-1`, `mutopia-99-2`).
String nomeLegivel({
  required String composerDisplay,
  required String song,
  required String hash,
  required String ext,
}) {
  var base = [
    composerDisplay.trim(),
    song.trim(),
  ].where((s) => s.isNotEmpty).join(' - ');
  base = base
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (base.length > 100) base = base.substring(0, 100).trim();
  if (base.isEmpty) base = 'partitura';
  final curto = hash.startsWith('Qm') && hash.length >= 8
      ? hash.substring(0, 8)
      : hash;
  return '${base}__$curto.$ext';
}
