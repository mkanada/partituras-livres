// Ajustes: escolher a pasta dos downloads e a SoundFont. A tela só mostra o
// estado; os seletores e o armazenamento ficam aqui, atrás de interfaces.

import 'dart:io';
import 'dart:typed_data';

import 'package:zywny_bloc/zywny_bloc.dart';

import '../diag/diag_log.dart';
import 'ajustes_estado.dart';
import 'armazenamento_ajustes.dart';
import 'seletor_ajustes.dart';
import 'soundfont_ajustes.dart';

class AjustesCubit extends Cubit<AjustesEstado> {
  AjustesCubit({
    required this.seletor,
    required this.pastas,
    required this.soundFonts,
  }) : super(const AjustesEstado());

  final SeletorAjustes seletor;
  final ArmazenamentoAjustes pastas;
  final GuardaSoundFont soundFonts;

  /// Lê o que já está salvo.
  Future<void> carregar() async {
    final pasta = await pastas.pasta();
    final propria = await soundFonts.temPropria();
    if (isClosed) return;
    emit(
      state.copyWith(
        pasta: pasta,
        limparPasta: pasta == null,
        temSoundFont: propria,
      ),
    );
  }

  /// Escolhe a pasta dos próximos downloads. Cancelar não muda nada.
  Future<void> escolherPasta() async {
    if (state.ocupado) return;
    emit(state.copyWith(ocupado: true, limparErro: true));
    try {
      final escolhida = await seletor.escolherPasta();
      if (escolhida != null) {
        await pastas.definirPasta(escolhida);
        if (!isClosed) emit(state.copyWith(pasta: escolhida));
      }
    } catch (e, pilha) {
      DiagLog.erro('ajustes: escolher pasta', e, pilha);
      if (!isClosed) emit(state.copyWith(erro: ErroAjustes.escolha));
    } finally {
      if (!isClosed) emit(state.copyWith(ocupado: false));
    }
  }

  Future<void> voltarPadraoPasta() async {
    await pastas.voltarPadraoPasta();
    if (!isClosed) emit(state.copyWith(limparPasta: true, limparErro: true));
  }

  /// Escolhe um `.sf2`. Só vale se ele tem o cabeçalho de SoundFont; senão a
  /// escolha anterior continua.
  Future<void> escolherSoundFont() async {
    if (state.ocupado) return;
    emit(state.copyWith(ocupado: true, limparErro: true));
    String? copia;
    try {
      copia = await seletor.escolherArquivo();
      if (copia == null) {
        return;
      }
      final bytes = Uint8List.fromList(await File(copia).readAsBytes());
      if (!pareceSoundFont(bytes)) {
        if (!isClosed) {
          emit(state.copyWith(erro: ErroAjustes.soundFontInvalida));
        }
        return;
      }
      await soundFonts.guardar(bytes);
      if (!isClosed) emit(state.copyWith(temSoundFont: true));
    } catch (e, pilha) {
      DiagLog.erro('ajustes: escolher soundfont', e, pilha);
      if (!isClosed) emit(state.copyWith(erro: ErroAjustes.gravar));
    } finally {
      await _apagarCopia(copia);
      if (!isClosed) emit(state.copyWith(ocupado: false));
    }
  }

  Future<void> voltarPadraoSoundFont() async {
    await soundFonts.voltarPadrao();
    if (!isClosed) emit(state.copyWith(temSoundFont: false, limparErro: true));
  }

  static Future<void> _apagarCopia(String? caminho) async {
    if (caminho == null) return;
    try {
      await File(caminho).delete();
    } catch (_) {
      // Já não existe, ou o cache do sistema a levou: nada a fazer.
    }
  }
}
