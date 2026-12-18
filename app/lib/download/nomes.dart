/// Nome legível do arquivo baixado (passo 14, herdado do `Extractor`):
/// `J. S. Bach - Air__Qmabc1234.mxl`. O hash curto no fim evita colisão entre
/// obras com o mesmo título.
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
  final curto = hash.length >= 8 ? hash.substring(0, 8) : hash;
  return '${base}__$curto.$ext';
}
