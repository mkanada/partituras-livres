// O staccato no som. O exportador MIDI do Verovio dá à nota a duração escrita
// inteira, com ou sem ponto; aqui o sinal que está na gravura encurta a nota.
//
// Só o som muda: o destaque na partitura continua com a duração escrita.

import 'package:score_bridge/score_bridge.dart';

/// Quanto da nota soa, com o ponto de staccato.
const kFracaoStaccato = 0.5;

/// Com a cunha ou o traço (staccatissimo).
const kFracaoStaccatissimo = 0.25;

/// Com ponto e tenuto juntos (portato).
const kFracaoPortato = 0.75;

/// Nenhuma nota fica mais curta que isto por causa do sinal: num andamento
/// rápido, metade de uma semicolcheia mal soaria.
const kStaccatoMinimoMs = 50.0;

// Códigos SMuFL, acima e abaixo da nota (o nome do glifo é "Fonte:E4A2").
const _staccato = {'E4A2', 'E4A3', 'E4AE', 'E4AF', 'E4B0', 'E4B1'};
const _staccatissimo = {'E4A6', 'E4A7', 'E4A8', 'E4A9', 'E4AA', 'E4AB'};
const _tenuto = {'E4A4', 'E4A5'};
const _portato = {'E4B2', 'E4B3'};

/// O documento com as notas em staccato encurtadas em [VsbDocument.midi], para
/// montar o som. Sem nenhum staccato, devolve o próprio [doc].
VsbDocument comStaccatoNoSom(VsbDocument doc) {
  final midi = doc.midi;
  if (midi == null) return doc;
  final fracoes = fracoesDeStaccato(doc.pages);
  if (fracoes.isEmpty) return doc;
  return VsbDocument(
    manifest: doc.manifest,
    glyphs: doc.glyphs,
    pages: doc.pages,
    timemap: doc.timemap,
    meta: doc.meta,
    midi: VsbMidi(
      notes: [
        for (final n in midi.notes)
          _encurtada(n, fracoes[doc.sceneIdOf(n.id) ?? n.id]),
      ],
      pedal: midi.pedal,
    ),
    pitchPos: doc.pitchPos,
  );
}

/// Quanto soa de cada nota (pelo id) que tem staccato, staccatissimo ou
/// portato. O sinal de um acorde vale para todas as notas dele.
Map<String, double> fracoesDeStaccato(Iterable<ScenePage> paginas) {
  final fracoes = <String, double>{};

  void visitar(SceneNode no, double? doAcorde) {
    final classes = no.className.split(' ');
    final nota = classes.contains('note');
    var fracao = doAcorde;
    if (nota || classes.contains('chord')) {
      fracao = _fracao(no) ?? doAcorde;
      final id = no.id;
      if (nota && id != null && fracao != null) fracoes[id] = fracao;
    }
    for (final filho in no.children) {
      if (filho is SceneNode) visitar(filho, fracao);
    }
  }

  for (final pagina in paginas) {
    visitar(pagina.root, null);
  }
  return fracoes;
}

/// A fração que os sinais ligados a [no] (nota ou acorde) pedem, ou `null`.
double? _fracao(SceneNode no) {
  final sinais = <String>{
    for (final filho in no.children)
      if (filho is SceneNode && filho.className.split(' ').contains('artic'))
        for (final glifo in filho.children)
          if (glifo is SceneGlyphUse) glifo.glyphId.split(':').last,
  };
  if (sinais.any(_staccatissimo.contains)) return kFracaoStaccatissimo;
  if (sinais.any(_portato.contains)) return kFracaoPortato;
  if (sinais.any(_staccato.contains)) {
    return sinais.any(_tenuto.contains) ? kFracaoPortato : kFracaoStaccato;
  }
  return null;
}

MidiNote _encurtada(MidiNote n, double? fracao) {
  // Na nota ligada a outra, o ponto costuma ser da última: encurtar a cadeia
  // toda erraria. No ornamento, as notas já são curtas.
  if (fracao == null || n.tied.isNotEmpty || n.ornament) return n;
  final duracao = n.offMs - n.onMs;
  var nova = duracao * fracao;
  if (nova < kStaccatoMinimoMs) nova = kStaccatoMinimoMs;
  if (nova >= duracao) return n;
  return MidiNote(
    id: n.id,
    onMs: n.onMs,
    offMs: n.onMs + nova,
    pitch: n.pitch,
    staff: n.staff,
    layer: n.layer,
    channel: n.channel,
    program: n.program,
    velocity: n.velocity,
    tied: n.tied,
    ornament: n.ornament,
  );
}
