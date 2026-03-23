import '../../../modules/custo_unidade/models/custo_unidade_importacao_model.dart';

/// Agregação de custos para o Painel Tático consolidado (mesma regra do painel por unidade).
class PainelTaticoConsolidadoLogic {
  PainelTaticoConsolidadoLogic._();

  static const meses = [
    'jan', 'fev', 'mar', 'abr', 'mai', 'jun',
    'jul', 'ago', 'set', 'out', 'nov', 'dez',
  ];

  static String _norm(String s) {
    return s.trim().replaceAll('η', 'ç').replaceAll('α', 'á');
  }

  static double totalGeralAno(CustoUnidadeImportacaoModel imp) {
    for (final l in imp.linhasResumido) {
      if (l.itemCusto.toUpperCase().contains('TOTAL GERAL')) return l.total;
    }
    return 0;
  }

  static double valorCategoriaAno(CustoUnidadeImportacaoModel imp, String nome) {
    final nomeNorm = _norm(nome);
    for (final l in imp.linhasResumido) {
      if (_norm(l.itemCusto) == nomeNorm) return l.total;
    }
    return 0;
  }

  static List<double> totaisMensais(CustoUnidadeImportacaoModel imp) {
    final totalGeral = imp.linhasResumido.cast<LinhaCustoModel?>().firstWhere(
          (l) => l!.itemCusto.toUpperCase().contains('TOTAL GERAL'),
          orElse: () => null,
        );
    if (totalGeral == null) return List.filled(12, 0.0);
    return meses.map((m) => totalGeral.valoresMensais[m] ?? 0.0).toList();
  }

  static List<double> totaisMensaisFiltrados(
    CustoUnidadeImportacaoModel imp,
    bool comRh,
  ) {
    if (comRh) return totaisMensais(imp);
    final material = valorCategoriaAno(imp, 'Material de Consumo');
    final servicos = valorCategoriaAno(imp, 'Serviços de Terceiros');
    final despesas = valorCategoriaAno(imp, 'Despesas Gerais');
    if (material == 0 && servicos == 0 && despesas == 0) {
      return List.filled(12, 0.0);
    }
    final linhasResumido = imp.linhasResumido;
    LinhaCustoModel? getLinha(String nome) {
      final n = _norm(nome);
      for (final l in linhasResumido) {
        if (_norm(l.itemCusto) == n) return l;
      }
      return null;
    }

    final mL = getLinha('Material de Consumo');
    final sL = getLinha('Serviços de Terceiros');
    final dL = getLinha('Despesas Gerais');
    return List.generate(12, (i) {
      final m = meses[i];
      return (mL?.valoresMensais[m] ?? 0) +
          (sL?.valoresMensais[m] ?? 0) +
          (dL?.valoresMensais[m] ?? 0);
    });
  }

  static double totalGeralAnoFiltrado(CustoUnidadeImportacaoModel imp, bool comRh) {
    if (comRh) return totalGeralAno(imp);
    return valorCategoriaAno(imp, 'Material de Consumo') +
        valorCategoriaAno(imp, 'Serviços de Terceiros') +
        valorCategoriaAno(imp, 'Despesas Gerais');
  }

  static double valorCategoriaAnoFiltrado(
    CustoUnidadeImportacaoModel imp,
    String nome,
    bool comRh,
  ) {
    if (!comRh && _norm(nome) == _norm('Pessoal')) return 0;
    return valorCategoriaAno(imp, nome);
  }

  /// Soma listas de 12 meses elemento a elemento.
  static List<double> somarMensais(List<CustoUnidadeImportacaoModel> imps, bool comRh) {
    final acc = List<double>.filled(12, 0);
    for (final imp in imps) {
      final t = totaisMensaisFiltrados(imp, comRh);
      for (var i = 0; i < 12; i++) {
        acc[i] += t[i];
      }
    }
    return acc;
  }

  static double somarTotalGeral(List<CustoUnidadeImportacaoModel> imps, bool comRh) {
    return imps.fold<double>(
      0,
      (s, imp) => s + totalGeralAnoFiltrado(imp, comRh),
    );
  }

  static double somarCategoria(
    List<CustoUnidadeImportacaoModel> imps,
    String nome,
    bool comRh,
  ) {
    return imps.fold<double>(
      0,
      (s, imp) => s + valorCategoriaAnoFiltrado(imp, nome, comRh),
    );
  }
}
