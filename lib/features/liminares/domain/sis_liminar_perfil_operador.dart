/// Papéis **somente do módulo SisLiminar** (liminares), escolhidos no rodapé do shell.
/// Independentes do `perfil_sistema` global (ex.: administrador Macro Sigma-H).
enum SisLiminarPerfilOperador {
  /// Visão integral da liminar no módulo (lista completa, edição, PDF, todas as pastas).
  gestor('GESTOR', 'Gerente'),
  administrativo('ADMINISTRATIVO', 'Administrativo'),
  assessor('ASSESSOR', 'Assessor'),
  responsavelSetor('RESPONSAVEL_SETOR', 'Responsável pelo setor competente');

  const SisLiminarPerfilOperador(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static SisLiminarPerfilOperador? tryParse(String? v) {
    if (v == null || v.isEmpty) return null;
    final u = v.toUpperCase().trim();
    // Sinônimo exibido na UI e possível valor futuro gravado como GERENTE.
    if (u == 'GERENTE') return SisLiminarPerfilOperador.gestor;
    for (final e in SisLiminarPerfilOperador.values) {
      if (e.dbValue == u || e.name.toUpperCase() == u) return e;
    }
    return null;
  }
}
