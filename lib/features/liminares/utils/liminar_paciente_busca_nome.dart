/// Remove dígitos típicos de CPF/CNS da consulta para isolar a parte «nome».
String liminarConsultaParteNome(String consulta) {
  return consulta
      .trim()
      .replaceAll(RegExp(r'\d'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _sanitizarTokenIlike(String t) =>
    t.replaceAll('%', '').replaceAll('_', '').toLowerCase();

/// Tokens para busca AND em [nome_completo]: cada token com ≥2 caracteres.
/// Várias palavras podem vir em qualquer ordem (ex.: «Silva Maria»).
List<String> liminarPacienteNomeTokensAND(String consulta) {
  final nameQ = liminarConsultaParteNome(consulta);
  if (nameQ.length < 2) return const [];
  final parts = nameQ
      .split(RegExp(r'\s+'))
      .map(_sanitizarTokenIlike)
      .where((e) => e.isNotEmpty)
      .toList();
  final tokens = parts.where((t) => t.length >= 2).toList();
  if (tokens.isNotEmpty) return tokens;
  final single = _sanitizarTokenIlike(nameQ);
  if (single.length >= 2) return [single];
  return const [];
}

bool liminarPacienteNomePassaTokensAND(
  String nomeCompleto,
  List<String> tokensMinusculos,
) {
  if (tokensMinusculos.isEmpty) return false;
  final n = nomeCompleto.toLowerCase();
  return tokensMinusculos.every((t) => n.contains(t));
}
