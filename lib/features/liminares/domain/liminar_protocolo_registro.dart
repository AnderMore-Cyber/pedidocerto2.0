import 'dart:math';

/// Gera identificador único de protocolo de **registro** da liminar (distinto do protocolo de cumprimento).
String gerarProtocoloRegistroLiminar() {
  final d = DateTime.now();
  final r = Random().nextInt(900000) + 100000;
  return 'REG-SES-LIM-${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}-$r';
}
