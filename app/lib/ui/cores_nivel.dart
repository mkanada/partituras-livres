import 'package:flutter/material.dart';

import 'motivo_nivel.dart';

/// As cores de cada fase do nível (passo 20, R08 e R14): verde na fase 1 (a
/// mais fácil) até vermelho na 5 (a mais difícil), para ler "fácil ou
/// difícil" de relance. Servem nos temas claro e escuro.
const List<MaterialColor> _matizes = [
  Colors.green,
  Colors.lightGreen,
  Colors.amber,
  Colors.orange,
  Colors.red,
];

/// Fundo e texto do selo da [fase] (1 a 5).
({Color fundo, Color texto}) coresDaFase(int fase, Brightness brilho) {
  final cor = _matizes[(fase - 1).clamp(0, _matizes.length - 1)];
  return brilho == Brightness.dark
      ? (fundo: cor.shade800, texto: Colors.white)
      : (fundo: cor.shade100, texto: cor.shade900);
}

/// Fundo e texto do selo de um [nivel] (1 a 100).
({Color fundo, Color texto}) coresDoNivel(int nivel, Brightness brilho) =>
    coresDaFase(faseDoNivel(nivel), brilho);
