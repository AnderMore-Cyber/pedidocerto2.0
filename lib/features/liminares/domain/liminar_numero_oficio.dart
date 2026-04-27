/// Prefixo fixo (com acento) usado na digitação e na normalização.
const kPrefixNumeroOficioLiminar = 'OFÍCIO Nº ';

/// Remove prefixo e espaços, mantendo só o que o utilizador “editou” (corpo).
String extrairCorpoNumeroOficioLiminar(String texto) {
  var s = texto.trim();
  if (s.isEmpty) return '';
  s = s.toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
  s = s.replaceFirst(RegExp(r'^OF[ÍI]CIO\s+N[º°.]?\s*'), '');
  return s.trim();
}

/// Só letras maiúsculas, dígitos e `/` (para reconstruir o formato).
String filtrarSimbolosCorpoNumeroOficio(String s) {
  return s.toUpperCase().replaceAll(RegExp(r'[^0-9A-Z/]'), '');
}

/// Onde cortar `apenasDigitos` para obter sequencial + ano (4 dígitos, 1990–2100).
int? indiceAnoAposSequencialNumeroOficio(String apenasDigitos) {
  for (var len = 1; len <= apenasDigitos.length - 4; len++) {
    final seq = apenasDigitos.substring(0, len);
    if (seq.startsWith('0')) continue;
    final y = apenasDigitos.substring(len, len + 4);
    final yi = int.tryParse(y);
    if (yi != null && yi >= 1990 && yi <= 2100) return len;
  }
  return null;
}

/// Reconstrói o corpo `sequencial/ano/SIGLA/…` a partir da digitação (com ou sem barras).
/// Não inclui o prefixo [kPrefixNumeroOficioLiminar].
String formatarProgressoNumeroOficioLiminar(String textoBruto) {
  var body = filtrarSimbolosCorpoNumeroOficio(extrairCorpoNumeroOficioLiminar(textoBruto));
  if (body.isEmpty) return '';

  if (body.contains('/')) {
    final partes = body.split('/').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (partes.isEmpty) return '';

    var seq = partes[0].replaceAll(RegExp(r'[^0-9]'), '');
    seq = seq.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (seq.isEmpty) return '';

    final out = StringBuffer(seq);
    if (partes.length >= 2) {
      var ano = partes[1].replaceAll(RegExp(r'[^0-9]'), '');
      if (ano.length > 4) ano = ano.substring(0, 4);
      out.write('/');
      out.write(ano);
    }
    for (var i = 2; i < partes.length; i++) {
      final sig = partes[i].replaceAll(RegExp(r'[^0-9A-Z]'), '');
      if (sig.isEmpty) continue;
      out.write('/');
      out.write(sig);
    }
    return out.toString();
  }

  final compacto = body.replaceAll('/', '');
  final m = RegExp(r'^(\d+)([A-Z0-9]*)$').firstMatch(compacto);
  if (m == null) return '';

  final digitos = m.group(1)!;
  final caudaAlfa = m.group(2) ?? '';

  final corte = indiceAnoAposSequencialNumeroOficio(digitos);
  if (corte == null) {
    var seq = digitos.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (seq.isEmpty) return '';
    if (caudaAlfa.isNotEmpty) {
      return '$seq/$caudaAlfa';
    }
    return seq;
  }

  final seq = digitos.substring(0, corte).replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (seq.isEmpty) return '';

  final ano = digitos.substring(corte, corte + 4);
  final restoDigitos = digitos.substring(corte + 4);
  final resto = '$restoDigitos$caudaAlfa';
  if (resto.isEmpty) return '$seq/$ano';
  return '$seq/$ano/$resto';
}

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
  if (!RegExp(r'^OF[ÍI]CIO\s').hasMatch(s)) {
    final prog = formatarProgressoNumeroOficioLiminar(s);
    if (prog.isNotEmpty) {
      s = '$kPrefixNumeroOficioLiminar$prog';
    }
  }
  s = s.replaceAllMapped(
    RegExp(r'N[º°.]?\s*', caseSensitive: false),
    (_) => 'Nº ',
  );
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (RegExp(r'^OF[ÍI]CIO').hasMatch(s)) {
    s = s.replaceFirst(
      RegExp(r'^OF[ÍI]CIO\s+(?:N[º°.]?\s*)?'),
      kPrefixNumeroOficioLiminar,
    );
  }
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
