// Estado da tela de Ajustes: a pasta dos downloads e a SoundFont do usuário.

import 'package:zywny_bloc/zywny_bloc.dart';

import 'armazenamento_ajustes.dart';

/// Motivo de um erro, para a tela escolher o texto (em pt ou en).
enum ErroAjustes { escolha, soundFontInvalida, gravar }

class AjustesEstado extends Equatable {
  const AjustesEstado({
    this.pasta,
    this.temSoundFont = false,
    this.ocupado = false,
    this.erro,
  });

  /// `null` = a pasta padrão.
  final PastaEscolhida? pasta;

  /// `true` = há uma SoundFont do usuário; `false` = a embutida.
  final bool temSoundFont;

  /// Um seletor ou uma cópia está em andamento.
  final bool ocupado;

  final ErroAjustes? erro;

  AjustesEstado copyWith({
    PastaEscolhida? pasta,
    bool limparPasta = false,
    bool? temSoundFont,
    bool? ocupado,
    ErroAjustes? erro,
    bool limparErro = false,
  }) => AjustesEstado(
    pasta: limparPasta ? null : (pasta ?? this.pasta),
    temSoundFont: temSoundFont ?? this.temSoundFont,
    ocupado: ocupado ?? this.ocupado,
    erro: limparErro ? null : (erro ?? this.erro),
  );

  @override
  List<Object?> get props => [
    pasta?.uri,
    pasta?.nome,
    temSoundFont,
    ocupado,
    erro,
  ];
}
