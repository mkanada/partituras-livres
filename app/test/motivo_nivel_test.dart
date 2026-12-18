import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/ui/motivo_nivel.dart';

void main() {
  final pt = lookupAppLocalizations(const Locale('pt'));
  final en = lookupAppLocalizations(const Locale('en'));

  group('fases', () {
    test('5 fases de 20 níveis, de 1 a 100', () {
      expect(faseDoNivel(1), 1);
      expect(faseDoNivel(20), 1);
      expect(faseDoNivel(21), 2);
      expect(faseDoNivel(100), 5);
      expect((min: 41, max: 60), faixaDaFase(3));
      expect((min: 81, max: 100), faixaDaFase(5));
    });
  });

  group('motivo do nível', () {
    test('recursos e carga, em português', () {
      expect(motivoDoNivel(pt, 'triplet,load:leaps'), [
        'tercinas',
        'carga: saltos',
      ]);
    });

    test('recursos e carga, em inglês', () {
      expect(motivoDoNivel(en, 'triplet,load:leaps'), [
        'triplets',
        'load: leaps',
      ]);
    });

    test('códigos com número', () {
      expect(motivoDoNivel(pt, 'span:12,chord:4,key:3'), [
        'abertura de 12 semitons',
        '4 notas numa mão ao mesmo tempo',
        'armadura de 3 alterações',
      ]);
      expect(motivoDoNivel(pt, 'key:1'), ['armadura de 1 alteração']);
    });

    test('sem recurso novo e compasso', () {
      expect(motivoDoNivel(pt, 'none'), ['sem recurso novo']);
      expect(motivoDoNivel(en, 'meter:6/8'), ['6/8 time']);
    });

    test('código desconhecido some; vazio dá lista vazia', () {
      expect(motivoDoNivel(pt, 'codigoInventado,, '), isEmpty);
      expect(motivoDoNivel(pt, ''), isEmpty);
    });
  });
}
