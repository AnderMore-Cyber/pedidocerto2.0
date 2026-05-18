// Modelos do módulo Gestão de Projetos (Supabase: projects, project_areas, …).

import 'dart:convert';

// --- Termo de Abertura / setor público ---

/// obra | ti | hibrido | outros (legado: obras, aquisicoes mapeados no [dbValue] / [fromDb])
enum TipoProjetoPublico {
  obra,
  ti,
  hibrido,
  outros;

  String get dbValue {
    switch (this) {
      case TipoProjetoPublico.obra:
        return 'obra';
      case TipoProjetoPublico.ti:
        return 'ti';
      case TipoProjetoPublico.hibrido:
        return 'hibrido';
      case TipoProjetoPublico.outros:
        return 'outros';
    }
  }

  static TipoProjetoPublico? fromDb(String? v) {
    if (v == null || v.isEmpty) return null;
    switch (v) {
      case 'obra':
      case 'obras':
        return TipoProjetoPublico.obra;
      case 'ti':
        return TipoProjetoPublico.ti;
      case 'hibrido':
        return TipoProjetoPublico.hibrido;
      case 'outros':
      case 'aquisicoes':
        return TipoProjetoPublico.outros;
      default:
        return null;
    }
  }

  static String label(TipoProjetoPublico t) {
    switch (t) {
      case TipoProjetoPublico.obra:
        return 'Obra';
      case TipoProjetoPublico.ti:
        return 'TI';
      case TipoProjetoPublico.hibrido:
        return 'Híbrido';
      case TipoProjetoPublico.outros:
        return 'Outros';
    }
  }
}

/// Filtro por arquivamento (`projects.archived_at`).
enum ProjetoArquivamentoFiltro {
  /// Painel e fluxos normais — exclui arquivados.
  apenasAtivos,
  /// Lista «Arquivados» (membros do time Alta Gestão).
  apenasArquivados,
  todos,
}

enum StatusProjetoPublico {
  rascunho,
  emAnalise,
  aprovado,
  emExecucao,
  suspenso,
  encerrado,
  cancelado;

  String get dbValue {
    switch (this) {
      case StatusProjetoPublico.rascunho:
        return 'rascunho';
      case StatusProjetoPublico.emAnalise:
        return 'em_analise';
      case StatusProjetoPublico.aprovado:
        return 'aprovado';
      case StatusProjetoPublico.emExecucao:
        return 'em_execucao';
      case StatusProjetoPublico.suspenso:
        return 'suspenso';
      case StatusProjetoPublico.encerrado:
        return 'encerrado';
      case StatusProjetoPublico.cancelado:
        return 'cancelado';
    }
  }

  static StatusProjetoPublico fromDb(String? v) {
    switch (v) {
      case 'em_analise':
        return StatusProjetoPublico.emAnalise;
      case 'aprovado':
        return StatusProjetoPublico.aprovado;
      case 'em_execucao':
        return StatusProjetoPublico.emExecucao;
      case 'suspenso':
        return StatusProjetoPublico.suspenso;
      case 'encerrado':
        return StatusProjetoPublico.encerrado;
      case 'cancelado':
        return StatusProjetoPublico.cancelado;
      default:
        return StatusProjetoPublico.rascunho;
    }
  }

  static String labelPt(StatusProjetoPublico s) {
    switch (s) {
      case StatusProjetoPublico.rascunho:
        return 'Rascunho';
      case StatusProjetoPublico.emAnalise:
        return 'Em análise';
      case StatusProjetoPublico.aprovado:
        return 'Aprovado';
      case StatusProjetoPublico.emExecucao:
        return 'Em execução';
      case StatusProjetoPublico.suspenso:
        return 'Suspenso';
      case StatusProjetoPublico.encerrado:
        return 'Encerrado';
      case StatusProjetoPublico.cancelado:
        return 'Cancelado';
    }
  }
}

enum RaciCodigo { r, a, c, i }

extension RaciCodigoX on RaciCodigo {
  String get dbValue {
    switch (this) {
      case RaciCodigo.r:
        return 'R';
      case RaciCodigo.a:
        return 'A';
      case RaciCodigo.c:
        return 'C';
      case RaciCodigo.i:
        return 'I';
    }
  }

  static RaciCodigo fromDb(String? v) {
    switch (v) {
      case 'R':
        return RaciCodigo.r;
      case 'A':
        return RaciCodigo.a;
      case 'C':
        return RaciCodigo.c;
      default:
        return RaciCodigo.i;
    }
  }
}

/// Registro de solicitação de mudança ao devolver o TAP (Alta Gestão).
class TapSolicitacaoAltaGestaoEntry {
  TapSolicitacaoAltaGestaoEntry({
    required this.id,
    required this.autorNome,
    this.autorUsuarioId,
    required this.emUtc,
    required this.texto,
    this.citacoesCodigoTap = const [],
  });

  final String id;
  final String autorNome;
  final String? autorUsuarioId;
  final DateTime emUtc;
  final String texto;
  final List<String> citacoesCodigoTap;

  Map<String, dynamic> toJson() => {
        'id': id,
        'autor_nome': autorNome,
        if (autorUsuarioId != null) 'autor_usuario_id': autorUsuarioId,
        'em': emUtc.toUtc().toIso8601String(),
        'texto': texto,
        'citacoes_codigo_tap': citacoesCodigoTap,
      };

  factory TapSolicitacaoAltaGestaoEntry.fromJson(Map<String, dynamic> json) {
    final cit = json['citacoes_codigo_tap'];
    var codes = <String>[];
    if (cit is List) {
      codes = cit.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
    }
    return TapSolicitacaoAltaGestaoEntry(
      id: json['id'] as String? ?? '',
      autorNome: json['autor_nome'] as String? ?? '',
      autorUsuarioId: json['autor_usuario_id'] as String?,
      emUtc: DateTime.tryParse(json['em']?.toString() ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
      texto: json['texto'] as String? ?? '',
      citacoesCodigoTap: codes,
    );
  }

  static List<TapSolicitacaoAltaGestaoEntry> listFromDynamic(dynamic raw) {
    if (raw == null) return [];
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        return listFromDynamic(decoded);
      } catch (_) {
        return [];
      }
    }
    if (raw is List) {
      final out = <TapSolicitacaoAltaGestaoEntry>[];
      for (final e in raw) {
        if (e is Map) {
          out.add(
              TapSolicitacaoAltaGestaoEntry.fromJson(Map<String, dynamic>.from(e)));
        }
      }
      return out;
    }
    return [];
  }
}

class ProjetoRiscoInicial {
  ProjetoRiscoInicial({
    required this.descricao,
    this.tipo,
    this.probabilidade,
    this.impacto,
    this.status,
  });

  final String descricao;
  final String? tipo;
  /// 1–5 para matriz 5×5 (mapa de riscos).
  final int? probabilidade;
  final int? impacto;
  /// `aberto` | `em_tratamento` | `resolvido` (legado: `mitigado` → resolvido).
  final String? status;

  int get score {
    final p = probabilidade ?? 3;
    final i = impacto ?? 3;
    return p * i;
  }

  /// Status canonico para persistencia e UI.
  String get statusCanonico {
    final s = (status ?? 'aberto').toLowerCase().trim();
    if (s == 'mitigado') return 'resolvido';
    if (s == 'em tratamento') return 'em_tratamento';
    if (s == 'em_tratamento' || s == 'resolvido') return s;
    return 'aberto';
  }

  static String legendaProbabilidade(int valor) {
    switch (valor.clamp(1, 5)) {
      case 1:
        return 'Muito baixa';
      case 2:
        return 'Baixa';
      case 3:
        return 'Média';
      case 4:
        return 'Alta';
      case 5:
        return 'Muito alta';
      default:
        return '';
    }
  }

  static String legendaImpacto(int valor) {
    switch (valor.clamp(1, 5)) {
      case 1:
        return 'Insignificante';
      case 2:
        return 'Baixo';
      case 3:
        return 'Moderado';
      case 4:
        return 'Alto';
      case 5:
        return 'Crítico';
      default:
        return '';
    }
  }

  ProjetoRiscoInicial copyWith({
    String? descricao,
    String? tipo,
    int? probabilidade,
    int? impacto,
    String? status,
    bool limparTipo = false,
  }) {
    return ProjetoRiscoInicial(
      descricao: descricao ?? this.descricao,
      tipo: limparTipo ? null : (tipo ?? this.tipo),
      probabilidade: probabilidade ?? this.probabilidade,
      impacto: impacto ?? this.impacto,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() => {
        'descricao': descricao,
        if (tipo != null) 'tipo': tipo,
        if (probabilidade != null) 'probabilidade': probabilidade,
        if (impacto != null) 'impacto': impacto,
        'status': statusCanonico,
      };

  factory ProjetoRiscoInicial.fromJson(Map<String, dynamic> json) {
    var st = json['status'] as String?;
    if (st != null) {
      final l = st.toLowerCase().trim();
      if (l == 'mitigado') st = 'resolvido';
    }
    return ProjetoRiscoInicial(
      descricao: json['descricao'] as String? ?? '',
      tipo: json['tipo'] as String?,
      probabilidade: json['probabilidade'] is int
          ? json['probabilidade'] as int
          : int.tryParse('${json['probabilidade']}'),
      impacto: json['impacto'] is int
          ? json['impacto'] as int
          : int.tryParse('${json['impacto']}'),
      status: st,
    );
  }
}

/// Risco da matriz P×I persistido em `project_risks` (execução do projeto).
enum RiscoMatrizStatus { monitorado, ocorrido, mitigado }

extension RiscoMatrizStatusX on RiscoMatrizStatus {
  String get dbValue => name;
  static RiscoMatrizStatus fromDb(String? v) {
    switch (v) {
      case 'ocorrido':
        return RiscoMatrizStatus.ocorrido;
      case 'mitigado':
        return RiscoMatrizStatus.mitigado;
      default:
        return RiscoMatrizStatus.monitorado;
    }
  }
}

class ProjectRiscoMatrizModel {
  ProjectRiscoMatrizModel({
    required this.id,
    required this.projectId,
    required this.descricaoDoRisco,
    required this.probabilidade,
    required this.impacto,
    required this.pontuacaoRisco,
    this.planoDeMitigacao,
    this.status = RiscoMatrizStatus.monitorado,
  });

  final String id;
  final String projectId;
  final String descricaoDoRisco;
  final int probabilidade;
  final int impacto;
  /// Coluna gerada no banco (P×I); mantida espelhada no modelo para UI offline.
  final int pontuacaoRisco;
  final String? planoDeMitigacao;
  final RiscoMatrizStatus status;

  int get score => probabilidade * impacto;

  factory ProjectRiscoMatrizModel.fromJson(Map<String, dynamic> json) {
    final p = json['probabilidade'] is int
        ? json['probabilidade'] as int
        : int.tryParse('${json['probabilidade']}') ?? 1;
    final im = json['impacto'] is int
        ? json['impacto'] as int
        : int.tryParse('${json['impacto']}') ?? 1;
    final gen = json['pontuacao_risco'] is int
        ? json['pontuacao_risco'] as int
        : int.tryParse('${json['pontuacao_risco']}');
    return ProjectRiscoMatrizModel(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      descricaoDoRisco: json['descricao_do_risco'] as String? ?? '',
      probabilidade: p.clamp(1, 5),
      impacto: im.clamp(1, 5),
      pontuacaoRisco: gen ?? (p * im),
      planoDeMitigacao: json['plano_de_mitigacao'] as String?,
      status: RiscoMatrizStatusX.fromDb(json['status_do_risco'] as String?),
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'project_id': projectId,
        'descricao_do_risco': descricaoDoRisco,
        'probabilidade': probabilidade.clamp(1, 5),
        'impacto': impacto.clamp(1, 5),
        if (planoDeMitigacao != null && planoDeMitigacao!.trim().isNotEmpty)
          'plano_de_mitigacao': planoDeMitigacao!.trim(),
        'status_do_risco': status.dbValue,
      };

  Map<String, dynamic> toJsonUpdate() => {
        'descricao_do_risco': descricaoDoRisco,
        'probabilidade': probabilidade.clamp(1, 5),
        'impacto': impacto.clamp(1, 5),
        'plano_de_mitigacao': planoDeMitigacao == null || planoDeMitigacao!.trim().isEmpty
            ? null
            : planoDeMitigacao!.trim(),
        'status_do_risco': status.dbValue,
      };
}

class TeamModel {
  TeamModel({
    required this.id,
    required this.nome,
    this.descricao,
    this.categoria,
    this.imagemFundoUrl,
  });

  final String id;
  final String nome;
  final String? descricao;
  final String? categoria;

  /// URL pública da imagem de fundo do card (opcional).
  final String? imagemFundoUrl;

  factory TeamModel.fromJson(Map<String, dynamic> json) {
    return TeamModel(
      id: json['id'] as String,
      nome: json['nome'] as String? ?? '',
      descricao: json['descricao'] as String?,
      categoria: json['categoria'] as String?,
      imagemFundoUrl: json['imagem_fundo_url'] as String?,
    );
  }

  Map<String, dynamic> toJsonInsert() {
    final img = imagemFundoUrl?.trim();
    return {
      'nome': nome,
      if (descricao != null) 'descricao': descricao,
      if (categoria != null) 'categoria': categoria,
      if (img != null && img.isNotEmpty) 'imagem_fundo_url': img,
    };
  }

  Map<String, dynamic> toJsonUpdate() {
    final img = imagemFundoUrl?.trim();
    return {
      'nome': nome,
      'descricao': descricao,
      'categoria': categoria,
      'imagem_fundo_url': (img == null || img.isEmpty) ? null : img,
    };
  }
}

class TeamMemberModel {
  TeamMemberModel({
    required this.teamId,
    required this.usuarioId,
    this.papel = 'membro',
  });

  final String teamId;
  final String usuarioId;
  final String papel;

  factory TeamMemberModel.fromJson(Map<String, dynamic> json) {
    return TeamMemberModel(
      teamId: json['team_id'] as String,
      usuarioId: json['usuario_id'] as String,
      papel: json['papel'] as String? ?? 'membro',
    );
  }
}

class ProjectModel {
  ProjectModel({
    required this.id,
    required this.nome,
    this.descricao,
    this.tipoProjeto,
    required this.dataInicio,
    required this.dataFim,
    this.createdBy,
    this.orgaoUnidade,
    this.justificativa,
    this.objetivos,
    this.escopo,
    this.escopoInclui,
    this.escopoExclui,
    this.tapSolicitacoesAltaGestao = const [],
    this.orcamentoEstimado,
    this.patrocinadorId,
    this.gerenteProjetoId,
    this.patrocinadorNomeManual,
    this.gerenteProjetoNomeManual,
    this.alinhamentoEstrategico,
    this.riscosIniciais = const [],
    this.status = StatusProjetoPublico.rascunho,
    this.deletedAt,
    this.seiNumeroProcesso,
    this.pncpIdentificador,
    this.tapRegistroNome,
    this.tapRegistroCargo,
    this.tapRegistroMatricula,
    this.tapRegistroUnidade,
    this.tapRegistroEm,
    this.tapEnviadoEm,
    this.tapAprovadoEm,
    this.tapAprovadoPor,
    this.projetoEstrategico = false,
    this.planoSimples = false,
    this.gutGravidade,
    this.gutUrgencia,
    this.gutTendencia,
    this.archivedAt,
    this.archivedByUserId,
    this.archivedByNome,
  });

  final String id;
  final String nome;
  final String? descricao;
  final String? tipoProjeto;
  final DateTime dataInicio;
  final DateTime dataFim;
  final String? createdBy;

  final String? orgaoUnidade;
  final String? justificativa;
  final String? objetivos;
  /// Campo legado (texto único); preferir [escopoInclui] / [escopoExclui].
  final String? escopo;
  final String? escopoInclui;
  final String? escopoExclui;
  final List<TapSolicitacaoAltaGestaoEntry> tapSolicitacoesAltaGestao;
  final double? orcamentoEstimado;
  final String? patrocinadorId;
  final String? gerenteProjetoId;

  /// Quando [patrocinadorId] é nulo: nome digitado no TAP (sem usuário no sistema).
  final String? patrocinadorNomeManual;
  final String? gerenteProjetoNomeManual;

  final String? alinhamentoEstrategico;
  final List<ProjetoRiscoInicial> riscosIniciais;
  final StatusProjetoPublico status;
  final DateTime? deletedAt;
  final String? seiNumeroProcesso;
  final String? pncpIdentificador;

  /// Snapshot de quem cadastrou o TAP (imutável após primeiro salvamento).
  final String? tapRegistroNome;
  final String? tapRegistroCargo;
  final String? tapRegistroMatricula;
  final String? tapRegistroUnidade;
  final DateTime? tapRegistroEm;
  final DateTime? tapEnviadoEm;
  final DateTime? tapAprovadoEm;
  final String? tapAprovadoPor;

  /// Prioridade no portfólio (relatórios estratégicos).
  final bool projetoEstrategico;

  /// Plano simplificado: na UI só entregas e tarefas (uma área técnica oculta no cadastro).
  final bool planoSimples;

  /// Matriz GUT (1–5 cada). [gutProduto] = G×U×T quando os três estão preenchidos.
  final int? gutGravidade;
  final int? gutUrgencia;
  final int? gutTendencia;

  /// Arquivamento pela Alta Gestão (fora do painel ativo quando preenchido).
  final DateTime? archivedAt;
  final String? archivedByUserId;
  final String? archivedByNome;

  int? get gutProduto {
    if (gutGravidade == null || gutUrgencia == null || gutTendencia == null) return null;
    return gutGravidade! * gutUrgencia! * gutTendencia!;
  }

  static List<ProjetoRiscoInicial> _riscosFromJson(dynamic raw) {
    if (raw == null) return [];
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>?;
        if (decoded == null) return [];
        return decoded
            .map((e) => ProjetoRiscoInicial.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        return [];
      }
    }
    if (raw is List) {
      return raw
          .map((e) => ProjetoRiscoInicial.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return [];
  }

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    final statusStr = json['status'] as String?;
    return ProjectModel(
      id: json['id'] as String,
      nome: json['nome'] as String? ?? '',
      descricao: json['descricao'] as String?,
      tipoProjeto: json['tipo_projeto'] as String?,
      dataInicio: DateTime.parse(json['data_inicio'] as String),
      dataFim: DateTime.parse(json['data_fim'] as String),
      createdBy: json['created_by'] as String?,
      orgaoUnidade: json['orgao_unidade'] as String?,
      justificativa: json['justificativa'] as String?,
      objetivos: json['objetivos'] as String?,
      escopo: json['escopo'] as String?,
      escopoInclui: json['escopo_inclui'] as String?,
      escopoExclui: json['escopo_exclui'] as String?,
      tapSolicitacoesAltaGestao: TapSolicitacaoAltaGestaoEntry.listFromDynamic(
          json['tap_solicitacoes_alta_gestao']),
      orcamentoEstimado: json['orcamento_estimado'] != null
          ? (json['orcamento_estimado'] is num
              ? (json['orcamento_estimado'] as num).toDouble()
              : double.tryParse(json['orcamento_estimado'].toString()))
          : null,
      patrocinadorId: json['patrocinador_id'] as String?,
      gerenteProjetoId: json['gerente_projeto_id'] as String?,
      patrocinadorNomeManual: json['patrocinador_nome_manual'] as String?,
      gerenteProjetoNomeManual: json['gerente_projeto_nome_manual'] as String?,
      alinhamentoEstrategico: json['alinhamento_estrategico'] as String?,
      riscosIniciais: _riscosFromJson(json['riscos_iniciais']),
      status: StatusProjetoPublico.fromDb(statusStr),
      deletedAt: json['deleted_at'] != null ? DateTime.tryParse(json['deleted_at'].toString()) : null,
      seiNumeroProcesso: json['sei_numero_processo'] as String?,
      pncpIdentificador: json['pncp_identificador'] as String?,
      tapRegistroNome: json['tap_registro_nome'] as String?,
      tapRegistroCargo: json['tap_registro_cargo'] as String?,
      tapRegistroMatricula: json['tap_registro_matricula'] as String?,
      tapRegistroUnidade: json['tap_registro_unidade'] as String?,
      tapRegistroEm: json['tap_registro_em'] != null
          ? DateTime.tryParse(json['tap_registro_em'].toString())
          : null,
      tapEnviadoEm: json['tap_enviado_em'] != null
          ? DateTime.tryParse(json['tap_enviado_em'].toString())
          : null,
      tapAprovadoEm: json['tap_aprovado_em'] != null
          ? DateTime.tryParse(json['tap_aprovado_em'].toString())
          : null,
      tapAprovadoPor: json['tap_aprovado_por'] as String?,
      projetoEstrategico: json['projeto_estrategico'] as bool? ?? false,
      planoSimples: json['plano_simples'] as bool? ?? false,
      gutGravidade: json['gut_gravidade'] as int?,
      gutUrgencia: json['gut_urgencia'] as int?,
      gutTendencia: json['gut_tendencia'] as int?,
      archivedAt: json['archived_at'] != null
          ? DateTime.tryParse(json['archived_at'].toString())?.toUtc()
          : null,
      archivedByUserId: json['archived_by_user_id'] as String?,
      archivedByNome: json['archived_by_nome'] as String?,
    );
  }

  Map<String, dynamic> toJsonInsert({bool includePrioridadePortfolio = true}) {
    final m = <String, dynamic>{
      'nome': nome,
      if (descricao != null) 'descricao': descricao,
      if (tipoProjeto != null) 'tipo_projeto': tipoProjeto,
      'data_inicio': dataInicio.toIso8601String().split('T').first,
      'data_fim': dataFim.toIso8601String().split('T').first,
      if (createdBy != null) 'created_by': createdBy,
      if (orgaoUnidade != null) 'orgao_unidade': orgaoUnidade,
      if (justificativa != null) 'justificativa': justificativa,
      if (objetivos != null) 'objetivos': objetivos,
      if (escopo != null) 'escopo': escopo,
      if (escopoInclui != null) 'escopo_inclui': escopoInclui,
      if (escopoExclui != null) 'escopo_exclui': escopoExclui,
      if (orcamentoEstimado != null) 'orcamento_estimado': orcamentoEstimado,
      if (patrocinadorId != null) 'patrocinador_id': patrocinadorId,
      if (gerenteProjetoId != null) 'gerente_projeto_id': gerenteProjetoId,
      if (patrocinadorNomeManual != null && patrocinadorNomeManual!.trim().isNotEmpty)
        'patrocinador_nome_manual': patrocinadorNomeManual!.trim(),
      if (gerenteProjetoNomeManual != null && gerenteProjetoNomeManual!.trim().isNotEmpty)
        'gerente_projeto_nome_manual': gerenteProjetoNomeManual!.trim(),
      if (alinhamentoEstrategico != null) 'alinhamento_estrategico': alinhamentoEstrategico,
      'riscos_iniciais': riscosIniciais.map((e) => e.toJson()).toList(),
      'status': status.dbValue,
      if (seiNumeroProcesso != null) 'sei_numero_processo': seiNumeroProcesso,
      if (pncpIdentificador != null) 'pncp_identificador': pncpIdentificador,
      if (tapRegistroNome != null) 'tap_registro_nome': tapRegistroNome,
      if (tapRegistroCargo != null) 'tap_registro_cargo': tapRegistroCargo,
      if (tapRegistroMatricula != null) 'tap_registro_matricula': tapRegistroMatricula,
      if (tapRegistroUnidade != null) 'tap_registro_unidade': tapRegistroUnidade,
      if (tapRegistroEm != null) 'tap_registro_em': tapRegistroEm!.toUtc().toIso8601String(),
      if (tapEnviadoEm != null) 'tap_enviado_em': tapEnviadoEm!.toUtc().toIso8601String(),
      if (tapAprovadoEm != null) 'tap_aprovado_em': tapAprovadoEm!.toUtc().toIso8601String(),
      if (tapAprovadoPor != null) 'tap_aprovado_por': tapAprovadoPor,
    };
    if (includePrioridadePortfolio) {
      m['projeto_estrategico'] = projetoEstrategico;
      if (gutGravidade != null) m['gut_gravidade'] = gutGravidade;
      if (gutUrgencia != null) m['gut_urgencia'] = gutUrgencia;
      if (gutTendencia != null) m['gut_tendencia'] = gutTendencia;
    }
    m['plano_simples'] = planoSimples;
    if (tapSolicitacoesAltaGestao.isNotEmpty) {
      m['tap_solicitacoes_alta_gestao'] =
          tapSolicitacoesAltaGestao.map((e) => e.toJson()).toList();
    }
    return m;
  }

  Map<String, dynamic> toJsonUpdate({bool includePrioridadePortfolio = true}) {
    final m = <String, dynamic>{
      'nome': nome,
      'descricao': descricao,
      'tipo_projeto': tipoProjeto,
      'data_inicio': dataInicio.toIso8601String().split('T').first,
      'data_fim': dataFim.toIso8601String().split('T').first,
      'orgao_unidade': orgaoUnidade,
      'justificativa': justificativa,
      'objetivos': objetivos,
      'escopo': escopo,
      'escopo_inclui': escopoInclui,
      'escopo_exclui': escopoExclui,
      'orcamento_estimado': orcamentoEstimado,
      'patrocinador_id': patrocinadorId,
      'gerente_projeto_id': gerenteProjetoId,
      'patrocinador_nome_manual': patrocinadorNomeManual?.trim().isEmpty ?? true
          ? null
          : patrocinadorNomeManual!.trim(),
      'gerente_projeto_nome_manual': gerenteProjetoNomeManual?.trim().isEmpty ?? true
          ? null
          : gerenteProjetoNomeManual!.trim(),
      'alinhamento_estrategico': alinhamentoEstrategico,
      'riscos_iniciais': riscosIniciais.map((e) => e.toJson()).toList(),
      'status': status.dbValue,
      'sei_numero_processo': seiNumeroProcesso,
      'pncp_identificador': pncpIdentificador,
      'tap_registro_nome': tapRegistroNome,
      'tap_registro_cargo': tapRegistroCargo,
      'tap_registro_matricula': tapRegistroMatricula,
      'tap_registro_unidade': tapRegistroUnidade,
      'tap_registro_em': tapRegistroEm?.toUtc().toIso8601String(),
      'tap_enviado_em': tapEnviadoEm?.toUtc().toIso8601String(),
      'tap_aprovado_em': tapAprovadoEm?.toUtc().toIso8601String(),
      'tap_aprovado_por': tapAprovadoPor,
    };
    if (includePrioridadePortfolio) {
      m['projeto_estrategico'] = projetoEstrategico;
      m['gut_gravidade'] = gutGravidade;
      m['gut_urgencia'] = gutUrgencia;
      m['gut_tendencia'] = gutTendencia;
    }
    m['plano_simples'] = planoSimples;
    return m;
  }

  ProjectModel copyWith({
    String? id,
    String? nome,
    String? descricao,
    String? tipoProjeto,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? createdBy,
    String? orgaoUnidade,
    String? justificativa,
    String? objetivos,
    String? escopo,
    String? escopoInclui,
    String? escopoExclui,
    List<TapSolicitacaoAltaGestaoEntry>? tapSolicitacoesAltaGestao,
    double? orcamentoEstimado,
    String? patrocinadorId,
    String? gerenteProjetoId,
    String? patrocinadorNomeManual,
    String? gerenteProjetoNomeManual,
    String? alinhamentoEstrategico,
    List<ProjetoRiscoInicial>? riscosIniciais,
    StatusProjetoPublico? status,
    DateTime? deletedAt,
    String? seiNumeroProcesso,
    String? pncpIdentificador,
    String? tapRegistroNome,
    String? tapRegistroCargo,
    String? tapRegistroMatricula,
    String? tapRegistroUnidade,
    DateTime? tapRegistroEm,
    DateTime? tapEnviadoEm,
    DateTime? tapAprovadoEm,
    String? tapAprovadoPor,
    bool? projetoEstrategico,
    bool? planoSimples,
    int? gutGravidade,
    int? gutUrgencia,
    int? gutTendencia,
    DateTime? archivedAt,
    String? archivedByUserId,
    String? archivedByNome,
  }) {
    return ProjectModel(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      descricao: descricao ?? this.descricao,
      tipoProjeto: tipoProjeto ?? this.tipoProjeto,
      dataInicio: dataInicio ?? this.dataInicio,
      dataFim: dataFim ?? this.dataFim,
      createdBy: createdBy ?? this.createdBy,
      orgaoUnidade: orgaoUnidade ?? this.orgaoUnidade,
      justificativa: justificativa ?? this.justificativa,
      objetivos: objetivos ?? this.objetivos,
      escopo: escopo ?? this.escopo,
      escopoInclui: escopoInclui ?? this.escopoInclui,
      escopoExclui: escopoExclui ?? this.escopoExclui,
      tapSolicitacoesAltaGestao:
          tapSolicitacoesAltaGestao ?? this.tapSolicitacoesAltaGestao,
      orcamentoEstimado: orcamentoEstimado ?? this.orcamentoEstimado,
      patrocinadorId: patrocinadorId ?? this.patrocinadorId,
      gerenteProjetoId: gerenteProjetoId ?? this.gerenteProjetoId,
      patrocinadorNomeManual: patrocinadorNomeManual ?? this.patrocinadorNomeManual,
      gerenteProjetoNomeManual: gerenteProjetoNomeManual ?? this.gerenteProjetoNomeManual,
      alinhamentoEstrategico: alinhamentoEstrategico ?? this.alinhamentoEstrategico,
      riscosIniciais: riscosIniciais ?? this.riscosIniciais,
      status: status ?? this.status,
      deletedAt: deletedAt ?? this.deletedAt,
      seiNumeroProcesso: seiNumeroProcesso ?? this.seiNumeroProcesso,
      pncpIdentificador: pncpIdentificador ?? this.pncpIdentificador,
      tapRegistroNome: tapRegistroNome ?? this.tapRegistroNome,
      tapRegistroCargo: tapRegistroCargo ?? this.tapRegistroCargo,
      tapRegistroMatricula: tapRegistroMatricula ?? this.tapRegistroMatricula,
      tapRegistroUnidade: tapRegistroUnidade ?? this.tapRegistroUnidade,
      tapRegistroEm: tapRegistroEm ?? this.tapRegistroEm,
      tapEnviadoEm: tapEnviadoEm ?? this.tapEnviadoEm,
      tapAprovadoEm: tapAprovadoEm ?? this.tapAprovadoEm,
      tapAprovadoPor: tapAprovadoPor ?? this.tapAprovadoPor,
      projetoEstrategico: projetoEstrategico ?? this.projetoEstrategico,
      planoSimples: planoSimples ?? this.planoSimples,
      gutGravidade: gutGravidade ?? this.gutGravidade,
      gutUrgencia: gutUrgencia ?? this.gutUrgencia,
      gutTendencia: gutTendencia ?? this.gutTendencia,
      archivedAt: archivedAt ?? this.archivedAt,
      archivedByUserId: archivedByUserId ?? this.archivedByUserId,
      archivedByNome: archivedByNome ?? this.archivedByNome,
    );
  }
}

/// Membro da equipe do projeto (matriz RACI).
class ProjectTeamMemberModel {
  ProjectTeamMemberModel({
    required this.id,
    required this.projectId,
    required this.usuarioId,
    this.papel = 'Membro',
    this.raciCodigo = RaciCodigo.i,
    this.responsabilidadesRaci = const <String, dynamic>{},
    this.dataDesignacao,
    this.portariaDesignacao,
    this.observacoes,
    this.usuarioNome,
    this.usuarioEmail,
    this.usuarioCargo,
  });

  final String id;
  final String projectId;
  final String usuarioId;
  final String papel;
  final RaciCodigo raciCodigo;
  final Map<String, dynamic> responsabilidadesRaci;
  final DateTime? dataDesignacao;
  final String? portariaDesignacao;
  final String? observacoes;
  final String? usuarioNome;
  final String? usuarioEmail;
  final String? usuarioCargo;

  factory ProjectTeamMemberModel.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> extra = {};
    final rr = json['responsabilidades_raci'];
    if (rr is Map) {
      extra = Map<String, dynamic>.from(rr);
    }
    String? nome;
    String? email;
    String? cargo;
    final u = json['usuarios'];
    if (u is Map<String, dynamic>) {
      nome = u['nome'] as String?;
      email = u['email'] as String?;
      cargo = u['cargo'] as String?;
    }
    return ProjectTeamMemberModel(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      usuarioId: json['usuario_id'] as String,
      papel: json['papel'] as String? ?? 'Membro',
      raciCodigo: RaciCodigoX.fromDb(json['raci_codigo'] as String?),
      responsabilidadesRaci: extra,
      dataDesignacao:
          json['data_designacao'] != null ? DateTime.tryParse(json['data_designacao'].toString()) : null,
      portariaDesignacao: json['portaria_designacao'] as String?,
      observacoes: json['observacoes'] as String?,
      usuarioNome: nome,
      usuarioEmail: email,
      usuarioCargo: cargo,
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'project_id': projectId,
        'usuario_id': usuarioId,
        'papel': papel,
        'raci_codigo': raciCodigo.dbValue,
        'responsabilidades_raci': responsabilidadesRaci,
        if (dataDesignacao != null) 'data_designacao': dataDesignacao!.toIso8601String().split('T').first,
        if (portariaDesignacao != null) 'portaria_designacao': portariaDesignacao,
        if (observacoes != null) 'observacoes': observacoes,
      };

  Map<String, dynamic> toJsonUpdate() => {
        'papel': papel,
        'raci_codigo': raciCodigo.dbValue,
        'responsabilidades_raci': responsabilidadesRaci,
        'data_designacao': dataDesignacao?.toIso8601String().split('T').first,
        'portaria_designacao': portariaDesignacao,
        'observacoes': observacoes,
      };
}

class ProjectAreaModel {
  ProjectAreaModel({
    required this.id,
    required this.projectId,
    required this.teamId,
    required this.nome,
    required this.dataInicio,
    required this.dataFim,
    this.teamNome,
    this.responsavelId,
    this.responsavelNome,
    /// Só pode concluir esta etapa após a entrega referenciada estar finalizada (regra de negócio na UI).
    this.dependsOnDemandId,
    this.marcoDeConclusao = false,
    this.incluidoAltaGestao = false,
    this.arquivadoAt,
    this.justificativa,
    this.objetivos,
    this.escopoInclui,
    this.escopoExclui,
    this.alinhamentoEstrategico,
  });

  final String id;
  final String projectId;
  final String teamId;
  final String nome;
  final DateTime dataInicio;
  final DateTime dataFim;
  final String? teamNome;
  /// Servidor responsável pela etapa (fase).
  final String? responsavelId;
  final String? responsavelNome;
  final String? dependsOnDemandId;
  /// Marco (milestone) ao término desta etapa.
  final bool marcoDeConclusao;
  /// Incluída pelo fluxo de solicitação da Alta Gestão na devolução do TAP.
  final bool incluidoAltaGestao;
  final DateTime? arquivadoAt;
  final String? justificativa;
  final String? objetivos;
  final String? escopoInclui;
  final String? escopoExclui;
  final String? alinhamentoEstrategico;

  factory ProjectAreaModel.fromJson(Map<String, dynamic> json) {
    String? teamNome;
    final t = json['teams'];
    if (t is Map<String, dynamic>) {
      teamNome = t['nome'] as String?;
    }
    String? respNome;
    String? respId;
    final ra = json['resp_area'];
    if (ra is Map<String, dynamic>) {
      respNome = ra['nome'] as String?;
      respId = ra['id'] as String?;
    }
    return ProjectAreaModel(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      teamId: json['team_id'] as String,
      nome: json['nome'] as String? ?? '',
      dataInicio: DateTime.parse(json['data_inicio'] as String),
      dataFim: DateTime.parse(json['data_fim'] as String),
      teamNome: teamNome,
      responsavelId: (json['responsavel_id'] as String?) ?? respId,
      responsavelNome: respNome,
      dependsOnDemandId: json['depends_on_demand_id'] as String?,
      marcoDeConclusao: json['marco_de_conclusao'] as bool? ?? false,
      incluidoAltaGestao: json['incluido_alta_gestao'] as bool? ?? false,
      arquivadoAt: DateTime.tryParse(
          json['arquivado_at']?.toString() ?? '')?.toUtc(),
      justificativa: json['justificativa'] as String?,
      objetivos: json['objetivos'] as String?,
      escopoInclui: json['escopo_inclui'] as String?,
      escopoExclui: json['escopo_exclui'] as String?,
      alinhamentoEstrategico: json['alinhamento_estrategico'] as String?,
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'project_id': projectId,
        'team_id': teamId,
        'nome': nome,
        'data_inicio': dataInicio.toIso8601String().split('T').first,
        'data_fim': dataFim.toIso8601String().split('T').first,
        if (responsavelId != null) 'responsavel_id': responsavelId,
        if (dependsOnDemandId != null) 'depends_on_demand_id': dependsOnDemandId,
        if (marcoDeConclusao) 'marco_de_conclusao': true,
        if (incluidoAltaGestao) 'incluido_alta_gestao': true,
        if (justificativa != null && justificativa!.trim().isNotEmpty)
          'justificativa': justificativa!.trim(),
        if (objetivos != null && objetivos!.trim().isNotEmpty)
          'objetivos': objetivos!.trim(),
        if (escopoInclui != null && escopoInclui!.trim().isNotEmpty)
          'escopo_inclui': escopoInclui!.trim(),
        if (escopoExclui != null && escopoExclui!.trim().isNotEmpty)
          'escopo_exclui': escopoExclui!.trim(),
        if (alinhamentoEstrategico != null &&
            alinhamentoEstrategico!.trim().isNotEmpty)
          'alinhamento_estrategico': alinhamentoEstrategico!.trim(),
      };
}

/// agile = Scrum/sprint; waterfall = obra/cascata.
enum DemandaTipoRito { agile, waterfall }

extension DemandaTipoRitoX on DemandaTipoRito {
  String get dbValue => name;
  static DemandaTipoRito fromDb(String? v) {
    if (v == 'waterfall') return DemandaTipoRito.waterfall;
    return DemandaTipoRito.agile;
  }
}

class ProjectDemandModel {
  ProjectDemandModel({
    required this.id,
    required this.areaId,
    required this.nome,
    this.descricao,
    required this.tipoRito,
    required this.dataInicio,
    required this.dataFim,
    this.responsavelId,
    this.responsavelNome,
    this.criteriosDeAceite,
    this.responsavelAprovacaoId,
    this.responsavelAprovacaoNome,
    this.dataLimite,
    this.riscoVinculadoId,
    this.dependsOnDemandId,
    this.incluidoAltaGestao = false,
    this.arquivadoAt,
  });

  final String id;
  final String areaId;
  final String nome;
  final String? descricao;
  final DemandaTipoRito tipoRito;
  final DateTime dataInicio;
  final DateTime dataFim;
  /// Servidor responsável pela entrega.
  final String? responsavelId;
  final String? responsavelNome;
  final String? criteriosDeAceite;
  final String? responsavelAprovacaoId;
  final String? responsavelAprovacaoNome;
  final DateTime? dataLimite;
  final String? riscoVinculadoId;
  final String? dependsOnDemandId;
  final bool incluidoAltaGestao;
  final DateTime? arquivadoAt;

  factory ProjectDemandModel.fromJson(Map<String, dynamic> json) {
    String? respNome;
    String? respId;
    final rd = json['resp_demanda'];
    if (rd is Map<String, dynamic>) {
      respNome = rd['nome'] as String?;
      respId = rd['id'] as String?;
    }
    String? apNome;
    String? apId;
    final ra = json['resp_aprovacao'];
    if (ra is Map<String, dynamic>) {
      apNome = ra['nome'] as String?;
      apId = ra['id'] as String?;
    }
    DateTime? dLim;
    final dl = json['data_limite'];
    if (dl is String && dl.isNotEmpty) {
      dLim = DateTime.tryParse(dl);
    }
    return ProjectDemandModel(
      id: json['id'] as String,
      areaId: json['area_id'] as String,
      nome: json['nome'] as String? ?? '',
      descricao: json['descricao'] as String?,
      tipoRito: DemandaTipoRitoX.fromDb(json['tipo_rito'] as String?),
      dataInicio: DateTime.parse(json['data_inicio'] as String),
      dataFim: DateTime.parse(json['data_fim'] as String),
      responsavelId: (json['responsavel_id'] as String?) ?? respId,
      responsavelNome: respNome,
      criteriosDeAceite: json['criterios_de_aceite'] as String?,
      responsavelAprovacaoId:
          (json['responsavel_aprovacao_id'] as String?) ?? apId,
      responsavelAprovacaoNome: apNome,
      dataLimite: dLim,
      riscoVinculadoId: json['risco_vinculado_id'] as String?,
      dependsOnDemandId: json['depends_on_demand_id'] as String?,
      incluidoAltaGestao: json['incluido_alta_gestao'] as bool? ?? false,
      arquivadoAt: DateTime.tryParse(
          json['arquivado_at']?.toString() ?? '')?.toUtc(),
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'area_id': areaId,
        'nome': nome,
        if (descricao != null) 'descricao': descricao,
        'tipo_rito': tipoRito.dbValue,
        'data_inicio': dataInicio.toIso8601String().split('T').first,
        'data_fim': dataFim.toIso8601String().split('T').first,
        if (responsavelId != null) 'responsavel_id': responsavelId,
        if (criteriosDeAceite != null && criteriosDeAceite!.trim().isNotEmpty)
          'criterios_de_aceite': criteriosDeAceite!.trim(),
        if (responsavelAprovacaoId != null)
          'responsavel_aprovacao_id': responsavelAprovacaoId,
        if (dataLimite != null)
          'data_limite':
              '${dataLimite!.year}-${dataLimite!.month.toString().padLeft(2, '0')}-${dataLimite!.day.toString().padLeft(2, '0')}',
        if (riscoVinculadoId != null) 'risco_vinculado_id': riscoVinculadoId,
        if (dependsOnDemandId != null) 'depends_on_demand_id': dependsOnDemandId,
        if (incluidoAltaGestao) 'incluido_alta_gestao': true,
      };
}

enum TaskStatusProjeto { aberta, emAndamento, impedida, revisao, concluida }

extension TaskStatusProjetoX on TaskStatusProjeto {
  String get dbValue {
    switch (this) {
      case TaskStatusProjeto.aberta:
        return 'aberta';
      case TaskStatusProjeto.emAndamento:
        return 'em_andamento';
      case TaskStatusProjeto.impedida:
        return 'impedida';
      case TaskStatusProjeto.revisao:
        return 'revisao';
      case TaskStatusProjeto.concluida:
        return 'concluida';
    }
  }

  static TaskStatusProjeto fromDb(String? v) {
    switch (v) {
      case 'em_andamento':
        return TaskStatusProjeto.emAndamento;
      case 'impedida':
        return TaskStatusProjeto.impedida;
      case 'revisao':
        return TaskStatusProjeto.revisao;
      case 'concluida':
        return TaskStatusProjeto.concluida;
      default:
        return TaskStatusProjeto.aberta;
    }
  }
}

class TaskChecklistItemModel {
  TaskChecklistItemModel({
    required this.id,
    required this.taskId,
    required this.titulo,
    this.concluido = false,
    this.ordem = 0,
    this.arquivadoAt,
    this.createdAt,
    this.dataPrazo,
    this.observacao,
  });

  final String id;
  final String taskId;
  final String titulo;
  final bool concluido;
  final int ordem;
  final DateTime? arquivadoAt;
  final DateTime? createdAt;
  final DateTime? dataPrazo;
  final String? observacao;

  factory TaskChecklistItemModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic v) {
      if (v == null) return null;
      final s = v.toString();
      if (s.length >= 10) {
        return DateTime.tryParse(s.substring(0, 10));
      }
      return DateTime.tryParse(s);
    }

    return TaskChecklistItemModel(
      id: json['id'] as String,
      taskId: json['task_id'] as String,
      titulo: json['titulo'] as String? ?? '',
      concluido: json['concluido'] as bool? ?? false,
      ordem: json['ordem'] is int ? json['ordem'] as int : int.tryParse('${json['ordem']}') ?? 0,
      arquivadoAt: DateTime.tryParse(
          json['arquivado_at']?.toString() ?? '')?.toUtc(),
      createdAt: DateTime.tryParse(
          json['created_at']?.toString() ?? '')?.toUtc(),
      dataPrazo: parseDate(json['data_prazo']),
      observacao: json['observacao'] as String?,
    );
  }

  TaskChecklistItemModel copyWith({
    String? id,
    String? taskId,
    String? titulo,
    bool? concluido,
    int? ordem,
    DateTime? arquivadoAt,
    DateTime? createdAt,
    DateTime? dataPrazo,
    String? observacao,
    bool clearArquivadoAt = false,
    bool clearDataPrazo = false,
    bool clearObservacao = false,
  }) {
    return TaskChecklistItemModel(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      titulo: titulo ?? this.titulo,
      concluido: concluido ?? this.concluido,
      ordem: ordem ?? this.ordem,
      arquivadoAt:
          clearArquivadoAt ? null : (arquivadoAt ?? this.arquivadoAt),
      createdAt: createdAt ?? this.createdAt,
      dataPrazo: clearDataPrazo ? null : (dataPrazo ?? this.dataPrazo),
      observacao:
          clearObservacao ? null : (observacao ?? this.observacao),
    );
  }
}

class TaskProjetoModel {
  TaskProjetoModel({
    required this.id,
    required this.demandId,
    required this.titulo,
    this.descricao,
    this.porQue,
    this.onde,
    this.como,
    this.quanto,
    this.estimativaEsforco,
    this.temImpedimento = false,
    this.impedimentoTexto,
    required this.status,
    required this.dataInicio,
    required this.dataFim,
    this.responsavelId,
    this.responsavelNome,
    this.dependsOnDemandId,
    this.incluidoAltaGestao = false,
    this.checklistItems = const [],
    this.arquivadoAt,
  });

  final String id;
  final String demandId;
  final String titulo;
  final String? descricao;
  /// 5W2H (opcional): motivo — o quê / quem / quando já estão em título, descrição, responsável e datas.
  final String? porQue;
  final String? onde;
  final String? como;
  /// 5W2H: valor em R$ (opcional); somado no total do projeto.
  final double? quanto;
  /// Horas ou story points (texto livre).
  final String? estimativaEsforco;
  final bool temImpedimento;
  final String? impedimentoTexto;
  final TaskStatusProjeto status;
  final DateTime dataInicio;
  final DateTime dataFim;
  final String? responsavelId;
  final String? responsavelNome;
  final String? dependsOnDemandId;
  final bool incluidoAltaGestao;
  final List<TaskChecklistItemModel> checklistItems;
  final DateTime? arquivadoAt;

  factory TaskProjetoModel.fromJson(Map<String, dynamic> json) {
    final j = Map<String, dynamic>.from(json);
    final rawCheck = j.remove('task_checklist_items');
    final checklist = <TaskChecklistItemModel>[];
    if (rawCheck is List) {
      for (final x in rawCheck) {
        if (x is! Map) continue;
        checklist.add(
            TaskChecklistItemModel.fromJson(Map<String, dynamic>.from(x)));
      }
      checklist.sort((a, b) => a.ordem.compareTo(b.ordem));
    }
    String? respNome;
    String? respId;
    final rt = j['resp_task'];
    if (rt is Map<String, dynamic>) {
      respNome = rt['nome'] as String?;
      respId = rt['id'] as String?;
    }
    return TaskProjetoModel(
      id: j['id'] as String,
      demandId: j['demand_id'] as String,
      titulo: j['titulo'] as String? ?? '',
      descricao: j['descricao'] as String?,
      porQue: j['por_que'] as String?,
      onde: j['onde'] as String?,
      como: j['como'] as String?,
      quanto: _doubleFromJson(j['quanto']),
      estimativaEsforco: j['estimativa_esforco'] as String?,
      temImpedimento: j['tem_impedimento'] as bool? ?? false,
      impedimentoTexto: j['impedimento_texto'] as String?,
      status: TaskStatusProjetoX.fromDb(j['status'] as String?),
      dataInicio: DateTime.parse(j['data_inicio'] as String),
      dataFim: DateTime.parse(j['data_fim'] as String),
      responsavelId: (j['responsavel_id'] as String?) ?? respId,
      responsavelNome: respNome,
      dependsOnDemandId: j['depends_on_demand_id'] as String?,
      incluidoAltaGestao: j['incluido_alta_gestao'] as bool? ?? false,
      checklistItems: checklist,
      arquivadoAt:
          DateTime.tryParse(j['arquivado_at']?.toString() ?? '')?.toUtc(),
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'demand_id': demandId,
        'titulo': titulo,
        if (descricao != null) 'descricao': descricao,
        if (porQue != null && porQue!.trim().isNotEmpty) 'por_que': porQue!.trim(),
        if (onde != null && onde!.trim().isNotEmpty) 'onde': onde!.trim(),
        if (como != null && como!.trim().isNotEmpty) 'como': como!.trim(),
        if (quanto != null) 'quanto': quanto,
        if (estimativaEsforco != null && estimativaEsforco!.trim().isNotEmpty)
          'estimativa_esforco': estimativaEsforco!.trim(),
        'tem_impedimento': temImpedimento,
        if (impedimentoTexto != null && impedimentoTexto!.trim().isNotEmpty)
          'impedimento_texto': impedimentoTexto!.trim(),
        'status': status.dbValue,
        'data_inicio': dataInicio.toIso8601String().split('T').first,
        'data_fim': dataFim.toIso8601String().split('T').first,
        if (responsavelId != null) 'responsavel_id': responsavelId,
        if (dependsOnDemandId != null) 'depends_on_demand_id': dependsOnDemandId,
        if (incluidoAltaGestao) 'incluido_alta_gestao': true,
      };

  TaskProjetoModel copyWith({
    String? id,
    String? demandId,
    String? titulo,
    String? descricao,
    String? porQue,
    String? onde,
    String? como,
    double? quanto,
    String? estimativaEsforco,
    bool? temImpedimento,
    String? impedimentoTexto,
    TaskStatusProjeto? status,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? responsavelId,
    String? responsavelNome,
    String? dependsOnDemandId,
    bool? incluidoAltaGestao,
    List<TaskChecklistItemModel>? checklistItems,
    DateTime? arquivadoAt,
    bool clearDescricao = false,
    bool clearPorQue = false,
    bool clearOnde = false,
    bool clearComo = false,
    bool clearQuanto = false,
    bool clearEstimativaEsforco = false,
    bool clearImpedimentoTexto = false,
    bool clearResponsavel = false,
    bool clearDependsOnDemand = false,
    bool clearArquivadoAt = false,
  }) {
    return TaskProjetoModel(
      id: id ?? this.id,
      demandId: demandId ?? this.demandId,
      titulo: titulo ?? this.titulo,
      descricao: clearDescricao ? null : (descricao ?? this.descricao),
      porQue: clearPorQue ? null : (porQue ?? this.porQue),
      onde: clearOnde ? null : (onde ?? this.onde),
      como: clearComo ? null : (como ?? this.como),
      quanto: clearQuanto ? null : (quanto ?? this.quanto),
      estimativaEsforco: clearEstimativaEsforco
          ? null
          : (estimativaEsforco ?? this.estimativaEsforco),
      temImpedimento: temImpedimento ?? this.temImpedimento,
      impedimentoTexto: clearImpedimentoTexto
          ? null
          : (impedimentoTexto ?? this.impedimentoTexto),
      status: status ?? this.status,
      dataInicio: dataInicio ?? this.dataInicio,
      dataFim: dataFim ?? this.dataFim,
      responsavelId: clearResponsavel ? null : (responsavelId ?? this.responsavelId),
      responsavelNome: clearResponsavel ? null : (responsavelNome ?? this.responsavelNome),
      dependsOnDemandId:
          clearDependsOnDemand ? null : (dependsOnDemandId ?? this.dependsOnDemandId),
      incluidoAltaGestao: incluidoAltaGestao ?? this.incluidoAltaGestao,
      checklistItems: checklistItems ?? this.checklistItems,
      arquivadoAt:
          clearArquivadoAt ? null : (arquivadoAt ?? this.arquivadoAt),
    );
  }
}

/// Movimentação persistida no Kanban (histórico).
class TaskKanbanMovimentacaoModel {
  TaskKanbanMovimentacaoModel({
    required this.id,
    required this.projectId,
    required this.taskId,
    required this.usuarioId,
    required this.usuarioNome,
    this.usuarioMatricula,
    required this.statusDe,
    required this.statusPara,
    this.observacao,
    required this.createdAt,
  });

  final String id;
  final String projectId;
  final String taskId;
  final String usuarioId;
  final String usuarioNome;
  /// Matrícula institucional do autor (quando disponível em `usuarios`).
  final String? usuarioMatricula;
  final TaskStatusProjeto statusDe;
  final TaskStatusProjeto statusPara;
  final String? observacao;
  final DateTime createdAt;
}

/// Entrada de auditoria do plano (arquivar / excluir / checklist).
class ProjectPlanoAuditEntryModel {
  ProjectPlanoAuditEntryModel({
    required this.id,
    required this.projectId,
    required this.actorId,
    required this.actorNome,
    required this.acao,
    required this.entidadeTipo,
    required this.entidadeId,
    this.detalhe,
    required this.createdAt,
  });

  final String id;
  final String projectId;
  final String actorId;
  final String actorNome;
  final String acao;
  final String entidadeTipo;
  final String entidadeId;
  final Map<String, dynamic>? detalhe;
  final DateTime createdAt;
}

double? _doubleFromJson(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

/// Árvore em memória para a UI.
class ProjectAreaTree {
  ProjectAreaTree({
    required this.area,
    required this.demands,
  });

  final ProjectAreaModel area;
  final List<ProjectDemandTree> demands;
}

class ProjectDemandTree {
  ProjectDemandTree({
    required this.demand,
    required this.tasks,
  });

  final ProjectDemandModel demand;
  final List<TaskProjetoModel> tasks;
}

class ProjectTree {
  ProjectTree({
    required this.project,
    required this.areas,
    this.riscosMatriz = const [],
  });

  final ProjectModel project;
  final List<ProjectAreaTree> areas;
  final List<ProjectRiscoMatrizModel> riscosMatriz;

  /// Tarefas ativas (não arquivadas) no plano.
  int get totalTarefas {
    var n = 0;
    for (final a in areas) {
      if (a.area.arquivadoAt != null) continue;
      for (final d in a.demands) {
        if (d.demand.arquivadoAt != null) continue;
        for (final t in d.tasks) {
          if (t.arquivadoAt != null) continue;
          n++;
        }
      }
    }
    return n;
  }

  int get tarefasConcluidas {
    var n = 0;
    for (final a in areas) {
      if (a.area.arquivadoAt != null) continue;
      for (final d in a.demands) {
        if (d.demand.arquivadoAt != null) continue;
        for (final t in d.tasks) {
          if (t.arquivadoAt != null) continue;
          if (t.status == TaskStatusProjeto.concluida) n++;
        }
      }
    }
    return n;
  }

  /// Soma dos valores 5W2H "Quanto?" (R$) de todas as tarefas ativas do plano.
  double get somaQuanto5w2h {
    var s = 0.0;
    for (final a in areas) {
      if (a.area.arquivadoAt != null) continue;
      for (final d in a.demands) {
        if (d.demand.arquivadoAt != null) continue;
        for (final t in d.tasks) {
          if (t.arquivadoAt != null) continue;
          final v = t.quanto;
          if (v != null) s += v;
        }
      }
    }
    return s;
  }
}

/// Tarefa com contexto para "Meu trabalho".
class TarefaComContexto {
  TarefaComContexto({
    required this.projectId,
    required this.projectNome,
    required this.areaNome,
    required this.demandNome,
    required this.task,
  });

  final String projectId;
  final String projectNome;
  final String areaNome;
  final String demandNome;
  final TaskProjetoModel task;
}

/// Comentário persistido na aba Comentários do workspace (Supabase: `project_comments`).
class ProjectCommentModel {
  ProjectCommentModel({
    required this.id,
    required this.projectId,
    required this.authorId,
    required this.authorNome,
    this.authorMatricula,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String projectId;
  final String authorId;
  final String authorNome;
  final String? authorMatricula;
  final String body;
  final DateTime createdAt;

  factory ProjectCommentModel.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? perfil;
    final a = json['author'];
    final u = json['usuarios'];
    if (a is Map) perfil = Map<String, dynamic>.from(a);
    if (perfil == null && u is Map) perfil = Map<String, dynamic>.from(u);
    var nome = 'Usuário';
    String? mat;
    if (perfil != null) {
      nome = perfil['nome'] as String? ?? nome;
      mat = perfil['matricula'] as String?;
    }
    return ProjectCommentModel(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      authorId: json['author_id'] as String,
      authorNome: nome,
      authorMatricula: mat,
      body: json['body'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
