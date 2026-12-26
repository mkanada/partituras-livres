import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/andamento/andamento_mxl.dart';
import 'package:partituras_livres/andamento/andamentos_gravados.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _nota = '<note><rest/><duration>4</duration></note>';

Uint8List _mxl(String compassos) {
  void por(Archive a, String nome, String texto) =>
      a.addFile(ArchiveFile.bytes(nome, utf8.encode(texto)));
  final a = Archive();
  por(
    a,
    'META-INF/container.xml',
    '<container><rootfiles><rootfile full-path="a.xml"/></rootfiles></container>',
  );
  por(
    a,
    'a.xml',
    '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<score-partwise><part id="P1">$compassos</part></score-partwise>',
  );
  por(a, 'extra.txt', 'ção');
  return ZipEncoder().encodeBytes(a);
}

String _ler(Uint8List mxl, [String nome = 'a.xml']) =>
    utf8.decode(ZipDecoder().decodeBytes(mxl).findFile(nome)!.content);

String _marca(String unidade, String ppm, num som) =>
    '<direction><direction-type><metronome>$unidade'
    '<per-minute>$ppm</per-minute></metronome></direction-type>'
    '<sound tempo="$som"/></direction>';

void main() {
  const pontuada = '<beat-unit>quarter</beat-unit><beat-unit-dot/>';

  test('a batida é a da marca do primeiro compasso', () {
    expect(
      batidaDoMxl(_mxl('<measure>${_marca(pontuada, '60', 90)}</measure>')),
      const Batida(Figura.seminima, pontuada: true),
    );
    expect(batidaDoMxl(_mxl('<measure>$_nota</measure>')), Batida.seminima);
    expect(batidaDoMxl(Uint8List.fromList([1, 2])), Batida.seminima);
  });

  test('todas as marcas mudam na mesma proporção', () {
    final novo = mxlComAndamento(
      _mxl(
        '<measure>${_marca(pontuada, '60', 90)}$_nota</measure>'
        '<measure>${_marca(pontuada, 'ca. 40', 60)}$_nota</measure>',
      ),
      original: 90,
      novo: 108,
    );
    final xml = _ler(novo);
    expect(xml, contains('<per-minute>72</per-minute>'));
    expect(xml, contains('tempo="108"'));
    expect(xml, contains('<per-minute>ca. 48</per-minute>'));
    expect(xml, contains('tempo="72"'));
    expect('<metronome>'.allMatches(xml), hasLength(2));
    // O resto do pacote segue igual.
    expect(_ler(novo, 'extra.txt'), 'ção');
  });

  test('sem marca no início, ganha uma antes da primeira nota', () {
    final xml = _ler(
      mxlComAndamento(
        _mxl(
          '<measure><attributes/>$_nota</measure>'
          '<measure><sound tempo="60"/>$_nota</measure>',
        ),
        original: 120,
        novo: 100,
      ),
    );
    expect(
      xml,
      contains(
        '<attributes/><sound tempo="100"/><direction placement="above"><direction-type><metronome>'
        '<beat-unit>quarter</beat-unit><per-minute>100</per-minute>'
        '</metronome></direction-type><sound tempo="100"/></direction><note>',
      ),
    );
    expect(xml, contains('<sound tempo="50"/>'));
  });

  test('exportar: sem andamento gravado sai o próprio arquivo', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final tmp = Directory.systemTemp.createTempSync('andamento_teste');
    addTearDown(() => tmp.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tmp.path,
        );
    SharedPreferences.setMockInitialValues({});
    final original = _mxl('<measure>$_nota</measure>');
    final caminho = '${tmp.path}/a__Qm1.mxl';
    File(caminho).writeAsBytesSync(original);

    expect(await arquivoParaExportar(caminho), caminho);

    await AndamentosGravados().gravar(
      caminho,
      const AndamentoGravado(novo: 77, original: 120),
    );
    final copia = await arquivoParaExportar(caminho);
    expect(_ler(File(copia).readAsBytesSync()), contains('tempo="77"'));
    expect(File(caminho).readAsBytesSync(), original);
  });
}
