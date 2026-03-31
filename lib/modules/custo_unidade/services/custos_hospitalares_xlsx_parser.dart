import 'dart:typed_data';

import 'package:spreadsheet_decoder/spreadsheet_decoder.dart';

/// Bloco de colunas de um hospital no layout «Hospital: Mês/ano» (planilha exportada).
class CustosHospHospitalColuna {
  const CustosHospHospitalColuna({
    required this.nomeHospital,
    required this.indicesMeses,
    this.indiceTotalAcumulado,
    this.indiceMediaMensal,
  });

  final String nomeHospital;
  /// Índices das 12 colunas de meses (ordem jan→dez esperada).
  final List<int> indicesMeses;
  final int? indiceTotalAcumulado;
  final int? indiceMediaMensal;
}

/// Linha de resumo detectada (rótulo da coluna A).
class CustosHospLinhaResumo {
  const CustosHospLinhaResumo({
    required this.indiceLinha,
    required this.rotulo,
  });

  final int indiceLinha;
  final String rotulo;
}

/// Resultado do parse de uma aba.
class CustosHospPlanilhaParse {
  const CustosHospPlanilhaParse({
    required this.nomeAba,
    required this.hospitais,
    required this.linhasResumo,
    required this.linhasDados,
    required this.rotulosMeses,
    required this.anoCompetencia,
  });

  final String nomeAba;
  final List<CustosHospHospitalColuna> hospitais;
  final List<CustosHospLinhaResumo> linhasResumo;
  final List<List<dynamic>> linhasDados;
  /// Rótulos curtos por coluna de mês (ex.: jan/24), alinhados a [indicesMeses] do 1º hospital.
  final List<String> rotulosMeses;
  final int? anoCompetencia;

  /// Matriz: um registro por hospital (meses + total da linha de resumo).
  List<CustosHospHospitalResumo> montarResumoPorHospital({
    required int indiceLinhaResumo,
  }) {
    if (indiceLinhaResumo < 0 || indiceLinhaResumo >= linhasDados.length) {
      return [];
    }
    final row = linhasDados[indiceLinhaResumo];
    final out = <CustosHospHospitalResumo>[];
    for (final h in hospitais) {
      final meses = <double?>[];
      for (final ci in h.indicesMeses) {
        meses.add(_parseNum(row.length > ci ? row[ci] : null));
      }
      double? total;
      final ti = h.indiceTotalAcumulado;
      if (ti != null && row.length > ti) {
        total = _parseNum(row[ti]);
      }
      out.add(
        CustosHospHospitalResumo(
          nomeHospital: h.nomeHospital,
          valoresMeses: meses,
          totalAnual: total,
        ),
      );
    }
    return out;
  }
}

class CustosHospHospitalResumo {
  const CustosHospHospitalResumo({
    required this.nomeHospital,
    required this.valoresMeses,
    this.totalAnual,
  });

  final String nomeHospital;
  final List<double?> valoresMeses;
  final double? totalAnual;

  bool get pendente {
    var s = 0.0;
    var tem = false;
    for (final v in valoresMeses) {
      if (v != null) {
        tem = true;
        s += v.abs();
      }
    }
    if (totalAnual != null) {
      tem = true;
      s += totalAnual!.abs();
    }
    return !tem || s < 0.01;
  }
}

double? _parseNum(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  final s = v.toString().trim().replaceAll('.', '').replaceAll(',', '.');
  if (s.isEmpty) return null;
  return double.tryParse(s);
}

String _str(dynamic v) => v?.toString().trim() ?? '';

/// Parser para arquivos no formato «Custos Hospitalares» (wide: hospitais em blocos de colunas).
class CustosHospitalaresXlsxParser {
  CustosHospitalaresXlsxParser._();

  static const _mesesPt = <String, String>{
    'janeiro': 'jan',
    'fevereiro': 'fev',
    'março': 'mar',
    'marco': 'mar',
    'abril': 'abr',
    'maio': 'mai',
    'junho': 'jun',
    'julho': 'jul',
    'agosto': 'ago',
    'setembro': 'set',
    'outubro': 'out',
    'novembro': 'nov',
    'dezembro': 'dez',
  };

  /// Decodifica todas as abas e metadados.
  static Map<String, CustosHospPlanilhaParse> parseBytes(Uint8List bytes) {
    final dec = SpreadsheetDecoder.decodeBytes(bytes, update: true);
    final out = <String, CustosHospPlanilhaParse>{};
    for (final e in dec.tables.entries) {
      final t = e.value;
      if (t.rows.isEmpty) continue;
      final parsed = _parseSheet(e.key, t.rows);
      if (parsed != null) out[e.key] = parsed;
    }
    return out;
  }

  static CustosHospPlanilhaParse? _parseSheet(
    String nomeAba,
    List<List<dynamic>> rows,
  ) {
    if (rows.length < 3) return null;
    final header = rows[0];
    final blocks = _parseHospitalBlocks(header);
    if (blocks.isEmpty) return null;

    final rotulosMeses = _rotulosMesesDoPrimeiroBloco(header, blocks.first);
    final ano = _anoDosRotulos(rotulosMeses, header, blocks.first);

    final resumo = _detectarLinhasResumo(rows);

    return CustosHospPlanilhaParse(
      nomeAba: nomeAba,
      hospitais: blocks,
      linhasResumo: resumo,
      linhasDados: rows,
      rotulosMeses: rotulosMeses,
      anoCompetencia: ano,
    );
  }

  static List<CustosHospHospitalColuna> _parseHospitalBlocks(List<dynamic> row0) {
    final out = <CustosHospHospitalColuna>[];
    var c = 1;
    final max = row0.length;
    while (c < max) {
      final cell = _str(row0[c]);
      if (cell.isEmpty) {
        c++;
        continue;
      }
      final idx = cell.indexOf(':');
      if (idx <= 0) {
        c++;
        continue;
      }
      final nomeHosp = cell.substring(0, idx).trim();
      final mesCols = <int>[];
      int? totalI;
      int? mediaI;
      while (c < max) {
        final cc = _str(row0[c]);
        if (cc.isEmpty) break;
        final i2 = cc.indexOf(':');
        if (i2 <= 0) break;
        final h2 = cc.substring(0, i2).trim();
        if (h2 != nomeHosp) break;
        final sub = cc.substring(i2 + 1).trim().toLowerCase();
        final norm = sub
            .replaceAll('á', 'a')
            .replaceAll('é', 'e')
            .replaceAll('í', 'i')
            .replaceAll('ó', 'o')
            .replaceAll('ú', 'u')
            .replaceAll('ã', 'a')
            .replaceAll('ç', 'c');
        if (norm.contains('total') && norm.contains('acumulado')) {
          totalI = c;
        } else if (norm.contains('media')) {
          mediaI = c;
        } else {
          mesCols.add(c);
        }
        c++;
      }
      if (mesCols.isNotEmpty) {
        out.add(
          CustosHospHospitalColuna(
            nomeHospital: nomeHosp,
            indicesMeses: mesCols,
            indiceTotalAcumulado: totalI,
            indiceMediaMensal: mediaI,
          ),
        );
      }
    }
    return out;
  }

  static List<String> _rotulosMesesDoPrimeiroBloco(
    List<dynamic> row0,
    CustosHospHospitalColuna primeiro,
  ) {
    final r = <String>[];
    for (final ci in primeiro.indicesMeses) {
      final cell = ci < row0.length ? _str(row0[ci]) : '';
      final short = _rotuloMesCurto(cell);
      r.add(short);
    }
    return r;
  }

  static String _rotuloMesCurto(String cell) {
    final idx = cell.indexOf(':');
    if (idx < 0) return cell;
    final rest = cell.substring(idx + 1).trim();
    final slash = rest.indexOf('/');
    if (slash < 0) return rest;
    final mesNome = rest.substring(0, slash).trim().toLowerCase();
    final ano = rest.substring(slash + 1).trim();
    final pref = _mesesPt[mesNome] ?? mesNome.substring(0, mesNome.length.clamp(0, 3));
    final ano2 = ano.length >= 2 ? ano.substring(ano.length - 2) : ano;
    return '$pref/$ano2';
  }

  static int? _anoDosRotulos(
    List<String> rotulosMeses,
    List<dynamic> row0,
    CustosHospHospitalColuna primeiro,
  ) {
    if (primeiro.indicesMeses.isEmpty) return null;
    final cell = primeiro.indicesMeses.first < row0.length
        ? _str(row0[primeiro.indicesMeses.first])
        : '';
    final idx = cell.indexOf(':');
    if (idx < 0) return null;
    final rest = cell.substring(idx + 1).trim();
    final slash = rest.indexOf('/');
    if (slash < 0) return null;
    final ano = rest.substring(slash + 1).trim();
    return int.tryParse(ano.length >= 4 ? ano.substring(0, 4) : ano);
  }

  static List<CustosHospLinhaResumo> _detectarLinhasResumo(List<List<dynamic>> rows) {
    final out = <CustosHospLinhaResumo>[];
    for (var r = 2; r < rows.length; r++) {
      final row = rows[r];
      if (row.isEmpty) continue;
      final label = _str(row[0]);
      if (label.isEmpty) continue;
      final up = label.toUpperCase();
      if (up.contains('ATUALIZADA EM')) continue;
      if (_pareceRodapeAutor(label)) continue;
      if (up.contains('TOTALGERAL') ||
          (up.contains('TOTAL') &&
              up.contains('GERAL') &&
              (up.contains('CUSTEIO') || up.contains('INVESTIMENTO')))) {
        out.add(CustosHospLinhaResumo(indiceLinha: r, rotulo: label));
      }
    }
    return out;
  }

  static bool _pareceRodapeAutor(String label) {
    final t = label.toLowerCase();
    return t.length < 80 &&
        !t.contains('total') &&
        !t.contains('serviços') &&
        !t.contains('servicos');
  }

  /// Escolhe a linha de total mais adequada (prioriza TOTALGERAL = CUSTEIO + INVESTIMENTO).
  static int? indiceLinhaResumoPreferida(List<CustosHospLinhaResumo> opcoes) {
    if (opcoes.isEmpty) return null;
    for (final o in opcoes) {
      final u = o.rotulo.toUpperCase();
      if (u.contains('TOTALGERAL') && u.contains('CUSTEIO') && u.contains('INVESTIMENTO')) {
        return o.indiceLinha;
      }
    }
    return opcoes.last.indiceLinha;
  }
}
