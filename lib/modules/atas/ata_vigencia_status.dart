/// Status de vigência calculado a partir do intervalo [início, fim] (inclusive por data civil).
String? calcularStatusVigencia(
  DateTime? vigenciaInicio,
  DateTime? vigenciaFim, {
  DateTime? hoje,
}) {
  if (vigenciaInicio == null || vigenciaFim == null) return null;
  final ref = hoje ?? DateTime.now();
  final dRef = DateTime(ref.year, ref.month, ref.day);
  final dIni = DateTime(
    vigenciaInicio.year,
    vigenciaInicio.month,
    vigenciaInicio.day,
  );
  final dFim = DateTime(
    vigenciaFim.year,
    vigenciaFim.month,
    vigenciaFim.day,
  );
  if (dRef.isBefore(dIni)) {
    return 'A iniciar';
  }
  if (dRef.isAfter(dFim)) {
    return 'Vencida';
  }
  return 'Em vigência';
}
