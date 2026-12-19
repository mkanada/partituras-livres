// A SoundFont do usuário: o `.sf2` que o motor de som usa no lugar do
// TimGM6mb embutido. Usa o mesmo arquivo que o `SoundFontStore` do
// zywny-comum lê ao abrir o motor.

import 'dart:typed_data';

import 'package:zywny_audio/soundfont_store.dart';

/// Um `.sf2` começa com `RIFF....sfbk`.
bool pareceSoundFont(Uint8List bytes) =>
    bytes.length > 12 &&
    String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
    String.fromCharCodes(bytes.sublist(8, 12)) == 'sfbk';

abstract class GuardaSoundFont {
  Future<bool> temPropria();
  Future<void> guardar(Uint8List bytes);
  Future<void> voltarPadrao();
}

class SoundFontDoApp implements GuardaSoundFont {
  const SoundFontDoApp();

  static const _loja = SoundFontStore();

  @override
  Future<bool> temPropria() => _loja.hasCustom();

  @override
  Future<void> guardar(Uint8List bytes) => _loja.saveCustom(bytes);

  @override
  Future<void> voltarPadrao() => _loja.clearCustom();
}
