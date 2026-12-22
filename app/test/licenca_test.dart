import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/l10n/gerado/app_localizations.dart';
import 'package:partituras_livres/ui/licenca.dart';

/// Licença do índice (passo 19) como aparece na lista e na ficha, em pt e en.
void main() {
  final pt = lookupAppLocalizations(const Locale('pt'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('lista: versão curta para cada código do índice', () {
    expect(licencaCurta(pt, 'publicdomain'), 'Domínio público');
    expect(licencaCurta(en, 'publicdomain'), 'Public domain');
    expect(licencaCurta(pt, 'cc-zero'), 'CC0');
    expect(licencaCurta(pt, 'cc-by-4.0'), 'CC BY 4.0');
    expect(licencaCurta(pt, 'cc-by-sa-3.0'), 'CC BY-SA 3.0');
    expect(licencaCurta(en, 'cc-by-sa-2.5'), 'CC BY-SA 2.5');
  });

  test('ficha: nome por extenso, no idioma do app', () {
    expect(
      licencaPorExtenso(pt, 'cc-zero'),
      'CC0 1.0 (dedicação ao domínio público)',
    );
    expect(
      licencaPorExtenso(en, 'cc-zero'),
      'CC0 1.0 (public domain dedication)',
    );
    expect(
      licencaPorExtenso(pt, 'cc-by-sa-4.0'),
      'Creative Commons Atribuição-CompartilhaIgual 4.0',
    );
    expect(
      licencaPorExtenso(en, 'cc-by-2.5'),
      'Creative Commons Attribution 2.5',
    );
    expect(licencaPorExtenso(pt, 'publicdomain'), 'Domínio público');
  });

  test(
    'piano-midi.de: CC BY-SA 3.0 DE na lista e na ficha, nos dois idiomas',
    () {
      expect(licencaCurta(pt, 'cc-by-sa-3.0-de'), 'CC BY-SA 3.0 DE');
      expect(licencaCurta(en, 'cc-by-sa-3.0-de'), 'CC BY-SA 3.0 DE');
      expect(
        licencaPorExtenso(pt, 'cc-by-sa-3.0-de'),
        'Creative Commons Atribuição-CompartilhaIgual 3.0 Alemanha',
      );
      expect(
        licencaPorExtenso(en, 'cc-by-sa-3.0-de'),
        'Creative Commons Attribution-ShareAlike 3.0 Germany',
      );
    },
  );

  test('código desconhecido aparece como veio, nos dois textos', () {
    expect(licencaCurta(pt, 'gpl-3.0'), 'gpl-3.0');
    expect(licencaPorExtenso(pt, 'gpl-3.0'), 'gpl-3.0');
  });
}
