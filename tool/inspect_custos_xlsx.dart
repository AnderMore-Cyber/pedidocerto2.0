import 'dart:io';

import 'package:pedidocerto/modules/custo_unidade/services/custos_hospitalares_xlsx_parser.dart';

/// Uso: dart run tool/inspect_custos_xlsx.dart
void main() {
  final f = File('tool/custos_sample_2024.xlsx');
  if (!f.existsSync()) {
    stderr.writeln(
      'Coloque uma cópia da planilha em tool/custos_sample_2024.xlsx para inspecionar.',
    );
    exit(1);
  }
  final bytes = f.readAsBytesSync();
  final map = CustosHospitalaresXlsxParser.parseBytes(bytes);
  print('Abas reconhecidas: ${map.keys.toList()}');
  for (final e in map.entries) {
    final p = e.value;
    print('\n=== Aba: ${e.key} ===');
    print('Hospitais (blocos): ${p.hospitais.length}');
    for (final h in p.hospitais.take(5)) {
      print('  - ${h.nomeHospital} | cols meses=${h.indicesMeses.length}');
    }
    if (p.hospitais.length > 5) print('  ...');
    print('Linhas resumo (totais): ${p.linhasResumo.length}');
    for (final r in p.linhasResumo) {
      print('  L${r.indiceLinha}: ${r.rotulo}');
    }
    print('Hierarquia conta: ${p.hierarquiaContaCusteio.length} linhas');
    print('--- Linhas coluna A com TOTAL / TTC (amostra) ---');
    for (var r = 2; r < p.linhasDados.length && r < 400; r++) {
      final row = p.linhasDados[r];
      if (row.isEmpty) continue;
      final a = row[0]?.toString() ?? '';
      final u = a.toUpperCase();
      if (u.contains('TOTAL') ||
          u.contains('TTC') ||
          u.contains('SUBTOTAL') ||
          u.contains('CUSTEIO')) {
        print('L$r: ${a.length > 120 ? '${a.substring(0, 117)}...' : a}');
      }
    }
    if (p.linhasDados.isNotEmpty) {
      print('Primeira linha (row0): ${p.linhasDados[0]}');
      if (p.linhasDados.length > 1) print('Segunda linha (row1): ${p.linhasDados[1]}');
      if (p.linhasDados.length > 2) print('Terceira linha (row2): ${p.linhasDados[2]}');
    }
    final pref = CustosHospitalaresXlsxParser.indiceLinhaResumoPreferida(p.linhasResumo);
    print('Linha preferida: $pref');
    if (pref != null) {
      final res = p.montarResumoPorHospital(indiceLinhaResumo: pref);
      print('Resumo por hospital: ${res.length} linhas');
      for (final r in res.take(3)) {
        print('  ${r.nomeHospital} total=${r.totalAnual} pendente=${r.pendente}');
      }
    }
  }
}
