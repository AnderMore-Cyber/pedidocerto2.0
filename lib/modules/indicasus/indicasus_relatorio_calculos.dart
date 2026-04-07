import 'models/indicasus_importacao_model.dart';

/// Cálculos compartilhados para relatórios ApuraSUS (painel e consolidado).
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

  /// Coluna de texto tipo «Conta» / descrição da linha (rótulo do relatório ApuraSUS).
  static String? colunaDescricaoConta(IndicasusImportacaoModel imp) {
    final cols = colunas(imp);
    for (final c in cols) {
      final s = c.trim().toUpperCase();
      if (s == 'CONTA' ||
          s == 'DESCRIÇÃO' ||
          s == 'DESCRICAO' ||
          s == 'DESCRITIVO') {
        return c;
      }
    }
    final totalCol = colunaTotal(imp);
    for (final c in cols) {
      if (c == totalCol) continue;
      if (_patternMesAno.hasMatch(c)) continue;
      final u = c.toUpperCase();
      if (u.contains('TOTAL') && _patternMesAno.hasMatch(c)) continue;
      return c;
    }
    return cols.isNotEmpty ? cols.first : null;
  }

  /// Linha do relatório que corresponde ao total mensal de custeio (TTC), como no Excel.
  /// Evita somar todas as linhas (detalhes + subtotais), que inflaciona o valor.
  static Map<String, dynamic>? linhaResumoCusteioPreferida(
      IndicasusImportacaoModel imp) {
    bool match(dynamic v) {
      final s = cellText(v).trim();
      if (s.length < 8) return false;
      final u = s.toUpperCase();
      return u.contains('TOTAL MENSAL') &&
          u.contains('CUSTEIO') &&
          !u.contains('INVESTIMENTO');
    }

    final colDesc = colunaDescricaoConta(imp);
    if (colDesc != null) {
      for (final row in imp.linhas) {
        if (match(row[colDesc])) return row;
      }
    }
    for (final row in imp.linhas) {
      for (final v in row.values) {
        if (match(v)) return row;
      }
    }
    return null;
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
    final linhaTtc = linhaResumoCusteioPreferida(imp);
    if (linhaTtc != null) {
      return colunasList.map((col) => parseNum(linhaTtc[col])).toList();
    }
    return colunasList.map((col) {
      var sum = 0.0;
      for (final row in imp.linhas) {
        sum += parseNum(row[col]);
      }
      return sum;
    }).toList();
  }

  /// Mesma lógica do KPI "Soma total" do painel de indicadores (alinha ao TOTAL MENSAL DE CUSTEIO — TTC).
  static double somaGeralImportacao(IndicasusImportacaoModel imp) {
    final linhaTtc = linhaResumoCusteioPreferida(imp);
    final colT = colunaTotal(imp);
    final periodoColunas = colunasMesesComFallback(imp).colunas;

    if (linhaTtc != null) {
      if (colT != null) {
        final v = parseNum(linhaTtc[colT]);
        if (v.abs() > 0.01) return v;
      }
      if (periodoColunas.isNotEmpty) {
        var s = 0.0;
        for (final c in periodoColunas) {
          s += parseNum(linhaTtc[c]);
        }
        return s;
      }
    }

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

  /// Coluna com texto descritivo para classificação (gráfico de categorias).
  static String colunaCategoriaDescricao(IndicasusImportacaoModel imp) {
    final cols = colunas(imp);
    if (cols.isEmpty) return '';
    final colTotal = colunaTotal(imp);
    final periodoColunas = colunasMesesComFallback(imp).colunas;
    final candidatas = cols
        .where((c) => c != colTotal && !periodoColunas.contains(c))
        .toList();
    if (candidatas.isEmpty) return cols.first;

    String? melhor;
    var melhorScore = -1;
    for (final col in candidatas) {
      var score = 0;
      for (final row in imp.linhas) {
        final t = cellText(row[col]);
        if (t.isEmpty) continue;
        if (t.contains(' - ')) score += 3;
        if (t.length > 25) score += 2;
        if (t.length > 15) score += 1;
        if (parseNum(t) != 0 && t.length < 15) score -= 2;
      }
      if (score > melhorScore) {
        melhorScore = score;
        melhor = col;
      }
    }
    return melhor ?? candidatas.first;
  }

  static bool linhaEhAgregadoParaDistribuicao(String label) {
    final t = label.trim();
    if (t.isEmpty) return false;
    final u = t.toUpperCase();
    if (u.contains('TOTAL MENSAL DE CUSTEIO')) return false;
    if (u.contains('TOTAL GERAL') &&
        u.contains('CUSTEIO') &&
        u.contains('INVESTIMENTO')) {
      return false;
    }
    if (u.contains('INVESTIMENTOS COM RECURSO') && u.contains('IRE')) {
      return false;
    }
    if (u.startsWith('TOTAL')) return true;
    return RegExp(r'^\d+\.?\d*\s+\S').hasMatch(t);
  }

  /// Valores por categoria (mesma regra do painel por unidade — pizza).
  static List<({String nome, double valor})> distribuicaoPorCategorias(
      IndicasusImportacaoModel imp) {
    final cols = colunas(imp);
    if (cols.isEmpty || imp.linhas.isEmpty) return [];
    final colCategoria = colunaCategoriaDescricao(imp);
    final colTotal = colunaTotal(imp);
    final periodoColunas = colunasMesesComFallback(imp).colunas;
    final linhaTtc = linhaResumoCusteioPreferida(imp);
    final map = <String, double>{};
    for (final row in imp.linhas) {
      if (linhaTtc != null && identical(row, linhaTtc)) continue;
      final label = cellText(row[colCategoria]);
      if (label.isEmpty) continue;
      if (!linhaEhAgregadoParaDistribuicao(label)) continue;
      double val = 0;
      if (colTotal != null) val = parseNum(row[colTotal]);
      if (val == 0 && periodoColunas.isNotEmpty) {
        for (final c in periodoColunas) {
          val += parseNum(row[c]);
        }
      }
      map[label] = (map[label] ?? 0) + val;
    }
    return map.entries
        .map((e) => (
              nome: e.key.length > 50 ? '${e.key.substring(0, 50)}...' : e.key,
              valor: e.value
            ))
        .where((e) => e.valor > 0)
        .toList()
      ..sort((a, b) => b.valor.compareTo(a.valor));
  }

  /// Soma categorias de várias importações (ex.: todas as unidades no ano).
  static List<({String nome, double valor})>
      distribuicaoPorCategoriasConsolidadoListaCompleta(
    List<IndicasusImportacaoModel> importacoes,
  ) {
    final map = <String, double>{};
    for (final imp in importacoes) {
      for (final e in distribuicaoPorCategorias(imp)) {
        map[e.nome] = (map[e.nome] ?? 0) + e.valor;
      }
    }
    return map.entries
        .map((e) => (nome: e.key, valor: e.value))
        .where((e) => e.valor > 0)
        .toList()
      ..sort((a, b) => b.valor.compareTo(a.valor));
  }
}
