/// Papel do usuário dentro do módulo SisLiminar (independente de `perfil_sistema` global).
enum SisLiminarPerfilOperador {
  gestor('GESTOR', 'Gestor'),
  administrativo('ADMINISTRATIVO', 'Administrativo'),
  assessor('ASSESSOR', 'Assessor'),
  responsavelSetor('RESPONSAVEL_SETOR', 'Responsável pelo setor competente');

  const SisLiminarPerfilOperador(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static SisLiminarPerfilOperador? tryParse(String? v) {
    if (v == null || v.isEmpty) return null;
    final u = v.toUpperCase().trim();
    for (final e in SisLiminarPerfilOperador.values) {
      if (e.dbValue == u || e.name.toUpperCase() == u) return e;
    }
    return null;
  }
}
