import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/download/nomes.dart';

void main() {
  test('sanitiza caracteres inválidos em nome de arquivo', () {
    final nome = nomeLegivel(
      composerDisplay: 'J. S. Bach',
      song: 'Air / "Teste"?',
      hash: 'Qmabc1234567890',
      ext: 'mxl',
    );
    expect(nome, 'J. S. Bach - Air _ _Teste____Qmabc123.mxl');
  });

  test('hash curto no fim evita colisão entre obras com o mesmo título', () {
    final a = nomeLegivel(
      composerDisplay: '(Desconhecido)',
      song: 'Helvic Head',
      hash: 'QmbbhLwwmuKqA9MC1ULhojEMGxnxDobsZPJEo69N8nbgTw',
      ext: 'mid',
    );
    expect(a, '(Desconhecido) - Helvic Head__QmbbhLww.mid');
  });

  test('fora do PDMX, o nome leva o identificador inteiro', () {
    String nome(String hash) => nomeLegivel(
      composerDisplay: 'J. S. Bach',
      song: 'Menuet',
      hash: hash,
      ext: 'mxl',
    );
    expect(nome('mutopia-74'), 'J. S. Bach - Menuet__mutopia-74.mxl');
    expect(nome('mutopia-75'), isNot(nome('mutopia-74')));
  });

  test('nome longo é cortado em 100 caracteres; vazio vira "partitura"', () {
    final longo = nomeLegivel(
      composerDisplay: 'A' * 150,
      song: 'B',
      hash: 'Qm12345678',
      ext: 'mxl',
    );
    expect(longo.split('__').first.length, 100);

    final vazio = nomeLegivel(
      composerDisplay: '',
      song: '',
      hash: 'Qm12345678',
      ext: 'mid',
    );
    expect(vazio, 'partitura__Qm123456.mid');
  });
}
