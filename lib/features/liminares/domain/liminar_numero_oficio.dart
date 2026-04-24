/// Normalização e validação do **Número do Ofício** (Manual de Redação da Presidência).
/// Formato: `OFÍCIO Nº <sequencial>/<ano>/<siglas…>` — sequencial sem zeros à esquerda; ano 4 dígitos;
/// siglas em maiúsculas separadas por `/` (ex.: `OFÍCIO Nº 15/2026/DGP/SETOR`).
String normalizarNumeroOficioLiminar(String raw) {
  var s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (s.isEmpty) return '';
  s = s.toUpperCase();
  if (s.startsWith('OFICIO ')) {
    s = 'OFÍCIO${s.substring(6)}';
  }
  s = s.replaceAllMapped(
    RegExp(r'N[º°.]?\s*', caseSensitive: false),
    (_) => 'Nº ',
  );
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

bool numeroOficioLiminarValido(String raw) {
  final s = normalizarNumeroOficioLiminar(raw);
  if (s.isEmpty) return false;
  final m = RegExp(r'^OFÍCIO Nº ([1-9]\d*)/(\d{4})/(.+)$').firstMatch(s);
  if (m == null) return false;
  final y = int.tryParse(m.group(2)!);
  if (y == null || y < 1990 || y > 2100) return false;
  final tail = m.group(3)!;
  return RegExp(r'^[A-Z0-9]+(?:/[A-Z0-9]+)*$').hasMatch(tail);
}
