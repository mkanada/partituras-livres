import 'package:flutter_test/flutter_test.dart';
import 'package:partituras_livres/catalog/catalog.dart';
import 'package:partituras_livres/ui/estado_app.dart';

void main() {
  group('FiltroObras', () {
    test('padrão: faixa inteira, sem duplicatas, ordem da lista', () {
      const f = FiltroObras();
      expect(f.faixaCompleta, isTrue);
      expect(f.minNivel, isNull);
      expect(f.maxNivel, isNull);
      expect(f.semDuplicatas, isTrue);
      // "sem duplicatas" já vem ligado, então o padrão não conta como filtro.
      expect(f.ativo, isFalse);
    });

    test('faixa parcial vira limites para o catálogo', () {
      final f = const FiltroObras().copiarCom(nivelMin: 10, nivelMax: 40);
      expect(f.minNivel, 10);
      expect(f.maxNivel, 40);
      expect(f.ativo, isTrue);
    });

    test('ordem escolhida e depois limpa com semOrdem', () {
      final com = const FiltroObras().copiarCom(ordem: Ordem.popularidade);
      expect(com.ordem, Ordem.popularidade);
      expect(com.ativo, isTrue);
      final sem = com.copiarCom(semOrdem: true);
      expect(sem.ordem, isNull);
      expect(sem.ativo, isFalse);
    });

    test('nota mínima: 0 é qualquer nota; acima de 0 vira mínimo', () {
      const f = FiltroObras();
      expect(f.minEstrelas, isNull);
      final com = f.copiarCom(estrelasMin: 4.0);
      expect(com.minEstrelas, 4.0);
      expect(com.ativo, isTrue);
      final sem = com.copiarCom(estrelasMin: 0);
      expect(sem.minEstrelas, isNull);
      expect(sem.ativo, isFalse);
    });

    test('origem: todas por padrão; escolher uma liga o filtro', () {
      const f = FiltroObras();
      expect(f.origem, isNull);
      final com = f.copiarCom(origem: kOrigemMutopia);
      expect(com.origem, kOrigemMutopia);
      expect(com.ativo, isTrue);
      // outro campo mudado não perde a origem
      expect(com.copiarCom(nivelMin: 10).origem, kOrigemMutopia);
      final sem = com.copiarCom(todasOrigens: true);
      expect(sem.origem, isNull);
      expect(sem.ativo, isFalse);
    });

    test('mostrar duplicatas é um filtro desligado', () {
      final f = const FiltroObras().copiarCom(semDuplicatas: false);
      expect(f.semDuplicatas, isFalse);
      expect(f.ativo, isTrue);
    });
  });

  group('FormatoDownload', () {
    test('chave salva e lida de volta; desconhecida cai em ambos', () {
      for (final f in FormatoDownload.values) {
        expect(FormatoDownload.deChave(f.chave), f);
      }
      expect(FormatoDownload.deChave(null), FormatoDownload.ambos);
      expect(FormatoDownload.deChave('lixo'), FormatoDownload.ambos);
    });

    test('mxl e mid dizem o que baixar', () {
      expect(FormatoDownload.mxl.temMxl, isTrue);
      expect(FormatoDownload.mxl.temMid, isFalse);
      expect(FormatoDownload.mid.temMxl, isFalse);
      expect(FormatoDownload.mid.temMid, isTrue);
      expect(
        FormatoDownload.ambos.temMxl && FormatoDownload.ambos.temMid,
        isTrue,
      );
    });
  });
}
