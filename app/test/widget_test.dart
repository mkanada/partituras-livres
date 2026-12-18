import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/extractor.dart';

void main() {
  test('friendlyName sanitiza caracteres invalidos', () {
    final name = Extractor.friendlyName(
      composerDisplay: 'J. S. Bach',
      song: 'Air / "Teste"?',
      hash: 'Qmabc1234567890',
      ext: 'mxl',
    );
    expect(name, contains('J. S. Bach'));
    expect(name, isNot(contains('/')));
    expect(name, isNot(contains('"')));
    expect(name.endsWith('.mxl'), true);
  });

  test('baseName inclui hash curto', () {
    final base = Extractor.baseName(
      composerDisplay: '(Desconhecido)',
      song: 'Helvic Head',
      hash: 'QmbbhLwwmuKqA9MC1ULhojEMGxnxDobsZPJEo69N8nbgTw',
    );
    expect(base, contains('QmbbhLww'));
  });
}
