import 'package:supabase_flutter/supabase_flutter.dart';

/// Linha da tabela cnes_leitos (apenas campos usados no gráfico da unidade).
class CnesLeitoRow {
  CnesLeitoRow({
    this.ano,
    this.mes,
    this.codigoCnes,
    this.tipoLeito,
    this.especialidade,
    this.qtdExistente,
    this.qtdSus,
  });

  final String? ano;
  final String? mes;
  final String? codigoCnes;
  final String? tipoLeito;
  final String? especialidade;
  final String? qtdExistente;
  final String? qtdSus;

  int get qtdExistenteInt => int.tryParse(qtdExistente ?? '') ?? 0;
  int get qtdSusInt => int.tryParse(qtdSus ?? '') ?? 0;

  factory CnesLeitoRow.fromJson(Map<String, dynamic> json) {
    return CnesLeitoRow(
      ano: json['ano']?.toString(),
      mes: json['mes']?.toString(),
      codigoCnes: json['codigo_cnes']?.toString(),
      tipoLeito: json['tipo_leito']?.toString(),
      especialidade: json['especialidade']?.toString(),
      qtdExistente: json['qtd_existente']?.toString(),
      qtdSus: json['qtd_sus']?.toString(),
    );
  }
}

/// Uma especialidade com quantidade (subconjunto de um tipo de leito).
class EspecialidadeQtd {
  EspecialidadeQtd({required this.especialidade, required this.qtd});
  final String especialidade;
  final int qtd;
}

/// Dados agregados de leitos para exibição na unidade (ano 2026, último mês).
class CnesLeitosResumo {
  CnesLeitosResumo({
    required this.ano,
    required this.mes,
    required this.totalLeitos,
    required this.totalLeitosSus,
    this.porTipoLeito,
    this.detalhePorTipoLeito,
  });

  final String ano;
  final String mes;
  final int totalLeitos;
  final int totalLeitosSus;
  /// Tipo de leito -> quantidade (para gráfico)
  final Map<String, int>? porTipoLeito;
  /// Tipo de leito -> lista de (especialidade, qtd) para drill-down
  final Map<String, List<EspecialidadeQtd>>? detalhePorTipoLeito;
}

class CnesLeitosRepository {
  final _supabase = Supabase.instance.client;

  /// Busca leitos por código CNES e ano. Ordena por mes desc para achar o último mês.
  Future<List<CnesLeitoRow>> getPorCnesAno(String codigoCnes, String ano) async {
    if (codigoCnes.isEmpty || ano.isEmpty) return [];
    try {
      final res = await _supabase
          .from('cnes_leitos')
          .select('ano,mes,codigo_cnes,tipo_leito,especialidade,qtd_existente,qtd_sus')
          .eq('codigo_cnes', codigoCnes.trim())
          .eq('ano', ano.trim())
          .order('mes', ascending: false)
          .limit(2000);
      return (res as List).map((e) => CnesLeitoRow.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  /// Busca leitos para múltiplos CNES e ano (dashboard consolidado). Ordena por mes desc.
  Future<List<CnesLeitoRow>> getPorCnesListaAno(List<String> codigosCnes, String ano) async {
    final list = codigosCnes.map((c) => c.trim()).where((c) => c.isNotEmpty).toSet().toList();
    if (list.isEmpty || ano.trim().isEmpty) return [];
    try {
      final res = await _supabase
          .from('cnes_leitos')
          .select('ano,mes,codigo_cnes,tipo_leito,especialidade,qtd_existente,qtd_sus')
          .inFilter('codigo_cnes', list)
          .eq('ano', ano.trim())
          .order('mes', ascending: false)
          .limit(10000);
      return (res as List).map((e) => CnesLeitoRow.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  /// Retorna resumo para ano e o último mês com dados: total leitos, total SUS, por tipo e detalhe por especialidade.
  static CnesLeitosResumo? resumoParaUltimoMes(List<CnesLeitoRow> rows, String ano) {
    if (rows.isEmpty) return null;
    final ultimoMes = rows.first.mes ?? '';
    final doUltimoMes = rows.where((r) => (r.mes ?? '') == ultimoMes).toList();
    if (doUltimoMes.isEmpty) return null;
    int total = 0;
    int totalSus = 0;
    final porTipo = <String, int>{};
    final tipoParaEspecialidades = <String, Map<String, int>>{};
    for (final r in doUltimoMes) {
      total += r.qtdExistenteInt;
      totalSus += r.qtdSusInt;
      final tipo = (r.tipoLeito ?? '').trim().isEmpty ? 'Outros' : (r.tipoLeito ?? 'Outros');
      porTipo[tipo] = (porTipo[tipo] ?? 0) + r.qtdExistenteInt;
      final esp = (r.especialidade ?? '').trim().isEmpty ? 'Outros' : (r.especialidade ?? 'Outros').trim();
      tipoParaEspecialidades.putIfAbsent(tipo, () => {})[esp] = (tipoParaEspecialidades[tipo]![esp] ?? 0) + r.qtdExistenteInt;
    }
    final detalhePorTipoLeito = <String, List<EspecialidadeQtd>>{};
    for (final e in tipoParaEspecialidades.entries) {
      final list = e.value.entries.map((x) => EspecialidadeQtd(especialidade: x.key, qtd: x.value)).toList();
      list.sort((a, b) => b.qtd.compareTo(a.qtd));
      detalhePorTipoLeito[e.key] = list;
    }
    return CnesLeitosResumo(
      ano: ano,
      mes: ultimoMes,
      totalLeitos: total,
      totalLeitosSus: totalSus,
      porTipoLeito: porTipo.isEmpty ? null : porTipo,
      detalhePorTipoLeito: detalhePorTipoLeito.isEmpty ? null : detalhePorTipoLeito,
    );
  }

  /// Agrega rows (vários CNES) por mês: retorna totais para [mesFiltro] ou último mês com dados.
  static CnesLeitosConsolidado? consolidadoParaMes(
    List<CnesLeitoRow> rows,
    String ano, {
    String? mesFiltro,
    bool incluirTimeline = true,
  }) {
    if (rows.isEmpty) return null;
    final doAno = rows.where((r) => (r.ano ?? '') == ano).toList();
    if (doAno.isEmpty) return null;
    final mesesOrdenados = doAno.map((r) => r.mes ?? '').where((m) => m.isNotEmpty).toSet().toList()..sort();
    if (mesesOrdenados.isEmpty) return null;
    final mesAlvo = mesFiltro != null && mesFiltro.isNotEmpty
        ? mesFiltro
        : mesesOrdenados.last;
    final doMes = doAno.where((r) => (r.mes ?? '') == mesAlvo).toList();
    int total = 0, totalSus = 0;
    final porTipo = <String, int>{};
    final tipoParaEspecialidades = <String, Map<String, int>>{};
    for (final r in doMes) {
      total += r.qtdExistenteInt;
      totalSus += r.qtdSusInt;
      final tipo = (r.tipoLeito ?? '').trim().isEmpty ? 'Outros' : (r.tipoLeito ?? 'Outros');
      porTipo[tipo] = (porTipo[tipo] ?? 0) + r.qtdExistenteInt;
      final esp = (r.especialidade ?? '').trim().isEmpty ? 'Outros' : (r.especialidade ?? 'Outros').trim();
      tipoParaEspecialidades.putIfAbsent(tipo, () => {})[esp] = (tipoParaEspecialidades[tipo]![esp] ?? 0) + r.qtdExistenteInt;
    }
    final detalhePorTipoLeito = <String, List<EspecialidadeQtd>>{};
    for (final e in tipoParaEspecialidades.entries) {
      final list = e.value.entries.map((x) => EspecialidadeQtd(especialidade: x.key, qtd: x.value)).toList();
      list.sort((a, b) => b.qtd.compareTo(a.qtd));
      detalhePorTipoLeito[e.key] = list;
    }
    List<CnesLeitosMesTimeline>? timeline;
    if (incluirTimeline && mesesOrdenados.isNotEmpty) {
      timeline = mesesOrdenados.map((mes) {
        final doM = doAno.where((r) => (r.mes ?? '') == mes).toList();
        int t = 0, s = 0;
        for (final r in doM) {
          t += r.qtdExistenteInt;
          s += r.qtdSusInt;
        }
        return CnesLeitosMesTimeline(mes: mes, totalLeitos: t, totalLeitosSus: s);
      }).toList();
    }
    return CnesLeitosConsolidado(
      ano: ano,
      mes: mesAlvo,
      totalLeitos: total,
      totalLeitosSus: totalSus,
      porTipoLeito: porTipo.isEmpty ? null : porTipo,
      detalhePorTipoLeito: detalhePorTipoLeito.isEmpty ? null : detalhePorTipoLeito,
      timelineMeses: timeline,
    );
  }
}

/// Um mês com totais (para timeline do dashboard consolidado).
class CnesLeitosMesTimeline {
  CnesLeitosMesTimeline({required this.mes, required this.totalLeitos, required this.totalLeitosSus});
  final String mes;
  final int totalLeitos;
  final int totalLeitosSus;
}

/// Resumo consolidado de leitos (múltiplas unidades) para um mês.
class CnesLeitosConsolidado {
  CnesLeitosConsolidado({
    required this.ano,
    required this.mes,
    required this.totalLeitos,
    required this.totalLeitosSus,
    this.porTipoLeito,
    this.detalhePorTipoLeito,
    this.timelineMeses,
  });

  final String ano;
  final String mes;
  final int totalLeitos;
  final int totalLeitosSus;
  final Map<String, int>? porTipoLeito;
  /// Tipo de leito → lista de (especialidade, qtd) para explosão na visão geral.
  final Map<String, List<EspecialidadeQtd>>? detalhePorTipoLeito;
  /// Meses do ano com totais (para gráfico linha do tempo), ordenados por mes.
  final List<CnesLeitosMesTimeline>? timelineMeses;
}
