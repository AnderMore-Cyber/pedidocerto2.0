/// Nome de pessoa para exibição institucional: iniciais maiúsculas; preposições comuns em minúsculas.
String formatarNomeTituloPreposicoesMinuscular(String raw) {
  final t = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (t.isEmpty) return '';
  const preps = <String>{
    'de',
    'da',
    'do',
    'das',
    'dos',
    'e',
    'em',
    'na',
    'no',
    'nas',
    'nos',
    'a',
    'o',
    'à',
    'ao',
    'aos',
    'às',
    'para',
    'com',
    'sem',
    'por',
  };
  final parts = t.split(' ');
  final out = <String>[];
  for (var i = 0; i < parts.length; i++) {
    final p = parts[i];
    if (p.isEmpty) continue;
    final lower = p.toLowerCase();
    if (i > 0 && preps.contains(lower)) {
      out.add(lower);
    } else {
      out.add(
        lower.isNotEmpty
            ? '${lower[0].toUpperCase()}${lower.length > 1 ? lower.substring(1) : ''}'
            : lower,
      );
    }
  }
  return out.join(' ');
}
