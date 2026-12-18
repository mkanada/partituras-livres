import '../l10n/gerado/app_localizations.dart';

/// Nível de dificuldade (D12, D16): 1 a 100 em 5 fases de 20 níveis.
int faseDoNivel(int nivel) => ((nivel - 1) ~/ 20 + 1).clamp(1, 5);

/// Menor e maior nível de cada fase (1 a 20, 21 a 40, …).
({int min, int max}) faixaDaFase(int fase) =>
    (min: (fase - 1) * 20 + 1, max: fase * 20);

/// Traduz o `level_why` do índice (códigos sem idioma, separados por vírgula)
/// no motivo do nível, no idioma do app (D8). Código desconhecido some: a
/// lista nunca mostra o código cru.
List<String> motivoDoNivel(AppLocalizations l, String codigos) {
  final saida = <String>[];
  for (final bruto in codigos.split(',')) {
    final c = bruto.trim();
    if (c.isEmpty) continue;
    final texto = _traduzir(l, c);
    if (texto != null) saida.add(texto);
  }
  return saida;
}

String? _traduzir(AppLocalizations l, String c) {
  if (c == 'none') return l.motivoSemRecursoNovo;
  if (c.startsWith('load:')) {
    final item = _carga(l, c.substring(5));
    return item == null ? null : l.motivoCarga(item);
  }
  final dois = c.split(':');
  if (dois.length == 2) {
    final valor = dois[1];
    final n = int.tryParse(valor);
    switch (dois[0]) {
      case 'span':
        return n == null ? null : l.motivoAbertura(n);
      case 'chord':
        return n == null ? null : l.motivoAcordes(n);
      case 'key':
        return n == null ? null : l.motivoArmadura(n);
      case 'meter':
        return l.motivoCompasso(valor);
      case 'figure':
        return l.motivoFiguraRara;
    }
    return null;
  }
  return _recurso(l, c);
}

/// Componentes da carga (`load:<código>`, o nome vem de `kCodigosCarga`).
String? _carga(AppLocalizations l, String codigo) => switch (codigo) {
  'speed' => l.motivoCargaVelocidade,
  'polyphony' => l.motivoCargaPolifonia,
  'density' => l.motivoCargaDensidade,
  'span' => l.motivoCargaAbertura,
  'leaps' => l.motivoCargaSaltos,
  'accidentals' => l.motivoCargaAcidentes,
  'key' => l.motivoCargaArmadura,
  'ledger' => l.motivoCargaLinhas,
  'rhythms' => l.motivoCargaRitmos,
  'independence' => l.motivoCargaIndependencia,
  'voices' => l.motivoCargaVozes,
  'parts' => l.motivoCargaPartes,
  _ => null,
};

/// Recursos da partitura (`SightFeature`, nomes do zywny-aprendizado).
String? _recurso(AppLocalizations l, String codigo) => switch (codigo) {
  'ledgerLines' => l.motivoRecursoLinhasSuplementares,
  'accidental' => l.motivoRecursoAcidentes,
  'minorKey' => l.motivoRecursoTomMenor,
  'tie' => l.motivoRecursoLigaduras,
  'triplet' => l.motivoRecursoTercinas,
  'doubleNotes' => l.motivoRecursoNotasDuplas,
  'octaves' => l.motivoRecursoOitavas,
  'fourNoteChord' => l.motivoRecursoAcordes4,
  'twoVoicesOneHand' => l.motivoRecursoDuasVozes,
  'counterpoint' => l.motivoRecursoContraponto,
  'articulation' => l.motivoRecursoArticulacao,
  'dynamics' => l.motivoRecursoDinamica,
  'pedal' => l.motivoRecursoPedal,
  'ornament' => l.motivoRecursoOrnamentos,
  'grace' => l.motivoRecursoApojaturas,
  'clefChange' => l.motivoRecursoMudancaClave,
  'octaveShift' => l.motivoRecursoOitavaNaPauta,
  'thirtySecond' => l.motivoRecursoFusas,
  'twoAgainstThree' => l.motivoRecursoDoisContraTres,
  'threeAgainstFour' => l.motivoRecursoTresContraQuatro,
  'irregularTuplet' => l.motivoRecursoQuialteras,
  'handCrossing' => l.motivoRecursoMaosCruzadas,
  'fastLeap' => l.motivoRecursoSaltosRapidos,
  'compoundMeter' => l.motivoRecursoCompassoComposto,
  'chromaticChord' => l.motivoRecursoAcordesCromaticos,
  'modulation' => l.motivoRecursoModulacao,
  'repeatedNote' => l.motivoRecursoNotasRepetidas,
  'tremolo' => l.motivoRecursoTremolo,
  'wideArpeggio' => l.motivoRecursoArpejoLargo,
  'cadenza' => l.motivoRecursoCadencia,
  _ => null,
};
