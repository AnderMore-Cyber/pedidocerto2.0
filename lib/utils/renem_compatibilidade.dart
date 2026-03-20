import '../modules/renem/models/renem_model.dart';

/// Normaliza texto para comparação (minúsculas, sem acentos comuns).
String normalizarTextoCompatibilidade(String s) {
  var t = s.toLowerCase().trim();
  const map = {
    'á': 'a', 'à': 'a', 'ã': 'a', 'â': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'õ': 'o', 'ô': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };
  map.forEach((k, v) => t = t.replaceAll(k, v));
  return t.replaceAll(RegExp(r'\s+'), ' ');
}

/// Score 0–100 entre descrição livre e texto do RENEM (item + definição).
double compatibilidadeRenem(String textoLivre, String textoRenem) {
  final a = normalizarTextoCompatibilidade(textoLivre);
  final b = normalizarTextoCompatibilidade(textoRenem);
  if (a.isEmpty || b.isEmpty) return 0;
  if (a == b) return 100;
  if (b.contains(a) || a.contains(b)) {
    return 95;
  }
  final tokensA = a.split(' ').where((e) => e.length > 2).toSet();
  final tokensB = b.split(' ').where((e) => e.length > 2).toSet();
  if (tokensA.isEmpty && tokensB.isEmpty) {
    return _ratioLevenshtein(a, b) * 100;
  }
  if (tokensA.isEmpty || tokensB.isEmpty) {
    return _ratioLevenshtein(a, b) * 100;
  }
  final inter = tokensA.intersection(tokensB).length;
  final union = tokensA.union(tokensB).length;
  if (union == 0) return 0;
  final jaccard = inter / union;
  final lev = _ratioLevenshtein(a, b);
  return ((jaccard * 0.7 + lev * 0.3) * 100).clamp(0, 100);
}

/// Igual a [compatibilidadeRenem], mas limita o tamanho usado em Levenshtein
/// (importação em massa: evita travar com textos longos).
double compatibilidadeRenemImportacao(String textoLivre, String textoRenem) {
  final a = normalizarTextoCompatibilidade(textoLivre);
  final b = normalizarTextoCompatibilidade(textoRenem);
  if (a.isEmpty || b.isEmpty) return 0;
  if (a == b) return 100;
  if (b.contains(a) || a.contains(b)) {
    return 95;
  }
  const cap = 80;
  final tokensA = a.split(' ').where((e) => e.length > 2).toSet();
  final tokensB = b.split(' ').where((e) => e.length > 2).toSet();
  final aLev = a.length > cap ? a.substring(0, cap) : a;
  final bLev = b.length > cap ? b.substring(0, cap) : b;
  if (tokensA.isEmpty && tokensB.isEmpty) {
    return _ratioLevenshtein(aLev, bLev) * 100;
  }
  if (tokensA.isEmpty || tokensB.isEmpty) {
    return _ratioLevenshtein(aLev, bLev) * 100;
  }
  final inter = tokensA.intersection(tokensB).length;
  final union = tokensA.union(tokensB).length;
  if (union == 0) return 0;
  final jaccard = inter / union;
  final lev = _ratioLevenshtein(aLev, bLev);
  return ((jaccard * 0.7 + lev * 0.3) * 100).clamp(0, 100);
}

/// Só Jaccard + contains + igualdade — **sem Levenshtein** (importação em massa / Web).
double compatibilidadeImportacaoRapida(String textoLivre, String textoRenem) {
  final a = normalizarTextoCompatibilidade(textoLivre);
  final b = normalizarTextoCompatibilidade(textoRenem);
  if (a.isEmpty || b.isEmpty) return 0;
  if (a == b) return 100;
  if (b.contains(a) || a.contains(b)) return 95;
  final tokensA = a.split(' ').where((e) => e.length > 2).toSet();
  final tokensB = b.split(' ').where((e) => e.length > 2).toSet();
  if (tokensA.isNotEmpty && tokensB.isNotEmpty) {
    final inter = tokensA.intersection(tokensB).length;
    final union = tokensA.union(tokensB).length;
    if (union > 0) return (inter / union * 100).clamp(0, 100);
  }
  const lim = 24;
  final aa = a.length > lim ? a.substring(0, lim) : a;
  final bb = b.length > lim ? b.substring(0, lim) : b;
  if (aa.isEmpty || bb.isEmpty) return 0;
  var iguais = 0;
  final m = aa.length < bb.length ? aa.length : bb.length;
  for (var i = 0; i < m; i++) {
    if (aa[i] == bb[i]) iguais++;
  }
  return (iguais / m * 100).clamp(0, 100);
}

double _ratioLevenshtein(String a, String b) {
  if (a.isEmpty && b.isEmpty) return 1;
  if (a.isEmpty || b.isEmpty) return 0;
  final d = _levenshtein(a, b);
  final maxLen = a.length > b.length ? a.length : b.length;
  return 1 - (d / maxLen);
}

int _levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  final m = a.length;
  final n = b.length;
  final row = List<int>.generate(n + 1, (i) => i);
  for (var i = 1; i <= m; i++) {
    var prev = row[0];
    row[0] = i;
    for (var j = 1; j <= n; j++) {
      final temp = row[j];
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      row[j] = [
        row[j] + 1,
        row[j - 1] + 1,
        prev + cost,
      ].reduce((a, b) => a < b ? a : b);
      prev = temp;
    }
  }
  return row[n];
}

/// Melhor correspondência RENEM para o texto informado; retorna percentual e modelo.
({RenemModel? melhor, double percentual}) melhorMatchRenem(
  String textoEquipamento,
  List<RenemModel> renemTodos,
) {
  if (textoEquipamento.trim().isEmpty || renemTodos.isEmpty) {
    return (melhor: null, percentual: 0);
  }
  RenemModel? melhor;
  var maxP = 0.0;
  for (final r in renemTodos) {
    final s1 = compatibilidadeRenem(textoEquipamento, r.item ?? '');
    final s2 = r.definicao != null && r.definicao!.trim().isNotEmpty
        ? compatibilidadeRenem(textoEquipamento, r.definicao!)
        : 0.0;
    final s3 = compatibilidadeRenem(textoEquipamento, r.codItem);
    final p = [s1, s2, s3].reduce((a, b) => a > b ? a : b);
    if (p > maxP) {
      maxP = p;
      melhor = r;
    }
  }
  return (melhor: melhor, percentual: maxP);
}

/// Índice invertido por token para importação: evita O(linhas × todos os RENEM).
class RenemCompatibilidadeIndex {
  RenemCompatibilidadeIndex._(this._renem, this._blobs, this._inverted);

  final List<RenemModel> _renem;
  final List<String> _blobs;
  final Map<String, Set<int>> _inverted;

  factory RenemCompatibilidadeIndex.build(List<RenemModel> renem) {
    final blobs = <String>[];
    final inverted = <String, Set<int>>{};
    for (var i = 0; i < renem.length; i++) {
      final r = renem[i];
      final b = normalizarTextoCompatibilidade(
        '${r.item ?? ''} ${r.definicao ?? ''} ${r.codItem}',
      );
      blobs.add(b);
      for (final tok in b.split(' ').where((e) => e.length > 2)) {
        inverted.putIfAbsent(tok, () => <int>{}).add(i);
      }
    }
    return RenemCompatibilidadeIndex._(renem, blobs, inverted);
  }

  /// Poucos candidatos por linha + sem Levenshtein; evita varrer toda a RENEM a cada linha (Web).
  static const int _maxCandidatos = 80;

  ({RenemModel? melhor, double percentual}) melhorMatch(String textoEquipamento) {
    if (textoEquipamento.trim().isEmpty || _renem.isEmpty) {
      return (melhor: null, percentual: 0.0);
    }
    final a = normalizarTextoCompatibilidade(textoEquipamento);
    final tokens = a.split(' ').where((e) => e.length > 2).toSet();
    var cand = <int>{};

    if (tokens.isNotEmpty) {
      final sortedTokens = tokens.toList()
        ..sort((x, y) => (_inverted[x]?.length ?? 0).compareTo(_inverted[y]?.length ?? 0));
      for (final t in sortedTokens) {
        cand.addAll(_inverted[t] ?? {});
        if (cand.length >= 100) break;
      }
    }

    if (cand.isEmpty && a.length >= 3) {
      final probe = a.length <= 4 ? a : a.substring(0, 4);
      const maxScan = 1500;
      var scanned = 0;
      for (var i = 0;
          i < _blobs.length && cand.length < _maxCandidatos && scanned < maxScan;
          i++, scanned++) {
        if (_blobs[i].contains(probe)) cand.add(i);
      }
    }

    if (cand.isEmpty) {
      final n = _renem.length;
      if (n <= 0) return (melhor: null, percentual: 0.0);
      final step = n > 200 ? (n / _maxCandidatos).ceil() : 1;
      for (var i = 0; i < n && cand.length < _maxCandidatos; i += step) {
        cand.add(i);
      }
    }

    if (cand.length > _maxCandidatos) {
      final list = cand.toList()..sort();
      cand = list.take(_maxCandidatos).toSet();
    }

    RenemModel? melhor;
    var maxP = 0.0;
    for (final i in cand) {
      final r = _renem[i];
      final s1 = compatibilidadeImportacaoRapida(textoEquipamento, r.item ?? '');
      final s2 = r.definicao != null && r.definicao!.trim().isNotEmpty
          ? compatibilidadeImportacaoRapida(textoEquipamento, r.definicao!)
          : 0.0;
      final s3 = compatibilidadeImportacaoRapida(textoEquipamento, r.codItem);
      final p = [s1, s2, s3].reduce((a, b) => a > b ? a : b);
      if (p > maxP) {
        maxP = p;
        melhor = r;
      }
    }
    return (melhor: melhor, percentual: maxP);
  }
}
