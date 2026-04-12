/// Faixa etária para liminares (ECA / uso operacional SES).
/// Limites: criança &lt; 12 anos, adolescente 12–17, adulto 18–59, idoso ≥ 60.
enum FaixaEtariaLiminar {
  crianca('CRIANCA', 'Criança'),
  adolescente('ADOLESCENTE', 'Adolescente'),
  adulto('ADULTO', 'Adulto'),
  idoso('IDOSO', 'Idoso');

  const FaixaEtariaLiminar(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static FaixaEtariaLiminar? fromDb(String? v) {
    if (v == null || v.isEmpty) return null;
    final u = v.toUpperCase().trim();
    for (final e in FaixaEtariaLiminar.values) {
      if (e.dbValue == u) return e;
    }
    if (u.contains('CRIAN') || u.contains('CRIANÇ')) return FaixaEtariaLiminar.crianca;
    if (u.contains('ADOLES')) return FaixaEtariaLiminar.adolescente;
    if (u.contains('IDOS')) return FaixaEtariaLiminar.idoso;
    if (u.contains('ADULT')) return FaixaEtariaLiminar.adulto;
    return null;
  }

  /// Idade completa na data de referência (ex.: data de recebimento da liminar).
  static int idadeNaData(DateTime dataNascimento, DateTime referencia) {
    final n = DateTime(dataNascimento.year, dataNascimento.month, dataNascimento.day);
    final r = DateTime(referencia.year, referencia.month, referencia.day);
    var anos = r.year - n.year;
    final m = r.month - n.month;
    if (m < 0 || (m == 0 && r.day < n.day)) {
      anos--;
    }
    return anos;
  }

  static FaixaEtariaLiminar inferirPorDataNascimento(DateTime dataNascimento, DateTime referencia) {
    final i = idadeNaData(dataNascimento, referencia);
    if (i < 12) return FaixaEtariaLiminar.crianca;
    if (i < 18) return FaixaEtariaLiminar.adolescente;
    if (i < 60) return FaixaEtariaLiminar.adulto;
    return FaixaEtariaLiminar.idoso;
  }

  /// Texto para colunas legadas ou valor já persistido.
  static String? labelParaExibicao(String? valorPersistido) {
    if (valorPersistido == null || valorPersistido.isEmpty) return null;
    return FaixaEtariaLiminar.fromDb(valorPersistido)?.labelPt ?? valorPersistido;
  }
}

/// Quando o paciente tem DN no cadastro, a faixa da liminar deve refletir a idade na data de recebimento.
bool liminarFaixaDesalinhadaComDataNascimento({
  required DateTime dataNascimentoPaciente,
  required String? faixaEtariaPersistidaNaLiminar,
  required DateTime dataRecebimentoLiminar,
}) {
  final esperada =
      FaixaEtariaLiminar.inferirPorDataNascimento(dataNascimentoPaciente, dataRecebimentoLiminar);
  final salva = FaixaEtariaLiminar.fromDb(faixaEtariaPersistidaNaLiminar);
  if (salva == null) return true;
  return salva != esperada;
}
