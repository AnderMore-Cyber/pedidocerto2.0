import 'models/marca_fabricante_model.dart';

String? _norm(String nome) {
  final t = nome.trim();
  return t.isEmpty ? null : t.toLowerCase();
}

/// Lista com uma marca por nome normalizado (mantém o texto mais longo como “canônico”).
List<MarcaFabricanteModel> dedupeMarcasPorNome(List<MarcaFabricanteModel> todas) {
  final porKey = <String, MarcaFabricanteModel>{};
  for (final m in todas) {
    final k = _norm(m.nome);
    if (k == null) continue;
    final exist = porKey[k];
    if (exist == null) {
      porKey[k] = m;
    } else {
      if (m.nome.trim().length > exist.nome.trim().length) {
        porKey[k] = m;
      }
    }
  }
  final out = porKey.values.toList();
  out.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
  return out;
}

/// Para cada id de marca, o id da entrada canônica do mesmo nome (normalizado).
Map<String, String> mapMarcaIdParaCanonico(List<MarcaFabricanteModel> todas) {
  final grupos = <String, List<MarcaFabricanteModel>>{};
  for (final m in todas) {
    final id = m.id;
    if (id == null) continue;
    final k = _norm(m.nome);
    if (k == null) continue;
    grupos.putIfAbsent(k, () => []).add(m);
  }
  final canon = <String, String>{};
  for (final list in grupos.values) {
    var best = list.first;
    for (final x in list) {
      if (x.nome.trim().length > best.nome.trim().length) best = x;
    }
    final bid = best.id;
    if (bid == null) continue;
    for (final x in list) {
      final id = x.id;
      if (id != null) canon[id] = bid;
    }
  }
  return canon;
}
