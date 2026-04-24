// Normalização de texto para buscas (acentos, tokens em qualquer ordem).

const Map<int, String> kLiminarFoldLatinRune = {
  0x00e0: 'a', 0x00e1: 'a', 0x00e2: 'a', 0x00e3: 'a', 0x00e4: 'a', 0x00e5: 'a',
  0x00e6: 'ae',
  0x00e7: 'c',
  0x00e8: 'e', 0x00e9: 'e', 0x00ea: 'e', 0x00eb: 'e',
  0x00ec: 'i', 0x00ed: 'i', 0x00ee: 'i', 0x00ef: 'i',
  0x00f1: 'n',
  0x00f2: 'o', 0x00f3: 'o', 0x00f4: 'o', 0x00f5: 'o', 0x00f6: 'o', 0x00f8: 'o',
  0x0153: 'oe',
  0x00f9: 'u', 0x00fa: 'u', 0x00fb: 'u', 0x00fc: 'u',
  0x00fd: 'y', 0x00ff: 'y',
  0x00df: 'ss',
  0x0101: 'a', 0x0103: 'a', 0x0105: 'a',
  0x0107: 'c', 0x0109: 'c', 0x010b: 'c', 0x010d: 'c',
  0x010f: 'd', 0x0111: 'd',
  0x0113: 'e', 0x0115: 'e', 0x0117: 'e', 0x0119: 'e', 0x011b: 'e',
  0x011d: 'g', 0x011f: 'g', 0x0121: 'g', 0x0123: 'g',
  0x0125: 'h', 0x0127: 'h',
  0x0129: 'i', 0x012b: 'i', 0x012d: 'i', 0x012f: 'i', 0x0131: 'i',
  0x0135: 'j',
  0x0137: 'k', 0x0138: 'k',
  0x013a: 'l', 0x013c: 'l', 0x013e: 'l', 0x0140: 'l', 0x0142: 'l',
  0x0144: 'n', 0x0146: 'n', 0x0148: 'n', 0x0149: 'n',
  0x0151: 'o',
  0x0155: 'r', 0x0157: 'r', 0x0159: 'r',
  0x015b: 's', 0x015d: 's', 0x015f: 's', 0x0161: 's',
  0x0163: 't', 0x0165: 't', 0x0167: 't',
  0x0169: 'u', 0x016b: 'u', 0x016d: 'u', 0x016f: 'u', 0x0171: 'u', 0x0173: 'u',
  0x0175: 'w',
  0x0177: 'y',
  0x017a: 'z', 0x017c: 'z', 0x017e: 'z',
};

/// Minúsculas e sem diacríticos (ex.: "José" → "jose").
String liminarNormalizarBusca(String s) {
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    if (r >= 0x0300 && r <= 0x036f) {
      continue;
    }
    final folded = kLiminarFoldLatinRune[r];
    if (folded != null) {
      b.write(folded);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

/// Várias palavras em qualquer ordem; ignora acentos em [frase] e em [filtro].
bool liminarFraseContemTokensBusca(String frase, String filtro) {
  final norm = filtro.trim();
  if (norm.isEmpty) return true;
  final tokens = norm
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .map(liminarNormalizarBusca)
      .toList();
  if (tokens.isEmpty) return true;
  final haystack = liminarNormalizarBusca(frase);
  return tokens.every(haystack.contains);
}
