import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'diag_log.dart';
import 'diag_storage.dart';

/// Nome do zip: `partituras-diag-AAAAMMDD-HHMMSS.zip`.
String nomeRelatorio(DateTime em) {
  String dois(int n) => n.toString().padLeft(2, '0');
  return 'partituras-diag-${em.year}${dois(em.month)}${dois(em.day)}-'
      '${dois(em.hour)}${dois(em.minute)}${dois(em.second)}.zip';
}

/// Monta o zip do relatório, em memória:
///
/// - `relatorio.txt`: o relato de quem enviou e as medições (`[tempo]`) e erros
///   mais recentes, para ler sem ferramenta;
/// - `estado.json`: os retratos de [DiagLog.snapshot] (aparelho, catálogo...);
/// - `logs/<chave>.log`: o `app.log` e as sessões guardadas, por completo.
Uint8List montarRelatorioZip({
  required DateTime em,
  required String oQueAconteceu,
  required DiagStorage storage,
  required Map<String, Object?> estado,
}) {
  final chaves = storage.keys().toList();
  final logs = {for (final k in chaves) k: storage.read(k)};

  final arquivo = Archive()
    ..addFile(
      ArchiveFile.string(
        'relatorio.txt',
        _relatorioTexto(em, oQueAconteceu, logs[DiagLog.chaveApp] ?? ''),
      ),
    )
    ..addFile(
      ArchiveFile.string(
        'estado.json',
        JsonEncoder.withIndent('  ', (o) => o.toString()).convert(estado),
      ),
    );
  for (final e in logs.entries) {
    arquivo.addFile(ArchiveFile.string('logs/${e.key}.log', e.value));
  }
  return ZipEncoder().encodeBytes(arquivo);
}

/// Limite de linhas de medição no resumo do relatório.
const int _maxLinhasResumo = 300;

/// O resumo sai do `app.log`, que tem todas as aberturas (as sessões repetem
/// as mesmas linhas).
String _relatorioTexto(DateTime em, String oQueAconteceu, String appLog) {
  final resumo = [
    for (final l in appLog.split('\n').reversed)
      if (l.contains('[tempo]') || l.contains('[erro]')) l,
  ].take(_maxLinhasResumo).toList();

  final texto = oQueAconteceu.trim();
  return [
    'Partituras Livres: relatório de diagnóstico',
    'Gerado em: ${em.toIso8601String()}',
    '',
    'O que a pessoa escreveu:',
    texto.isEmpty ? '(nada)' : texto,
    '',
    'Arquivos neste zip:',
    '  estado.json: aparelho, versão e estado da tela na hora do envio.',
    '  logs/: registros do app; cada sessão é uma abertura do app.',
    '',
    'Medições e erros, mais recentes primeiro (de logs/app.log):',
    if (resumo.isEmpty) '  (nenhuma)' else ...resumo,
    '',
  ].join('\n');
}
