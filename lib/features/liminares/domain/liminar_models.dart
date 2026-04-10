// Entidades do módulo SisLiminar — acompanhamento de liminares judiciais.

/// Status exibido e persistido (valores estáveis para API futura).
enum StatusLiminar {
  aCumprir('A_CUMPRIR', 'A cumprir'),
  emCumprimento('EM_CUMPRIMENTO', 'Em cumprimento'),
  cumprida('CUMPRIDA', 'Cumprida'),
  atrasada('ATRASADA', 'Atrasada'),
  aguardandoManifestacao('AGUARDANDO_MANIFESTACAO', 'Aguard. manifestação');

  const StatusLiminar(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static StatusLiminar fromDb(String? v) {
    if (v == null || v.isEmpty) return StatusLiminar.aCumprir;
    final u = v.toUpperCase().replaceAll(' ', '_');
    for (final e in StatusLiminar.values) {
      if (e.dbValue == v || e.dbValue == u) return e;
    }
    return StatusLiminar.aCumprir;
  }
}

enum PrioridadeLiminar {
  emergencia('EMERGENCIA', 'Emergência', 1),
  urgencia('URGENCIA', 'Urgência', 3),
  eletivo('ELETIVO', 'Eletivo', 10);

  const PrioridadeLiminar(this.dbValue, this.labelPt, this.diasUteisPadrao);
  final String dbValue;
  final String labelPt;
  final int diasUteisPadrao;

  static PrioridadeLiminar fromDb(String? v) {
    if (v == null) return PrioridadeLiminar.eletivo;
    final u = v.toUpperCase();
    if (u.contains('EMERG')) return PrioridadeLiminar.emergencia;
    if (u.contains('URGEN')) return PrioridadeLiminar.urgencia;
    return PrioridadeLiminar.eletivo;
  }
}

enum TipoCumprimento {
  procedimentoRealizado('Procedimento realizado'),
  medicamentoEntregue('Medicamento entregue'),
  insumoFornecido('Insumo fornecido'),
  consultaExameAgendado('Consulta/exame agendado'),
  internacaoRealizada('Internação realizada'),
  outro('Outro');

  const TipoCumprimento(this.labelPt);
  final String labelPt;
}

/// Etapa do fluxo (timeline).
class EtapaFluxoLiminar {
  EtapaFluxoLiminar({
    required this.ordem,
    required this.titulo,
    this.subtitulo,
    this.dataPrevista,
    this.dataRealizada,
    required this.situacao,
  });

  final int ordem;
  final String titulo;
  final String? subtitulo;
  final DateTime? dataPrevista;
  final DateTime? dataRealizada;

  /// concluida | em_andamento | pendente | atrasada
  final String situacao;
}

class AnexoLiminar {
  AnexoLiminar({
    required this.id,
    required this.nome,
    required this.uploadEm,
    required this.uploadPor,
  });

  final String id;
  final String nome;
  final DateTime uploadEm;
  final String uploadPor;
}

class HistoricoAlteracaoLiminar {
  HistoricoAlteracaoLiminar({
    required this.id,
    required this.quando,
    required this.usuario,
    required this.campo,
    required this.valorAnterior,
    required this.valorNovo,
  });

  final String id;
  final DateTime quando;
  final String usuario;
  final String campo;
  final String valorAnterior;
  final String valorNovo;
}

class AlertaLiminar {
  AlertaLiminar({
    required this.id,
    required this.tipoBadge,
    required this.titulo,
    required this.mensagem,
    required this.criadoEm,
    this.lido = false,
    this.liminarId,
  });

  final String id;
  final String tipoBadge;
  final String titulo;
  final String mensagem;
  final DateTime criadoEm;
  bool lido;
  final String? liminarId;
}

/// Entidade principal.
class Liminar {
  Liminar({
    required this.id,
    required this.processoSigadoc,
    this.processoApenso,
    this.valorCausa,
    required this.nomePaciente,
    this.cpfCns,
    this.representante,
    this.componente,
    required this.especialidade,
    required this.procedimento,
    required this.prioridade,
    this.faixaEtaria,
    required this.processoJudicial,
    required this.natureza,
    this.patrono,
    required this.vara,
    required this.comarca,
    required this.assessorJuridicoId,
    required this.assessorJuridicoNome,
    this.tecnicoResponsavelId,
    this.tecnicoResponsavelNome,
    this.setorCompetente,
    required this.dataRecebimento,
    required this.meioRecebimento,
    this.dataRecebimentoAssessor,
    this.prazoFinal,
    this.documentoElaborado,
    this.dataEncaminhamentoSetor,
    this.prazoDadoSetorDias,
    this.dataRetornoSetor,
    this.manifestacaoSetor,
    required this.status,
    required this.andamento,
    required this.situacaoAtual,
    this.dataProtocoloCumprimento,
    this.tipoCumprimento,
    this.numeroProtocolo,
    this.observacoesCumprimento,
    this.dataManifestacaoAutos,
    this.urgencia = false,
    List<AnexoLiminar>? anexos,
    List<HistoricoAlteracaoLiminar>? historico,
  })  : anexos = anexos ?? [],
        historico = historico ?? [];

  final String id;
  final String processoSigadoc;
  final String? processoApenso;
  final double? valorCausa;

  final String nomePaciente;
  final String? cpfCns;
  final String? representante;

  final String? componente;
  final String especialidade;
  final String procedimento;
  final PrioridadeLiminar prioridade;
  final String? faixaEtaria;

  final String processoJudicial;
  final String natureza;
  final String? patrono;
  final String vara;
  final String comarca;

  final String assessorJuridicoId;
  final String assessorJuridicoNome;
  final String? tecnicoResponsavelId;
  final String? tecnicoResponsavelNome;
  final String? setorCompetente;

  final DateTime dataRecebimento;
  final String meioRecebimento;
  final DateTime? dataRecebimentoAssessor;
  final DateTime? prazoFinal;

  final String? documentoElaborado;
  final DateTime? dataEncaminhamentoSetor;
  final int? prazoDadoSetorDias;
  final DateTime? dataRetornoSetor;
  final String? manifestacaoSetor;

  StatusLiminar status;
  String andamento;
  String situacaoAtual;

  DateTime? dataProtocoloCumprimento;
  String? tipoCumprimento;
  String? numeroProtocolo;
  String? observacoesCumprimento;
  DateTime? dataManifestacaoAutos;

  /// Destaque visual de urgência (além da prioridade).
  final bool urgencia;

  final List<AnexoLiminar> anexos;
  final List<HistoricoAlteracaoLiminar> historico;

  bool get isCumprida => status == StatusLiminar.cumprida || dataProtocoloCumprimento != null;
}

class RegistroCumprimentoDto {
  RegistroCumprimentoDto({
    required this.liminarId,
    required this.dataCumprimento,
    required this.tipoCumprimento,
    required this.setorResponsavel,
    required this.numeroProtocolo,
    this.observacoes,
  });

  final String liminarId;
  final DateTime dataCumprimento;
  final String tipoCumprimento;
  final String setorResponsavel;
  final String numeroProtocolo;
  final String? observacoes;
}

/// Dados para nova liminar (persistência em `public.liminares`).
class LiminarCadastroDto {
  LiminarCadastroDto({
    required this.processoSigadoc,
    required this.nomePaciente,
    this.cpfCns,
    this.representante,
    this.componente,
    required this.especialidade,
    required this.procedimento,
    required this.prioridade,
    this.faixaEtaria,
    required this.processoJudicial,
    required this.natureza,
    this.patrono,
    required this.vara,
    required this.comarca,
    this.assessorJuridicoId,
    required this.assessorJuridicoNome,
    required this.dataRecebimento,
    required this.meioRecebimento,
    this.processoApenso,
    this.valorCausa,
    this.setorCompetente,
    this.urgencia = false,
  });

  final String processoSigadoc;
  final String nomePaciente;
  final String? cpfCns;
  final String? representante;
  final String? componente;
  final String especialidade;
  final String procedimento;
  final PrioridadeLiminar prioridade;
  final String? faixaEtaria;
  final String processoJudicial;
  final String natureza;
  final String? patrono;
  final String vara;
  final String comarca;
  final String? assessorJuridicoId;
  final String assessorJuridicoNome;
  final DateTime dataRecebimento;
  final String meioRecebimento;
  final String? processoApenso;
  final double? valorCausa;
  final String? setorCompetente;
  final bool urgencia;
}

class FiltroLiminaresDto {
  FiltroLiminaresDto({
    this.status = const [],
    this.dataRecebimentoInicio,
    this.dataRecebimentoFim,
    this.prazoFinalInicio,
    this.prazoFinalFim,
    this.comarcas = const [],
    this.especialidade,
    this.assessorId,
    this.prioridades = const [],
    this.setorCompetente,
    this.buscaTexto,
    this.page = 0,
    this.pageSize = 50,
    this.sortColumn,
    this.sortAsc = true,
  });

  final List<StatusLiminar> status;
  final DateTime? dataRecebimentoInicio;
  final DateTime? dataRecebimentoFim;
  final DateTime? prazoFinalInicio;
  final DateTime? prazoFinalFim;
  final List<String> comarcas;
  final String? especialidade;
  final String? assessorId;
  final List<PrioridadeLiminar> prioridades;
  final String? setorCompetente;
  final String? buscaTexto;
  final int page;
  final int pageSize;
  final String? sortColumn;
  final bool sortAsc;
}

class DashboardMetrics {
  DashboardMetrics({
    required this.totalAtivas,
    required this.vencendo24h,
    required this.vencendo72h,
    required this.cumpridasSemana,
    required this.emAtraso,
    required this.aguardandoManifestacao,
    required this.valorEmRisco,
    required this.porStatus,
    required this.porComarca,
    required this.entradasPorDia,
    required this.cumprimentosPorDia,
  });

  final int totalAtivas;
  final int vencendo24h;
  final int vencendo72h;
  final int cumpridasSemana;
  final int emAtraso;
  final int aguardandoManifestacao;
  final double valorEmRisco;

  /// status -> quantidade
  final Map<StatusLiminar, int> porStatus;

  /// comarca -> quantidade (top)
  final Map<String, int> porComarca;

  /// últimos 30 dias, chave yyyy-MM-dd
  final Map<String, int> entradasPorDia;
  final Map<String, int> cumprimentosPorDia;
}

class PaginatedResult<T> {
  PaginatedResult({required this.items, required this.total, required this.page, required this.pageSize});

  final List<T> items;
  final int total;
  final int page;
  final int pageSize;
}
