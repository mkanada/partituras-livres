// O andamento dentro do MXL (D30): em que figura ele está escrito, e a cópia
// com o andamento do usuário que sai do app ao exportar.
//
// O arquivo baixado nunca é alterado: a atualização dos dados (D23) compara e
// troca esse arquivo.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// A figura da marca de metrônomo (♩ = 120, ♩. = 60…).
enum Figura {
  semibreve('whole', 4),
  minima('half', 2),
  seminima('quarter', 1),
  colcheia('eighth', 0.5),
  semicolcheia('16th', 0.25);

  const Figura(this.musicXml, this.seminimas);

  /// O nome em `<beat-unit>`.
  final String musicXml;

  /// Quantas semínimas ela vale, sem ponto.
  final double seminimas;
}

/// A batida em que o andamento é mostrado: a figura e se ela tem ponto.
class Batida {
  const Batida(this.figura, {this.pontuada = false});

  /// Sem marca na partitura, conta-se em semínimas.
  static const seminima = Batida(Figura.seminima);

  final Figura figura;
  final bool pontuada;

  double get seminimas => figura.seminimas * (pontuada ? 1.5 : 1);

  @override
  bool operator ==(Object other) =>
      other is Batida && other.figura == figura && other.pontuada == pontuada;

  @override
  int get hashCode => Object.hash(figura, pontuada);
}

/// A batida da marca de metrônomo do primeiro compasso; [Batida.seminima] se
/// não houver marca, ou se o arquivo não puder ser lido.
Batida batidaDoMxl(Uint8List mxl) {
  try {
    final xml = utf8.decode(
      _partitura(ZipDecoder().decodeBytes(mxl)).content,
      allowMalformed: true,
    );
    final fim = xml.indexOf('</measure>');
    if (fim < 0) return Batida.seminima;
    final marcas = RegExp(
      r'<metronome\b.*?</metronome>',
      dotAll: true,
    ).allMatches(xml.substring(0, fim));
    for (final marca in marcas) {
      final texto = marca.group(0)!;
      if (!texto.contains('<per-minute')) continue;
      final nome = RegExp(r'<beat-unit>\s*([^<\s]+)').firstMatch(texto);
      for (final f in Figura.values) {
        if (f.musicXml == nome?.group(1)) {
          return Batida(f, pontuada: texto.contains('<beat-unit-dot'));
        }
      }
    }
  } catch (_) {
    // Só a figura mostrada depende disto: a semínima serve sempre.
  }
  return Batida.seminima;
}

/// O [mxl] com o andamento mudado de [original] para [novo] (semínimas por
/// minuto). Todas as marcas mudam na mesma proporção, como o app toca. Se a
/// música começa sem marca, ganha uma no início.
Uint8List mxlComAndamento(
  Uint8List mxl, {
  required double original,
  required double novo,
}) {
  final zip = ZipDecoder().decodeBytes(mxl);
  final partitura = _partitura(zip);
  final doc = XmlDocument.parse(utf8.decode(partitura.content));
  _mudar(doc, novo / original, novo);
  final saida = Archive();
  for (final f in zip.files) {
    if (!f.isFile) continue;
    if (f.name == partitura.name) {
      saida.addFile(ArchiveFile.bytes(f.name, utf8.encode(doc.toXmlString())));
    } else if (f.name == 'mimetype') {
      saida.addFile(ArchiveFile.noCompress(f.name, f.size, f.content));
    } else {
      saida.addFile(ArchiveFile.bytes(f.name, f.content));
    }
  }
  return ZipEncoder().encodeBytes(saida);
}

/// O MusicXML do pacote: o que o `container.xml` aponta.
ArchiveFile _partitura(Archive zip) {
  final container = zip.findFile('META-INF/container.xml');
  if (container != null) {
    final raiz = XmlDocument.parse(utf8.decode(container.content))
        .findAllElements('rootfile')
        .firstOrNull
        ?.getAttribute('full-path');
    final f = raiz == null ? null : zip.findFile(raiz);
    if (f != null) return f;
  }
  return zip.files.firstWhere(
    (f) =>
        f.isFile &&
        !f.name.startsWith('META-INF/') &&
        (f.name.endsWith('.xml') || f.name.endsWith('.musicxml')),
    orElse: () => throw const FormatException('MXL sem partitura'),
  );
}

void _mudar(XmlDocument doc, double fator, double novo) {
  final comecaMarcada = _temAndamentoNoInicio(doc);
  for (final s in doc.findAllElements('sound')) {
    final v = double.tryParse(s.getAttribute('tempo') ?? '');
    if (v != null) s.setAttribute('tempo', _numero(v * fator));
  }
  for (final m in doc.findAllElements('per-minute')) {
    // Pode vir com texto junto ("ca. 120", "120-132").
    m.innerText = m.innerText.replaceAllMapped(
      RegExp(r'\d+(\.\d+)?'),
      (n) => '${(double.parse(n.group(0)!) * fator).round()}',
    );
  }
  if (!comecaMarcada) _marcarInicio(doc, novo);
}

/// Alguma parte tem andamento antes de o tempo andar no primeiro compasso?
bool _temAndamentoNoInicio(XmlDocument doc) {
  for (final parte in doc.rootElement.findElements('part')) {
    final compasso = parte.findElements('measure').firstOrNull;
    if (compasso == null) continue;
    var posicao = 0.0;
    for (final e in compasso.childElements) {
      final duracao =
          double.tryParse(e.getElement('duration')?.innerText ?? '') ?? 0;
      switch (e.name.local) {
        case 'note':
          if (e.getElement('chord') == null) posicao += duracao;
        case 'forward':
          posicao += duracao;
        case 'backup':
          posicao -= duracao;
        case 'sound' || 'direction' when posicao <= 0:
          final som = e.name.local == 'sound' ? e : e.getElement('sound');
          if (som?.getAttribute('tempo') != null ||
              e.findAllElements('per-minute').isNotEmpty) {
            return true;
          }
      }
    }
  }
  return false;
}

void _marcarInicio(XmlDocument doc, double novo) {
  final compasso = doc.rootElement
      .findElements('part')
      .firstOrNull
      ?.findElements('measure')
      .firstOrNull;
  if (compasso == null) {
    throw const FormatException('MusicXML sem compassos');
  }
  final marca = XmlDocument.parse(
    '<direction placement="above"><direction-type><metronome>'
    '<beat-unit>quarter</beat-unit><per-minute>${novo.round()}</per-minute>'
    '</metronome></direction-type><sound tempo="${_numero(novo)}"/></direction>',
  ).rootElement.copy();
  // Depois da clave, da armadura e da fórmula; antes da música.
  const musica = {'note', 'backup', 'forward', 'direction', 'harmony'};
  final i = compasso.children.indexWhere(
    (n) => n is XmlElement && musica.contains(n.name.local),
  );
  // O som também solto no compasso: numa música que abre com pausa de vários
  // compassos, o Verovio ignora a marca e só lê este.
  final som = marca.getElement('sound')!.copy();
  compasso.children.insertAll(i < 0 ? compasso.children.length : i, [
    som,
    marca,
  ]);
}

/// Até duas casas, sem zeros à toa ("96", "71.4").
String _numero(double v) {
  final t = v.toStringAsFixed(2);
  return t.replaceFirst(RegExp(r'\.?0+$'), '');
}
