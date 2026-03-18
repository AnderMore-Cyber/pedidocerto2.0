import 'package:supabase_flutter/supabase_flutter.dart';

/// Linha da tabela cnes_servicoclassificacao_novo (serviços e classificações por CNES).
class CnesServicoClassificacaoRow {
  CnesServicoClassificacaoRow({
    this.ano,
    this.codigoCnes,
    this.servicoNome,
    this.classificacaoNome,
    this.classificacaoTipo,
    this.qtdServicoClassificacao,
  });

  final String? ano;
  final String? codigoCnes;
  final String? servicoNome;
  final String? classificacaoNome;
  final String? classificacaoTipo;
  final String? qtdServicoClassificacao;

  int get qtdInt => int.tryParse(qtdServicoClassificacao ?? '') ?? 0;

  factory CnesServicoClassificacaoRow.fromJson(Map<String, dynamic> json) {
    return CnesServicoClassificacaoRow(
      ano: json['ano']?.toString(),
      codigoCnes: json['codigo_cnes']?.toString(),
      servicoNome: json['servico_nome']?.toString(),
      classificacaoNome: json['classificacao_nome']?.toString(),
      classificacaoTipo: json['classificacao_tipo']?.toString(),
      qtdServicoClassificacao: json['qtd_servico_classificacao']?.toString(),
    );
  }
}

/// Resumo para exibição: ClassificacaoNome → lista de ServicoNome (e opcionalmente qtd).
class CnesServicoClassificacaoResumo {
  CnesServicoClassificacaoResumo({
    required this.ano,
    required this.classificacaoParaServicos,
  });

  final String ano;
  /// Classificação → lista de (nome do serviço, quantidade quando houver)
  final Map<String, List<ServicoQtd>> classificacaoParaServicos;
}

class ServicoQtd {
  ServicoQtd({required this.servicoNome, this.qtd = 0});
  final String servicoNome;
  final int qtd;
}

/// ClassificacaoNome + QtdServicoClassificacao (para exibir ao expandir ServicoNome).
class ClassificacaoQtd {
  ClassificacaoQtd({required this.classificacaoNome, this.qtd = 0});
  final String classificacaoNome;
  final int qtd;
}

/// Resumo por ServicoNome: ao clicar em ServicoNome aparece ClassificacaoNome e QtdServicoClassificacao.
class CnesServicoPorServicoResumo {
  CnesServicoPorServicoResumo({
    required this.ano,
    required this.servicoParaClassificacoes,
    required this.totalQtd,
  });

  final String ano;
  /// ServicoNome → lista de (ClassificacaoNome, QtdServicoClassificacao)
  final Map<String, List<ClassificacaoQtd>> servicoParaClassificacoes;
  final int totalQtd;
}

class CnesServicoClassificacaoRepository {
  final _supabase = Supabase.instance.client;

  /// Busca serviços/classificação por código CNES e ano. (Tabela não possui mes.)
  /// Aceita CodigoCNES no banco como "2604434" ou "2604434.0" (Excel numérico).
  Future<List<CnesServicoClassificacaoRow>> getPorCnesAno(String codigoCnes, String ano) async {
    final trimmed = codigoCnes.trim();
    if (trimmed.isEmpty || ano.trim().isEmpty) return [];
    try {
      final res = await _supabase
          .from('cnes_servicoclassificacao_novo')
          .select('ano,codigo_cnes,servico_nome,classificacao_nome,classificacao_tipo,qtd_servico_classificacao')
          .eq('ano', ano.trim())
          .or('codigo_cnes.eq.$trimmed,codigo_cnes.eq.$trimmed.0')
          .limit(5000);
      return (res as List)
          .map((e) => CnesServicoClassificacaoRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Busca por CNES usando o ano mais recente que tiver dados.
  /// Ordem: 2026 até 2019 (dados reais do CNES costumam estar em 2021, 2020, 2019).
  /// Retorna (rows, anoUsado) para exibir a lista ServicoNome + ClassificacaoNome na tela da unidade.
  Future<({List<CnesServicoClassificacaoRow> rows, String ano})> getPorCnesAnoMaisRecente(String codigoCnes) async {
    const anos = ['2026', '2025', '2024', '2023', '2022', '2021', '2020', '2019'];
    for (final ano in anos) {
      final List<CnesServicoClassificacaoRow> rows = await getPorCnesAno(codigoCnes, ano);
      if (rows.isNotEmpty) return (rows: rows, ano: ano);
    }
    return (rows: <CnesServicoClassificacaoRow>[], ano: '');
  }

  /// Busca serviços/classificação para múltiplos CNES usando o ano mais recente que tiver dados.
  /// Usado no painel consolidado (Visão geral). Ordem: 2026 até 2019.
  Future<({List<CnesServicoClassificacaoRow> rows, String ano})> getPorCnesListaAnoMaisRecente(List<String> codigosCnes) async {
    if (codigosCnes.isEmpty) return (rows: <CnesServicoClassificacaoRow>[], ano: '');
    const anos = ['2026', '2025', '2024', '2023', '2022', '2021', '2020', '2019'];
    for (final ano in anos) {
      final List<CnesServicoClassificacaoRow> rows = await getPorCnesListaAno(codigosCnes, ano);
      if (rows.isNotEmpty) return (rows: rows, ano: ano);
    }
    return (rows: <CnesServicoClassificacaoRow>[], ano: '');
  }

  /// Busca serviços/classificação para múltiplos CNES e ano (dashboard consolidado).
  /// Inclui variante ".0" do CNES para bater com dados importados do Excel como número.
  Future<List<CnesServicoClassificacaoRow>> getPorCnesListaAno(List<String> codigosCnes, String ano) async {
    final set = <String>{};
    for (final c in codigosCnes) {
      final t = c.trim();
      if (t.isEmpty) continue;
      set.add(t);
      set.add('$t.0');
    }
    final list = set.toList();
    if (list.isEmpty || ano.trim().isEmpty) return [];
    try {
      final res = await _supabase
          .from('cnes_servicoclassificacao_novo')
          .select('ano,codigo_cnes,servico_nome,classificacao_nome,classificacao_tipo,qtd_servico_classificacao')
          .inFilter('codigo_cnes', list)
          .eq('ano', ano.trim())
          .limit(15000);
      return (res as List)
          .map((e) => CnesServicoClassificacaoRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Agrupa por ClassificacaoNome e explode para lista de ServicoNome (com qtd).
  static CnesServicoClassificacaoResumo? resumo(List<CnesServicoClassificacaoRow> rows, String ano) {
    if (rows.isEmpty) return null;
    final map = <String, Map<String, int>>{};
    for (final r in rows) {
      final classificacao = (r.classificacaoNome ?? '').trim().isEmpty ? 'Outros' : (r.classificacaoNome ?? 'Outros');
      final servico = (r.servicoNome ?? '').trim().isEmpty ? '—' : (r.servicoNome ?? '—').trim();
      map.putIfAbsent(classificacao, () => {});
      map[classificacao]![servico] = (map[classificacao]![servico] ?? 0) + r.qtdInt;
    }
    final classificacaoParaServicos = <String, List<ServicoQtd>>{};
    for (final e in map.entries) {
      final list = e.value.entries.map((x) => ServicoQtd(servicoNome: x.key, qtd: x.value)).toList();
      list.sort((a, b) => b.qtd.compareTo(a.qtd));
      classificacaoParaServicos[e.key] = list;
    }
    return CnesServicoClassificacaoResumo(
      ano: ano,
      classificacaoParaServicos: classificacaoParaServicos,
    );
  }

  /// Agrupa por ServicoNome; ao expandir mostra ClassificacaoNome e QtdServicoClassificacao.
  /// Filtro: CodigoCNES = CNES da unidade (já aplicado nas rows).
  static CnesServicoPorServicoResumo? resumoPorServico(List<CnesServicoClassificacaoRow> rows, String ano) {
    if (rows.isEmpty) return null;
    final map = <String, Map<String, int>>{};
    int totalQtd = 0;
    for (final r in rows) {
      final servico = (r.servicoNome ?? '').trim().isEmpty ? '—' : (r.servicoNome ?? '—').trim();
      final classificacao = (r.classificacaoNome ?? '').trim().isEmpty ? 'Outros' : (r.classificacaoNome ?? 'Outros').trim();
      final qtd = r.qtdInt;
      totalQtd += qtd;
      map.putIfAbsent(servico, () => {});
      map[servico]![classificacao] = (map[servico]![classificacao] ?? 0) + qtd;
    }
    final servicoParaClassificacoes = <String, List<ClassificacaoQtd>>{};
    for (final e in map.entries) {
      final list = e.value.entries.map((x) => ClassificacaoQtd(classificacaoNome: x.key, qtd: x.value)).toList();
      list.sort((a, b) => b.qtd.compareTo(a.qtd));
      servicoParaClassificacoes[e.key] = list;
    }
    return CnesServicoPorServicoResumo(
      ano: ano,
      servicoParaClassificacoes: servicoParaClassificacoes,
      totalQtd: totalQtd,
    );
  }
}
