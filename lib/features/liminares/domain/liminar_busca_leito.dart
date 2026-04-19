// Taxonomia CNES para Busca por leito (Pasta 2 · ATCRUE): internação, complementares, hospital-dia.

enum LiminarBuscaLeitoMacro {
  internacao,
  complementarCritico,
  hospitalDia,
}

extension LiminarBuscaLeitoMacroX on LiminarBuscaLeitoMacro {
  String get dbValue {
    switch (this) {
      case LiminarBuscaLeitoMacro.internacao:
        return 'internacao';
      case LiminarBuscaLeitoMacro.complementarCritico:
        return 'complementar_critico';
      case LiminarBuscaLeitoMacro.hospitalDia:
        return 'hospital_dia';
    }
  }

  String get labelPt {
    switch (this) {
      case LiminarBuscaLeitoMacro.internacao:
        return 'Leitos de internação (comuns/enfermaria)';
      case LiminarBuscaLeitoMacro.complementarCritico:
        return 'Leitos complementares (críticos)';
      case LiminarBuscaLeitoMacro.hospitalDia:
        return 'Hospital-Dia';
    }
  }

  static LiminarBuscaLeitoMacro? fromDb(String? v) {
    if (v == null || v.isEmpty) return null;
    switch (v) {
      case 'internacao':
        return LiminarBuscaLeitoMacro.internacao;
      case 'complementar_critico':
        return LiminarBuscaLeitoMacro.complementarCritico;
      case 'hospital_dia':
        return LiminarBuscaLeitoMacro.hospitalDia;
      default:
        return null;
    }
  }
}

/// Linha de internação: código do grupo CNES (01–05) + tipo + texto de especialidade.
class LiminarBuscaLeitoInternacaoLinha {
  const LiminarBuscaLeitoInternacaoLinha({
    required this.codigoGrupo,
    required this.tipoLeito,
    required this.especialidadeDescricao,
  });

  final String codigoGrupo;
  final String tipoLeito;
  final String especialidadeDescricao;
}

/// Catálogo estático (CNES / uso operacional).
abstract final class LiminarBuscaLeitoCatalogo {
  static const internacao = <LiminarBuscaLeitoInternacaoLinha>[
    LiminarBuscaLeitoInternacaoLinha(
      codigoGrupo: '01',
      tipoLeito: 'Cirúrgico',
      especialidadeDescricao:
          'Cirurgia Geral, Ginecologia, Oncologia, Ortopedia/Traumatologia, Urologia, etc.',
    ),
    LiminarBuscaLeitoInternacaoLinha(
      codigoGrupo: '02',
      tipoLeito: 'Clínico',
      especialidadeDescricao:
          'Clínica Geral, Cardiologia, Doenças infectocontagiosas (isolamento), Nefrologia, Saúde mental.',
    ),
    LiminarBuscaLeitoInternacaoLinha(
      codigoGrupo: '03',
      tipoLeito: 'Obstétrico',
      especialidadeDescricao: 'Obstetrícia clínica, obstetrícia cirúrgica (puerpério e parto).',
    ),
    LiminarBuscaLeitoInternacaoLinha(
      codigoGrupo: '04',
      tipoLeito: 'Pediátrico',
      especialidadeDescricao: 'Clínica pediátrica, cirurgia pediátrica, tisiologia pediátrica.',
    ),
    LiminarBuscaLeitoInternacaoLinha(
      codigoGrupo: '05',
      tipoLeito: 'Outros',
      especialidadeDescricao: 'Reabilitação, psiquiatria (longo prazo), crônicos.',
    ),
  ];

  /// Identificador estável, nome legível, pede nível UTI (I/II/III), pede variante UCO (coronariana).
  static const complementar = <({
    String id,
    String nome,
    String? aplicacao,
    bool pedeNivelUt,
    bool pedeUco,
  })>[
    (
      id: 'uti_adulto',
      nome: 'UTI Adulto',
      aplicacao: 'Casos graves gerais (instabilidade hemodinâmica).',
      pedeNivelUt: true,
      pedeUco: false,
    ),
    (
      id: 'uti_ped',
      nome: 'UTI Pediátrica',
      aplicacao: 'Crianças (29 dias a 14/18 anos).',
      pedeNivelUt: true,
      pedeUco: false,
    ),
    (
      id: 'uti_neo',
      nome: 'UTI Neonatal',
      aplicacao: 'Recém-nascidos (0 a 28 dias).',
      pedeNivelUt: true,
      pedeUco: false,
    ),
    (
      id: 'uti_cor',
      nome: 'UTI Coronariana',
      aplicacao: 'Pós-infarto, angioplastias, insuficiência cardíaca grave.',
      pedeNivelUt: false,
      pedeUco: true,
    ),
    (
      id: 'uti_queim',
      nome: 'UTI Queimados',
      aplicacao: 'Grandes extensões de queimaduras.',
      pedeNivelUt: false,
      pedeUco: false,
    ),
    (
      id: 'ucin_co',
      nome: 'UCIN Co (convencional)',
      aplicacao: 'Cuidado intermediário neonatal (passo após a UTI).',
      pedeNivelUt: false,
      pedeUco: false,
    ),
    (
      id: 'ucin_ca',
      nome: 'UCIN Ca (canguru)',
      aplicacao: 'Cuidado intermediário neonatal (contato pele a pele).',
      pedeNivelUt: false,
      pedeUco: false,
    ),
    (
      id: 'uci_adu',
      nome: 'UCI Adulto',
      aplicacao: 'Grave, sem necessidade de ventilação mecânica invasiva.',
      pedeNivelUt: false,
      pedeUco: false,
    ),
    (
      id: 'uci_ped',
      nome: 'UCI Pediátrico',
      aplicacao: 'Passo intermediário para crianças estáveis.',
      pedeNivelUt: false,
      pedeUco: false,
    ),
  ];

  static const hospitalDia = (
    codigoGrupo: '06',
    titulo: 'Hospital-Dia',
    usoPrincipal:
        'Cirurgias de pequeno porte, quimioterapia, hemodiálise, AIDS, entre outros tratamentos contínuos.',
  );
}

/// Seleção persistida em [LiminarAtendimentoItem.buscaLeitoJson].
class LiminarBuscaLeitoSelecao {
  const LiminarBuscaLeitoSelecao({
    required this.macro,
    this.grupoCodigo,
    this.grupoTipoLeito,
    this.grupoEspecialidadeTexto,
    this.complementarTipoId,
    this.complementarTipoNome,
    this.utiNivel,
    this.ucoVariante,
    this.hospitalDiaTexto,
  });

  final LiminarBuscaLeitoMacro macro;
  final String? grupoCodigo;
  final String? grupoTipoLeito;
  final String? grupoEspecialidadeTexto;
  final String? complementarTipoId;
  final String? complementarTipoNome;
  /// Nível I, II ou III (UTI com tipificação CNES).
  final String? utiNivel;
  /// Ex.: "UCO Tipo II" / "UCO Tipo III" (UTI coronariana).
  final String? ucoVariante;
  final String? hospitalDiaTexto;

  String get linhaResumo {
    switch (macro) {
      case LiminarBuscaLeitoMacro.internacao:
        return 'Busca por leito (CNES) · Internação · Grupo $grupoCodigo $grupoTipoLeito · '
            '${grupoEspecialidadeTexto ?? '—'}';
      case LiminarBuscaLeitoMacro.complementarCritico:
        final base = complementarTipoNome ?? '—';
        final n = (utiNivel != null && utiNivel!.isNotEmpty) ? ' · Tipo $utiNivel' : '';
        final u = (ucoVariante != null && ucoVariante!.isNotEmpty) ? ' · $ucoVariante' : '';
        return 'Busca por leito (CNES) · Complementar · $base$n$u';
      case LiminarBuscaLeitoMacro.hospitalDia:
        return 'Busca por leito (CNES) · Hospital-Dia (Grupo 06) · ${hospitalDiaTexto ?? LiminarBuscaLeitoCatalogo.hospitalDia.usoPrincipal}';
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'macro': macro.dbValue,
        if (grupoCodigo != null) 'grupo_codigo': grupoCodigo,
        if (grupoTipoLeito != null) 'grupo_tipo_leito': grupoTipoLeito,
        if (grupoEspecialidadeTexto != null) 'grupo_especialidade': grupoEspecialidadeTexto,
        if (complementarTipoId != null) 'complementar_tipo_id': complementarTipoId,
        if (complementarTipoNome != null) 'complementar_tipo_nome': complementarTipoNome,
        if (utiNivel != null) 'uti_nivel': utiNivel,
        if (ucoVariante != null) 'uco_variante': ucoVariante,
        if (hospitalDiaTexto != null) 'hospital_dia_texto': hospitalDiaTexto,
      };

  factory LiminarBuscaLeitoSelecao.fromJson(Map<String, dynamic> m) {
    final macro = LiminarBuscaLeitoMacroX.fromDb(m['macro']?.toString()) ??
        LiminarBuscaLeitoMacro.internacao;
    return LiminarBuscaLeitoSelecao(
      macro: macro,
      grupoCodigo: m['grupo_codigo']?.toString(),
      grupoTipoLeito: m['grupo_tipo_leito']?.toString(),
      grupoEspecialidadeTexto: m['grupo_especialidade']?.toString(),
      complementarTipoId: m['complementar_tipo_id']?.toString(),
      complementarTipoNome: m['complementar_tipo_nome']?.toString(),
      utiNivel: m['uti_nivel']?.toString(),
      ucoVariante: m['uco_variante']?.toString(),
      hospitalDiaTexto: m['hospital_dia_texto']?.toString(),
    );
  }
}
