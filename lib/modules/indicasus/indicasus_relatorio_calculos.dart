import 'models/indicasus_importacao_model.dart';

/// Cálculos compartilhados para relatórios SGS (painel e consolidado).
class IndicasusRelatorioCalculos {
  IndicasusRelatorioCalculos._();

  static final _patternMesAno = RegExp(
    r'(janeiro|fevereiro|mar[cç]o|abril|maio|junho|julho|agosto|setembro|outubro|novembro|dezembro)\s*/\s*\d{4}',
    caseSensitive: false,
  );

  static const _abrevMeses = [
    'jan', 'fev', 'mar', 'abr', 'mai', 'jun',
    'jul', 'ago', 'set', 'out', 'nov', 'dez',
  ];

  static String cellText(dynamic v) {
    if (v == null) return '';
    if (v is num) return v.toString();
    return v.toString();
  }

  static double parseNum(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    final s = v.toString().trim().replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(s) ?? 0;
  }

  static List<String> colunas(IndicasusImportacaoModel imp) {
    if (imp.linhas.isEmpty) return [];
    final primeira = imp.linhas.first;
    final ordem = <String>[];
    for (final k in primeira.keys) {
      final s = k.toString().trim();
      if (s.isNotEmpty && !ordem.contains(s)) ordem.add(s);
    }
    for (final row in imp.linhas) {
      for (final k in row.keys) {
        final s = k.toString().trim();
        if (s.isNotEmpty && !ordem.contains(s)) ordem.add(s);
      }
    }
    return ordem;
  }

  static int indiceMes(String headerOuCelula) {
    final s = headerOuCelula.toLowerCase().trim();
    final i = s.indexOf('/');
    final mes = i >= 0 ? s.substring(0, i).trim() : s;
    const nomes = [
      'janeiro',
      'fevereiro',
      'março',
      'marco',
      'abril',
      'maio',
      'junho',
      'julho',
      'agosto',
      'setembro',
      'outubro',
      'novembro',
      'dezembro'
    ];
    for (var idx = 0; idx < nomes.length; idx++) {
      if (mes.startsWith(nomes[idx])) return idx + 1;
    }
    return 0;
  }

  static List<String> colunasMeses(IndicasusImportacaoModel imp) {
    return colunas(imp).where((c) => _patternMesAno.hasMatch(c)).toList();
  }

  static String? colunaTotal(IndicasusImportacaoModel imp) {
    final cols = colunas(imp);
    final t = cols.where((c) => c.toUpperCase().contains('TOTAL')).toList();
    return t.isNotEmpty ? t.first : null;
  }

  static ({List<String> colunas, List<String> labels}) colunasMesesComFallback(
      IndicasusImportacaoModel imp) {
    final ano = '${imp.anoReferencia % 100}'.padLeft(2, '0');
    final cols = colunas(imp);
    final comMeses = colunasMeses(imp);
    if (comMeses.isNotEmpty) {
      final comIndice = comMeses
          .map((c) => (col: c, idx: indiceMes(c)))
          .where((e) => e.idx >= 1 && e.idx <= 12)
          .toList();
      comIndice.sort((a, b) => a.idx.compareTo(b.idx));
      final vistos = <int>{};
      final unicos = <String>[];
      for (final e in comIndice) {
        if (vistos.contains(e.idx)) continue;
        vistos.add(e.idx);
        unicos.add(e.col);
      }
      final labels = unicos.map((c) {
        final idx = indiceMes(c);
        final abrev = idx >= 1 && idx <= 12
            ? _abrevMeses[idx - 1]
            : (c.length >= 3 ? c.substring(0, 3) : c);
        return ano.isNotEmpty ? '$abrev/$ano' : abrev;
      }).toList();
      return (colunas: unicos, labels: labels);
    }
    final totalCol = colunaTotal(imp);
    final candidatas = cols
        .where((c) => c != totalCol && !(c.toUpperCase().contains('TOTAL')))
        .toList();
    final primeiraLinha =
        imp.linhas.isNotEmpty ? imp.linhas.first : <String, dynamic>{};
    final comIndice = <({String col, int idx})>[];
    for (final c in candidatas) {
      var temNumero = false;
      for (final row in imp.linhas) {
        if (parseNum(row[c]) != 0) {
          temNumero = true;
          break;
        }
      }
      if (!temNumero) continue;
      final cell = cellText(primeiraLinha[c]);
      final idx = _patternMesAno.hasMatch(cell) ? indiceMes(cell) : 0;
      if (idx >= 1 && idx <= 12) comIndice.add((col: c, idx: idx));
    }
    final valorColunas = <String>[];
    if (comIndice.isNotEmpty) {
      comIndice.sort((a, b) => a.idx.compareTo(b.idx));
      final vistos = <int>{};
      for (final e in comIndice) {
        if (vistos.contains(e.idx) || valorColunas.length >= 12) continue;
        vistos.add(e.idx);
        valorColunas.add(e.col);
      }
    }
    if (valorColunas.isEmpty) {
      for (final c in candidatas) {
        if (valorColunas.length >= 12) break;
        var temNumero = false;
        for (final row in imp.linhas) {
          if (parseNum(row[c]) != 0) {
            temNumero = true;
            break;
          }
        }
        if (temNumero) valorColunas.add(c);
      }
    }
    if (valorColunas.isEmpty) return (colunas: [], labels: []);
    final labels = valorColunas.asMap().entries.map((e) {
      final col = e.value;
      final cell = cellText(primeiraLinha[col]);
      final idx = _patternMesAno.hasMatch(cell) ? indiceMes(cell) : 0;
      final abrev = idx >= 1 && idx <= 12
          ? _abrevMeses[idx - 1]
          : (e.key < _abrevMeses.length ? _abrevMeses[e.key] : col);
      return ano.isNotEmpty ? '$abrev/$ano' : abrev;
    }).toList();
    return (colunas: valorColunas, labels: labels);
  }

  static List<double> totaisPorColunas(
      IndicasusImportacaoModel imp, List<String> colunasList) {
    return colunasList.map((col) {
      var sum = 0.0;
      for (final row in imp.linhas) {
        sum += parseNum(row[col]);
      }
      return sum;
    }).toList();
  }

  /// Mesma lógica do KPI "Soma total" do Painel SGS.
  static double somaGeralImportacao(IndicasusImportacaoModel imp) {
    final colT = colunaTotal(imp);
    final periodoColunas = colunasMesesComFallback(imp).colunas;
    var somaGeral = 0.0;
    for (final row in imp.linhas) {
      if (colT != null) {
        somaGeral += parseNum(row[colT]);
      }
    }
    if (somaGeral == 0 && periodoColunas.isNotEmpty) {
      somaGeral = 0;
      for (final row in imp.linhas) {
        for (final c in periodoColunas) {
          somaGeral += parseNum(row[c]);
        }
      }
    }
    return somaGeral;
  }

  static IndicasusImportacaoModel? maisRecente(
      List<IndicasusImportacaoModel> lista) {
    if (lista.isEmpty) return null;
    lista.sort((a, b) {
      final da = a.updatedAt ?? a.createdAt;
      final db = b.updatedAt ?? b.createdAt;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
    return lista.first;
  }
}
