/// Simulação de perfil no SisLiminar — **apenas administradores globais** (`perfil_sistema = administrador`).
enum SisLiminarSimulacaoPerfil {
  nenhum,
  convidado,
  altaGestao,
  gerente,
  administrativo,
  assessor,
  responsavelSetor,
}

extension SisLiminarSimulacaoPerfilX on SisLiminarSimulacaoPerfil {
  String get labelPt => switch (this) {
        SisLiminarSimulacaoPerfil.nenhum => 'Perfil real (sem simulação)',
        SisLiminarSimulacaoPerfil.convidado => 'Convidado (dashboard, só leitura)',
        SisLiminarSimulacaoPerfil.altaGestao => 'Alta gestão',
        SisLiminarSimulacaoPerfil.gerente => 'Gerente do módulo',
        SisLiminarSimulacaoPerfil.administrativo => 'Administrativo do módulo',
        SisLiminarSimulacaoPerfil.assessor => 'Assessor de pasta (demo: pasta 1)',
        SisLiminarSimulacaoPerfil.responsavelSetor =>
          'Responsável pelo setor (demo: pasta 1)',
      };

  String get storageValue => name;

  static SisLiminarSimulacaoPerfil parseStored(String? raw) {
    if (raw == null || raw.isEmpty) return SisLiminarSimulacaoPerfil.nenhum;
    for (final e in SisLiminarSimulacaoPerfil.values) {
      if (e.name == raw) return e;
    }
    return SisLiminarSimulacaoPerfil.nenhum;
  }
}
