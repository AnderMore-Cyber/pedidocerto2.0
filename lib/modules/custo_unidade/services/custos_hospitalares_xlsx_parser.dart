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

/// Uma linha da coluna «Conta» para exibir conjunto / subconjunto (até custeio, sem investimentos).
class CustosHospContaHierarquia {
  const CustosHospContaHierarquia({
    required this.indiceLinha,
    required this.rotulo,
    required this.nivel,
    required this.isTotalOuSubtotal,
  });

  /// 0 = conjunto ou total; 1+ = subníveis (indentação na planilha).
  final int indiceLinha;
  final String rotulo;
  final int nivel;
  final bool isTotalOuSubtotal;
}

/// Nó da árvore da coluna «Conta» (filhos = subníveis na planilha).
class CustosHospContaNode {
  CustosHospContaNode(this.item, [List<CustosHospContaNode>? children])
      : children = children ?? <CustosHospContaNode>[];

  final CustosHospContaHierarquia item;
  final List<CustosHospContaNode> children;
}

/// Um conjunto macro (número na coluna «Conta») e as linhas até ao próximo macro; [numeroMacro] 0 = linhas antes do 1.º numerado.
class CustosHospSegmentoMacro {
  const CustosHospSegmentoMacro({
    required this.numeroMacro,
    required this.linhas,
  });

  /// 1–10 conforme prefixo na planilha; 0 = segmento único (fallback).
  final int numeroMacro;
  final List<CustosHospContaHierarquia> linhas;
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
    this.indiceUltimaLinhaInclusaCusteio,
    this.hierarquiaContaCusteio = const [],
  });

  final String nomeAba;
  final List<CustosHospHospitalColuna> hospitais;
  final List<CustosHospLinhaResumo> linhasResumo;
  final List<List<dynamic>> linhasDados;
  /// Rótulos curtos por coluna de mês (ex.: jan/24), alinhados a [indicesMeses] do 1º hospital.
  final List<String> rotulosMeses;
  final int? anoCompetencia;

  /// Última linha (inclusiva) do bloco custeio na coluna Conta; abaixo disso vêm investimentos (excluídos da hierarquia).
  final int? indiceUltimaLinhaInclusaCusteio;

  /// Linhas da coluna «Conta» de [indiceUltimaLinhaInclusaCusteio], com níveis para UI/PDF.
  final List<CustosHospContaHierarquia> hierarquiaContaCusteio;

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

    final resumoBruto = _detectarLinhasResumo(rows);
    final ultimaCusteio = _calcularUltimaLinhaInclusaCusteio(rows);
    final resumo = ultimaCusteio == null
        ? resumoBruto
        : resumoBruto.where((e) => e.indiceLinha <= ultimaCusteio).toList();
    final fimHierarquia =
        ultimaCusteio ?? _ultimaLinhaDadosColunaConta(rows);
    final hierarquia = _hierarquiaContaAteLinha(rows, fimHierarquia);

    return CustosHospPlanilhaParse(
      nomeAba: nomeAba,
      hospitais: blocks,
      linhasResumo: resumo,
      linhasDados: rows,
      rotulosMeses: rotulosMeses,
      anoCompetencia: ano,
      indiceUltimaLinhaInclusaCusteio: ultimaCusteio,
      hierarquiaContaCusteio: hierarquia,
    );
  }

  /// Linha «TOTAL MENSAL DE CUSTEIO (TTC)» — fim do bloco custeio (acima de investimentos).
  static int? _indiceLinhaTotalMensalCusteio(List<List<dynamic>> rows) {
    for (var r = 2; r < rows.length; r++) {
      final label = _str(rows[r].isNotEmpty ? rows[r][0] : null);
      final u = label.toUpperCase();
      if (u.contains('TOTAL MENSAL') &&
          u.contains('CUSTEIO') &&
          !u.contains('INVESTIMENTO')) {
        return r;
      }
    }
    return null;
  }

  /// Primeira linha do bloco de investimentos (IRE), se existir.
  static int? _indiceLinhaInicioInvestimentosIre(List<List<dynamic>> rows) {
    for (var r = 2; r < rows.length; r++) {
      final u = _str(rows[r].isNotEmpty ? rows[r][0] : null).toUpperCase();
      if (u.contains('INVESTIMENTOS COM RECURSO') && u.contains('IRE')) {
        return r;
      }
    }
    return null;
  }

  /// Última linha inclusa na hierarquia «só custeio» (sem IRE/IRC abaixo).
  static int? _calcularUltimaLinhaInclusaCusteio(List<List<dynamic>> rows) {
    final iCusteio = _indiceLinhaTotalMensalCusteio(rows);
    if (iCusteio != null) return iCusteio;
    final iInv = _indiceLinhaInicioInvestimentosIre(rows);
    if (iInv != null && iInv > 2) return iInv - 1;
    for (var r = rows.length - 1; r >= 2; r--) {
      final label = _str(rows[r].isNotEmpty ? rows[r][0] : null);
      if (label.isEmpty) continue;
      final u = label.toUpperCase();
      if (u.contains('ATUALIZADA EM')) continue;
      if (_pareceRodapeAutor(label)) continue;
      return r;
    }
    return null;
  }

  static int _leadingSpacesColunaConta(String raw) {
    var n = 0;
    for (var i = 0; i < raw.length; i++) {
      final c = raw.codeUnitAt(i);
      if (c == 32) {
        n++;
      } else if (c == 9) {
        n += 4;
      } else {
        break;
      }
    }
    return n;
  }

  /// Nível hierárquico para montar árvore (pai = menor nível que filhos).
  /// Usa espaços/tabs iniciais; totais de topo costumam vir sem indentação.
  static int _nivelIndentacao(int leading, String labelTrim) {
    final u = labelTrim.toUpperCase();
    // Só «nível 0» para totais e para início de macro (Nº + espaço), não para
    // rubricas «1. COFINS» — o padrão antigo ^\d+\.?\d*\s classificava essas como raiz.
    if (leading <= 1 &&
        (u.startsWith('TOTAL') ||
            u.contains('SUBTOTAL') ||
            RegExp(r'^\d{1,2}\s').hasMatch(labelTrim))) {
      return 0;
    }
    // Rubricas «1. …», «10. …» (não são macro «1 TÍTULO»); sem indentação ainda
    // precisam de nível ≥ 1 para ficarem sob o macro em [montarArvoreColunaConta].
    if (RegExp(r'^\d+\.\s').hasMatch(labelTrim)) {
      var n = (leading / 2.5).floor();
      if (n < 1) n = 1;
      if (n > 14) n = 14;
      return n;
    }
    // ~2–3 caracteres de indentação por nível (planilhas SES/Excel).
    var n = (leading / 2.5).floor();
    if (n < 0) n = 0;
    if (n > 14) n = 14;
    return n;
  }

  static int _ultimaLinhaDadosColunaConta(List<List<dynamic>> rows) {
    for (var r = rows.length - 1; r >= 2; r--) {
      final label = _str(rows[r].isNotEmpty ? rows[r][0] : null);
      if (label.isEmpty) continue;
      final u = label.toUpperCase();
      if (u.contains('ATUALIZADA EM')) continue;
      if (_pareceRodapeAutor(label)) continue;
      return r;
    }
    return rows.isEmpty ? 0 : rows.length - 1;
  }

  static List<CustosHospContaHierarquia> _hierarquiaContaAteLinha(
    List<List<dynamic>> rows,
    int ultimaLinhaInclusa,
  ) {
    final out = <CustosHospContaHierarquia>[];
    for (var r = 2; r <= ultimaLinhaInclusa && r < rows.length; r++) {
      final row = rows[r];
      if (row.isEmpty) continue;
      final raw = row[0]?.toString() ?? '';
      final label = raw.trim();
      if (label.isEmpty) continue;
      final u = label.toUpperCase();
      if (u.contains('ATUALIZADA EM')) continue;
      // Não usar [_pareceRodapeAutor] aqui: rubricas curtas («COFINS», «ICMS») não
      // contêm «serviços» e eram omitidas; só «Taxas de Serviços…» aparecia.
      final lead = _leadingSpacesColunaConta(raw);
      final nivel = _nivelIndentacao(lead, label);
      final isTotal =
          u.startsWith('TOTAL') || u.contains('TOTAL ') || u.contains('TOTALGERAL');
      out.add(
        CustosHospContaHierarquia(
          indiceLinha: r,
          rotulo: label,
          nivel: nivel,
          isTotalOuSubtotal: isTotal,
        ),
      );
    }
    return out;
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
    final reTotalNumerado = RegExp(r'^\s*TOTAL\s+\d+\.\d+\s', caseSensitive: false);
    for (var r = 2; r < rows.length; r++) {
      final row = rows[r];
      if (row.isEmpty) continue;
      final label = _str(row[0]);
      if (label.isEmpty) continue;
      final up = label.toUpperCase();
      if (up.contains('ATUALIZADA EM')) continue;
      if (_pareceRodapeAutor(label)) continue;

      // TTC e totais de custeio (muitas planilhas SES não trazem a palavra «GERAL» no rótulo).
      if (up.contains('TOTAL MENSAL') && up.contains('CUSTEIO')) {
        out.add(CustosHospLinhaResumo(indiceLinha: r, rotulo: label));
        continue;
      }
      if (up.contains('TTC') && up.contains('CUSTEIO')) {
        out.add(CustosHospLinhaResumo(indiceLinha: r, rotulo: label));
        continue;
      }
      if (up.contains('TOTALGERAL') ||
          (up.contains('TOTAL') &&
              up.contains('GERAL') &&
              (up.contains('CUSTEIO') || up.contains('INVESTIMENTO')))) {
        out.add(CustosHospLinhaResumo(indiceLinha: r, rotulo: label));
        continue;
      }
      // Subtotais «TOTAL 1.0 …», «TOTAL 2.0 …» (mesma lógica de relatório).
      if (reTotalNumerado.hasMatch(label)) {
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

  /// Início de conjunto na coluna Conta: número + espaço (1–99). «10» exige 2 dígitos antes do espaço.
  static final _reInicioMacro = RegExp(r'^\s*(\d{1,2})\s+');

  /// Divide a hierarquia em conjuntos macro (nível 0: «1 …», «2 …», … até 99).
  ///
  /// Inclui um segmento **[numeroMacro: 0]** com todas as linhas **antes** do primeiro conjunto
  /// numerado (antes só ficavam de fora quando havia 2+ conjuntos).
  ///
  /// Se não houver pelo menos dois inícios numerados, devolve um único segmento (toda a lista).
  static List<CustosHospSegmentoMacro> segmentarConjuntosMacroSes(
    List<CustosHospContaHierarquia> flat,
  ) {
    final porNumero = <int, int>{};
    for (var i = 0; i < flat.length; i++) {
      final h = flat[i];
      if (h.nivel != 0) continue;
      final m = _reInicioMacro.firstMatch(h.rotulo.trimLeft());
      if (m == null) continue;
      final num = int.parse(m.group(1)!);
      if (num < 1 || num > 99) continue;
      porNumero.putIfAbsent(num, () => i);
    }
    if (porNumero.length < 2) {
      return [CustosHospSegmentoMacro(numeroMacro: 0, linhas: flat)];
    }
    final iniciosPorOrdemPlanilha = porNumero.values.toList()..sort();
    final out = <CustosHospSegmentoMacro>[];
    if (iniciosPorOrdemPlanilha.first > 0) {
      out.add(
        CustosHospSegmentoMacro(
          numeroMacro: 0,
          linhas: flat.sublist(0, iniciosPorOrdemPlanilha.first),
        ),
      );
    }
    for (var s = 0; s < iniciosPorOrdemPlanilha.length; s++) {
      final a = iniciosPorOrdemPlanilha[s];
      final b = s + 1 < iniciosPorOrdemPlanilha.length
          ? iniciosPorOrdemPlanilha[s + 1]
          : flat.length;
      final slice = flat.sublist(a, b);
      final m = _reInicioMacro.firstMatch(slice[0].rotulo.trimLeft());
      final num = m != null ? int.parse(m.group(1)!) : 0;
      out.add(CustosHospSegmentoMacro(numeroMacro: num, linhas: slice));
    }
    return out;
  }

  /// Ajusta níveis para o primeiro item do segmento ser nível 0 (árvore local).
  static List<CustosHospContaHierarquia> rebaseNiveisSegmento(
    List<CustosHospContaHierarquia> slice,
  ) {
    if (slice.isEmpty) return [];
    final b = slice.first.nivel;
    return slice
        .map(
          (e) => CustosHospContaHierarquia(
            indiceLinha: e.indiceLinha,
            rotulo: e.rotulo,
            nivel: (e.nivel - b).clamp(0, 1000),
            isTotalOuSubtotal: e.isTotalOuSubtotal,
          ),
        )
        .toList();
  }

  /// Na SES muitas rubricas vêm sem indentação (nível 0 como o cabeçalho do macro).
  /// Tudo entre o 1.º «[N] …» e o «TOTAL N.x» passa a nível 1 para [montarArvoreColunaConta]
  /// formar filhos do macro (e o expandir do acordeão listar todas as linhas).
  /// Só usar em segmentos com [CustosHospSegmentoMacro.numeroMacro] ≥ 1.
  static List<CustosHospContaHierarquia> promoverRubricasEntreMacroETotalNoSegmento(
    List<CustosHospContaHierarquia> slice,
  ) {
    if (slice.length < 2) return slice;
    final out = <CustosHospContaHierarquia>[];
    for (var i = 0; i < slice.length; i++) {
      final h = slice[i];
      if (i == 0) {
        out.add(h);
        continue;
      }
      final isNovoMacro =
          _reInicioMacro.firstMatch(h.rotulo.trimLeft()) != null;
      final novoNivel = h.nivel == 0 && !isNovoMacro
          ? 1
          : h.nivel;
      if (novoNivel == h.nivel) {
        out.add(h);
      } else {
        out.add(
          CustosHospContaHierarquia(
            indiceLinha: h.indiceLinha,
            rotulo: h.rotulo,
            nivel: novoNivel.clamp(0, 1000),
            isTotalOuSubtotal: h.isTotalOuSubtotal,
          ),
        );
      }
    }
    return out;
  }

  /// Linha «TOTAL [n].x» dentro do segmento (valor consolidado do macro).
  static int? indiceLinhaTotalNumeradoNoSegmento(
    List<CustosHospContaHierarquia> segmento,
    int n,
  ) {
    final re = RegExp(
      r'TOTAL\s+' + RegExp.escape('$n') + r'\.\d+',
      caseSensitive: false,
    );
    for (final h in segmento) {
      if (re.hasMatch(h.rotulo)) return h.indiceLinha;
    }
    return null;
  }

  /// Monta floresta (árvores) a partir da lista plana ordenada por linha da planilha.
  static List<CustosHospContaNode> montarArvoreColunaConta(
    List<CustosHospContaHierarquia> flat,
  ) {
    final roots = <CustosHospContaNode>[];
    final stack = <CustosHospContaNode>[];
    for (final h in flat) {
      final node = CustosHospContaNode(h);
      while (stack.isNotEmpty && stack.last.item.nivel >= h.nivel) {
        stack.removeLast();
      }
      if (stack.isEmpty) {
        roots.add(node);
      } else {
        stack.last.children.add(node);
      }
      stack.add(node);
    }
    return roots;
  }

  /// Índices de linha (coluna Conta) dos ancestrais do [indiceLinhaAlvo], para expandir a árvore.
  static Set<int> indicesAncestraisParaExpandir(
    List<CustosHospContaHierarquia> flat,
    int indiceLinhaAlvo,
  ) {
    final ti = flat.indexWhere((e) => e.indiceLinha == indiceLinhaAlvo);
    if (ti <= 0) return {};
    final exp = <int>{};
    var minNivel = flat[ti].nivel;
    for (var i = ti - 1; i >= 0; i--) {
      if (flat[i].nivel < minNivel) {
        exp.add(flat[i].indiceLinha);
        minNivel = flat[i].nivel;
      }
    }
    return exp;
  }

  /// Escolhe a linha de total mais adequada (prioriza custeio TTC, não o total geral com investimento).
  static int? indiceLinhaResumoPreferida(List<CustosHospLinhaResumo> opcoes) {
    if (opcoes.isEmpty) return null;
    for (final o in opcoes) {
      final u = o.rotulo.toUpperCase();
      if (u.contains('TOTAL MENSAL') &&
          u.contains('CUSTEIO') &&
          !u.contains('INVESTIMENTO')) {
        return o.indiceLinha;
      }
    }
    for (final o in opcoes) {
      final u = o.rotulo.toUpperCase();
      if (u.contains('TTC') && u.contains('CUSTEIO')) {
        return o.indiceLinha;
      }
    }
    final semGeralInvest = opcoes.where((o) {
      final u = o.rotulo.toUpperCase();
      return !(u.contains('TOTALGERAL') &&
          u.contains('CUSTEIO') &&
          u.contains('INVESTIMENTO'));
    }).toList();
    if (semGeralInvest.isNotEmpty) {
      return semGeralInvest.last.indiceLinha;
    }
    return opcoes.last.indiceLinha;
  }
}
