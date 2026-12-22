import '../l10n/gerado/app_localizations.dart';

/// Textos das licenças do índice (passo 19). O código vem de `works.license`:
/// `publicdomain`, `cc-zero`, `cc-by-<versão>` ou `cc-by-sa-<versão>`. Código
/// desconhecido aparece como está, para não sumir uma licença nova.
final _cc = RegExp(r'^cc-(by|by-sa)-(\d\.\d)$');

/// CC BY-SA 3.0 da Alemanha, do piano-midi.de (passo 09): a única licença com sufixo.
final _ccSaDe = RegExp(r'^cc-by-sa-(\d\.\d)-de$');

/// Versão curta, para a lista: "CC0", "CC BY 4.0", "CC BY-SA 3.0", "CC BY-SA 3.0 DE".
String licencaCurta(AppLocalizations l, String codigo) {
  if (codigo == 'publicdomain') return l.licPublicDomain;
  if (codigo == 'cc-zero') return 'CC0';
  final de = _ccSaDe.firstMatch(codigo);
  if (de != null) return 'CC BY-SA ${de.group(1)} DE';
  final m = _cc.firstMatch(codigo);
  if (m == null) return codigo;
  return 'CC ${m.group(1)!.toUpperCase()} ${m.group(2)}';
}

/// Nome completo, para a ficha da obra.
String licencaPorExtenso(AppLocalizations l, String codigo) {
  if (codigo == 'publicdomain') return l.licPublicDomain;
  if (codigo == 'cc-zero') return l.licCc0;
  final de = _ccSaDe.firstMatch(codigo);
  if (de != null) return l.licCcBySaDe(de.group(1)!);
  final m = _cc.firstMatch(codigo);
  if (m == null) return codigo;
  return m.group(1) == 'by-sa'
      ? l.licCcBySa(m.group(2)!)
      : l.licCcBy(m.group(2)!);
}
