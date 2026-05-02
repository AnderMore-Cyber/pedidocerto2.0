/// Classificação adulto/criança **no vínculo** liminar ↔ paciente (`liminar_pacientes_lnk.classificacao_etaria`).
enum PacienteClassificacaoEtariaVinculoLiminar {
  adulto('ADULTO', 'Adulto'),
  crianca('CRIANCA', 'Criança');

  const PacienteClassificacaoEtariaVinculoLiminar(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static PacienteClassificacaoEtariaVinculoLiminar fromDb(String? v) {
    final u = v?.toUpperCase().trim() ?? '';
    if (u == crianca.dbValue) return crianca;
    return adulto;
  }

  /// Heurística pela idade na data de referência (ex.: recebimento da liminar).
  static PacienteClassificacaoEtariaVinculoLiminar inferir({
    required DateTime? dataNascimento,
    required DateTime? dataReferencia,
  }) {
    if (dataNascimento == null || dataReferencia == null) return adulto;
    final dn = DateTime(dataNascimento.year, dataNascimento.month, dataNascimento.day);
    final ref = DateTime(dataReferencia.year, dataReferencia.month, dataReferencia.day);
    var anos = ref.year - dn.year;
    final m = ref.month - dn.month;
    if (m < 0 || (m == 0 && ref.day < dn.day)) anos--;
    return anos < 18 ? crianca : adulto;
  }
}

/// Resultado do vínculo liminar ↔ pacientes (`liminar_pacientes_lnk`).
class PacientesLiminarLinksSnapshot {
  const PacientesLiminarLinksSnapshot({
    required this.idsOrdenados,
    required this.classEtariaPorPacienteId,
  });

  final List<String> idsOrdenados;
  final Map<String, PacienteClassificacaoEtariaVinculoLiminar>
      classEtariaPorPacienteId;
}
