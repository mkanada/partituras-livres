// O tema do app (o do sistema, claro ou escuro), escolhido em Ajustes e
// guardado no aparelho (passo 20, R15). O `main.dart` ouve [TemaApp.instancia].

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TemaApp extends ValueNotifier<ThemeMode> {
  TemaApp._() : super(ThemeMode.system);

  /// O tema do app inteiro.
  static final TemaApp instancia = TemaApp._();

  /// Chave no SharedPreferences; o valor é 'sistema', 'claro' ou 'escuro'.
  static const chave = 'tema';

  static const _nomes = {
    ThemeMode.system: 'sistema',
    ThemeMode.light: 'claro',
    ThemeMode.dark: 'escuro',
  };

  /// Lê o tema guardado; sem nada guardado, fica o do sistema.
  Future<void> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final nome = prefs.getString(chave);
    value = ThemeMode.system;
    for (final e in _nomes.entries) {
      if (e.value == nome) value = e.key;
    }
  }

  /// Troca o tema na hora e o guarda para a próxima abertura.
  Future<void> escolher(ThemeMode modo) async {
    value = modo;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chave, _nomes[modo]!);
  }
}
