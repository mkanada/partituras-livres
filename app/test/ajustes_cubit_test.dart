import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/ajustes/ajustes_cubit.dart';
import 'package:partituras_livres/ajustes/ajustes_estado.dart';
import 'package:partituras_livres/ajustes/armazenamento_ajustes.dart';
import 'package:partituras_livres/ajustes/seletor_ajustes.dart';
import 'package:partituras_livres/ajustes/soundfont_ajustes.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SeletorFalso implements SeletorAjustes {
  PastaEscolhida? pasta;
  String? arquivo;
  bool falha = false;

  @override
  Future<PastaEscolhida?> escolherPasta() async {
    if (falha) throw StateError('sem seletor');
    return pasta;
  }

  @override
  Future<String?> escolherArquivo() async {
    if (falha) throw StateError('sem seletor');
    return arquivo;
  }
}

class _GuardaFalsa implements GuardaSoundFont {
  bool propria = false;
  Uint8List? guardada;

  @override
  Future<bool> temPropria() async => propria;

  @override
  Future<void> guardar(Uint8List bytes) async {
    guardada = bytes;
    propria = true;
  }

  @override
  Future<void> voltarPadrao() async {
    guardada = null;
    propria = false;
  }
}

/// Um `.sf2` mínimo: só o cabeçalho RIFF/sfbk e um pouco de corpo.
Uint8List _sf2() => Uint8List.fromList([
  ...'RIFF'.codeUnits,
  0,
  0,
  0,
  0,
  ...'sfbk'.codeUnits,
  1,
  2,
  3,
  4,
]);

void main() {
  late _SeletorFalso seletor;
  late _GuardaFalsa guarda;
  late ArmazenamentoAjustes pastas;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    seletor = _SeletorFalso();
    guarda = _GuardaFalsa();
    pastas = ArmazenamentoAjustes();
  });

  AjustesCubit novo() =>
      AjustesCubit(seletor: seletor, pastas: pastas, soundFonts: guarda);

  group('pareceSoundFont', () {
    test('aceita RIFF....sfbk e recusa o resto', () {
      expect(pareceSoundFont(_sf2()), isTrue);
      expect(
        pareceSoundFont(Uint8List.fromList('RIFF0000WAVE'.codeUnits)),
        isFalse,
      );
      expect(pareceSoundFont(Uint8List(4)), isFalse);
    });
  });

  group('pasta', () {
    test('sem nada salvo, é a padrão', () async {
      final c = novo();
      await c.carregar();
      expect(c.state.pasta, isNull);
      await c.close();
    });

    test('escolher grava a pasta e a mostra', () async {
      seletor.pasta = const PastaEscolhida('content://x/tree/1', 'Partituras');
      final c = novo();
      await c.escolherPasta();
      expect(c.state.pasta?.nome, 'Partituras');
      expect(c.state.ocupado, isFalse);
      // Sobrevive a outro Cubit (reabrir a tela).
      final d = novo();
      await d.carregar();
      expect(d.state.pasta?.uri, 'content://x/tree/1');
      await c.close();
      await d.close();
    });

    test('cancelar não muda nada', () async {
      seletor.pasta = null;
      final c = novo();
      await c.escolherPasta();
      expect(c.state.pasta, isNull);
      expect(c.state.erro, isNull);
      await c.close();
    });

    test('falha do seletor vira erro de escolha, sem travar', () async {
      seletor.falha = true;
      final c = novo();
      await c.escolherPasta();
      expect(c.state.erro, ErroAjustes.escolha);
      expect(c.state.ocupado, isFalse);
      await c.close();
    });

    test('voltar ao padrão apaga a escolha', () async {
      seletor.pasta = const PastaEscolhida('content://x/tree/1', 'P');
      final c = novo();
      await c.escolherPasta();
      await c.voltarPadraoPasta();
      expect(c.state.pasta, isNull);
      expect(await pastas.pasta(), isNull);
      await c.close();
    });
  });

  group('SoundFont', () {
    test('um .sf2 válido é guardado e vira o próprio', () async {
      final tmp = File('${Directory.systemTemp.path}/ajustes_teste.sf2')
        ..writeAsBytesSync(_sf2());
      seletor.arquivo = tmp.path;
      final c = novo();
      await c.escolherSoundFont();
      expect(guarda.guardada, _sf2());
      expect(c.state.temSoundFont, isTrue);
      // A cópia temporária é apagada.
      expect(tmp.existsSync(), isFalse);
      await c.close();
    });

    test('arquivo que não é SoundFont: erro e nada guardado', () async {
      final tmp = File('${Directory.systemTemp.path}/ajustes_teste_ruim.sf2')
        ..writeAsBytesSync([1, 2, 3, 4, 5]);
      seletor.arquivo = tmp.path;
      final c = novo();
      await c.escolherSoundFont();
      expect(c.state.erro, ErroAjustes.soundFontInvalida);
      expect(guarda.guardada, isNull);
      expect(c.state.temSoundFont, isFalse);
      expect(c.state.ocupado, isFalse);
      await c.close();
    });

    test('cancelar não muda nada', () async {
      seletor.arquivo = null;
      final c = novo();
      await c.escolherSoundFont();
      expect(guarda.guardada, isNull);
      expect(c.state.erro, isNull);
      await c.close();
    });

    test('voltar à embutida apaga a própria', () async {
      guarda.propria = true;
      final c = novo();
      await c.carregar();
      expect(c.state.temSoundFont, isTrue);
      await c.voltarPadraoSoundFont();
      expect(c.state.temSoundFont, isFalse);
      expect(guarda.propria, isFalse);
      await c.close();
    });
  });

  test('o estado compara por valor (Equatable)', () {
    const a = AjustesEstado(temSoundFont: true);
    expect(a, const AjustesEstado(temSoundFont: true));
    expect(a.copyWith(ocupado: true), isNot(a));
  });
}
