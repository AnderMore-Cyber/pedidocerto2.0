import '../../../../modules/catmed/models/catmed_model.dart';
import '../../../../modules/sigtap/models/procedimento_model.dart';

/// Busca de medicamentos (CATMED + SIGTAP) com:
/// - maiusculas/minusculas irrelevantes;
/// - acentos normalizados (ex.: sodica casa com s\u00F3dica);
/// - pontuacao e espacos flexiveis (ex.: 500mg e 500 mg);
/// - varios termos em AND (todos devem casar, em qualquer ordem);
/// - codigo e nome (haystack agregado).
abstract final class MedicamentoBuscaInteligente {
  static String _stripDiacritics(String s) {
    if (s.isEmpty) return s;
    const map = {
      '\u00E0': 'a', '\u00E1': 'a', '\u00E2': 'a', '\u00E3': 'a', '\u00E4': 'a', '\u00E5': 'a',
      '\u00E8': 'e', '\u00E9': 'e', '\u00EA': 'e', '\u00EB': 'e',
      '\u00EC': 'i', '\u00ED': 'i', '\u00EE': 'i', '\u00EF': 'i',
      '\u00F1': 'n',
      '\u00F2': 'o', '\u00F3': 'o', '\u00F4': 'o', '\u00F5': 'o', '\u00F6': 'o',
      '\u00F9': 'u', '\u00FA': 'u', '\u00FB': 'u', '\u00FC': 'u',
      '\u00FD': 'y', '\u00FF': 'y',
      '\u00E7': 'c',
    };
    final sb = StringBuffer();
    for (final c in s.split('')) {
      sb.write(map[c] ?? c);
    }
    return sb.toString();
  }

  /// Minusculas, sem acento, so letras/digitos separados por espaco unico.
  static String normalizarDobrar(String s) {
    return _stripDiacritics(s.toLowerCase())
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Remove espacos para casar "500 mg" com token "500mg".
  static String compactar(String dobrado) => dobrado.replaceAll(' ', '');

  static List<String> tokensConsulta(String consulta) {
    final f = normalizarDobrar(consulta);
    if (f.isEmpty) return [];
    return f.split(' ').where((e) => e.isNotEmpty).toList();
  }

  static List<String> tokensParaRequisicao(String consultaBruta) {
    final t = tokensConsulta(consultaBruta);
    final longos = t.where((e) => e.length >= 2).toList();
    if (longos.isNotEmpty) {
      return longos.length > 5 ? longos.sublist(0, 5) : longos;
    }
    final b = consultaBruta.trim();
    if (b.isNotEmpty) return [b];
    return [];
  }

  static bool correspondeConsulta(String texto, String consulta) {
    final tokens = tokensConsulta(consulta);
    if (tokens.isEmpty) return true;
    final hCompact = compactar(normalizarDobrar(texto));
    if (hCompact.isEmpty) return false;
    for (final tok in tokens) {
      final tc = compactar(normalizarDobrar(tok));
      if (tc.isEmpty) continue;
      if (!hCompact.contains(tc)) return false;
    }
    return true;
  }

  static String haystackCatmed(CatmedModel m) {
    return [
      m.codigoSiag,
      m.descritivoTecnico,
      m.exemplos,
      m.unidade,
      m.codigoAtc,
      m.atc,
      m.embalagem,
      m.tipo,
    ].whereType<String>().join(' ');
  }

  static bool catmedCombina(CatmedModel m, String consulta) =>
      correspondeConsulta(haystackCatmed(m), consulta);

  static String haystackSigtap(ProcedimentoSigtapModel p) =>
      '${p.coProcedimento} ${p.noProcedimento}';

  static bool sigtapCombina(ProcedimentoSigtapModel p, String consulta) =>
      correspondeConsulta(haystackSigtap(p), consulta);

  static int compararCatmed(CatmedModel a, CatmedModel b) {
    final da = (a.descritivoTecnico ?? a.codigoSiag).toLowerCase();
    final db = (b.descritivoTecnico ?? b.codigoSiag).toLowerCase();
    return da.compareTo(db);
  }

  static int compararSigtap(ProcedimentoSigtapModel a, ProcedimentoSigtapModel b) =>
      a.noProcedimento.toLowerCase().compareTo(b.noProcedimento.toLowerCase());
}
