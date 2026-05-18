import 'liminar_atendimento_item.dart';
import 'paciente_classificacao_etaria_vinculo_liminar.dart';
import 'liminar_chat_interno.dart';
import 'liminar_faixa_etaria.dart';
import 'liminar_fluxo_pasta.dart';
import 'liminar_subpastas.dart';

// Entidades do módulo SisLiminar — acompanhamento de liminares judiciais.

/// Status exibido e persistido (valores estáveis para API futura).
enum StatusLiminar {
  aCumprir('A_CUMPRIR', 'A cumprir'),
  emCumprimento('EM_CUMPRIMENTO', 'Em cumprimento'),
  emCumprimentoParcial('EM_CUMPRIMENTO_PARCIAL', 'Em cumprimento parcial'),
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
  /// Referência de prazo; no `prazoFinal` contam-se **dias corridos** (combinado com a DP estadual).
  final int diasUteisPadrao;

  static PrioridadeLiminar fromDb(String? v) {
    if (v == null) return PrioridadeLiminar.eletivo;
    final u = v.toUpperCase();
    if (u.contains('EMERG')) return PrioridadeLiminar.emergencia;
    if (u.contains('URGEN')) return PrioridadeLiminar.urgencia;
    return PrioridadeLiminar.eletivo;
  }
}

/// Escala operacional **DP estadual** (distinta da prioridade clínica SUS no cadastro).
enum PrioridadeDpEstadual {
  p0(
    'P0',
    'P0 — Imediata',
    'Risco de vida ou ordem judicial ultra urgente. Na DP estadual o prazo mínimo de referência é 24 h desde o '
    'recebimento — na prática há decisões em 2 h, 6 h ou 12 h; escolha a faixa abaixo quando aplicável.',
  ),
  p1(
    'P1',
    'P1 — Alta',
    'Prazo operacional típico de 48 a 72 horas. Acompanhamento próximo e escalonamento prioritário.',
  ),
  p2(
    'P2',
    'P2 — Média',
    'Até 7 dias na escala estadual. Casos sem risco imediato e sem prazo judicial ultra curto.',
  ),
  p3(
    'P3',
    'P3 — Baixa',
    'Demais situações: tramitação regular, sem urgência operacional específica na DP.',
  );

  const PrioridadeDpEstadual(this.dbValue, this.tituloLinha, this.descricaoDetalhada);
  final String dbValue;
  /// Uma linha para chips / segmentos.
  final String tituloLinha;
  final String descricaoDetalhada;

  static PrioridadeDpEstadual fromDb(String? v) {
    if (v == null || v.isEmpty) return PrioridadeDpEstadual.p3;
    final u = v.toUpperCase().trim();
    if (u.startsWith('P0')) return PrioridadeDpEstadual.p0;
    if (u.startsWith('P1')) return PrioridadeDpEstadual.p1;
    if (u.startsWith('P2')) return PrioridadeDpEstadual.p2;
    if (u.startsWith('P3')) return PrioridadeDpEstadual.p3;
    return PrioridadeDpEstadual.p3;
  }

  /// Referência de prazo estadual (P0 mais curto, P3 alinhado à tramitação regular).
  /// No cálculo do [Liminar.prazoFinal], somam-se **dias corridos**; combina com a prioridade clínica — prevalece o **menor** prazo.
  int get diasUteisPadraoOperacional {
    switch (this) {
      case PrioridadeDpEstadual.p0:
        return 1;
      case PrioridadeDpEstadual.p1:
        return 3;
      case PrioridadeDpEstadual.p2:
        return 7;
      case PrioridadeDpEstadual.p3:
        return 10;
    }
  }
}

/// Natureza do processo (cadastro liminar).
enum NaturezaLiminar {
  judicial('JUDICIAL', 'Judicial'),
  extrajudicial('EXTRAJUDICIAL', 'Extrajudicial');

  const NaturezaLiminar(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static NaturezaLiminar fromDb(String? v) {
    if (v == null || v.isEmpty) return NaturezaLiminar.judicial;
    final u = v.toUpperCase().trim();
    if (u.contains('EXTRA')) return NaturezaLiminar.extrajudicial;
    return NaturezaLiminar.judicial;
  }
}

/// Judicialização completa (liminar) vs cadastro sobrestado até existir decisão com prazo e prioridades obrigatórias.
enum CategoriaRegistroLiminar {
  liminar('LIMINAR', 'Liminar'),
  preliminar('PRELIMINAR', 'Sobrestado (Preliminar)');

  const CategoriaRegistroLiminar(this.dbValue, this.labelPtUi);
  final String dbValue;
  final String labelPtUi;

  static CategoriaRegistroLiminar fromDb(String? v) {
    if (v == null || v.isEmpty) return CategoriaRegistroLiminar.liminar;
    final u = v.toUpperCase().trim();
    if (u == 'PRELIMINAR') return CategoriaRegistroLiminar.preliminar;
    return CategoriaRegistroLiminar.liminar;
  }
}

/// Fase administrativa / processual (distinta do [StatusLiminar] operacional).
enum ClassificacaoStatusProcesso {
  sobrestado('SOBRESTADO', 'Sobrestado'),
  analisado('ANALISADO', 'Analisado'),
  bloqueio('BLOQUEIO', 'Bloqueio'),
  aguardandoInformacoes('AGUARDANDO_INFORMACOES', 'Aguardando informações'),
  arquivado('ARQUIVADO', 'Arquivado'),
  aguardandoDecisao('AGUARDANDO_DECISAO', 'Aguardando decisão'),
  atendimentoInicialPrestado(
    'ATENDIMENTO_INICIAL_PRESTADO',
    'Atendimento inicial prestado',
  );

  const ClassificacaoStatusProcesso(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static ClassificacaoStatusProcesso? fromDb(String? v) {
    if (v == null || v.isEmpty) return null;
    final u = v.toUpperCase().replaceAll(' ', '_');
    for (final e in ClassificacaoStatusProcesso.values) {
      if (e.dbValue == v || e.dbValue == u) return e;
    }
    return null;
  }
}

/// Natureza do caso / regime (complemento obrigatório na UI quando preenchida).
enum ClassificacaoSituacaoTipo {
  convenio('CONVENIO', 'Convênio'),
  sus('SUS', 'SUS'),
  depositoJudicial('DEPOSITO_JUDICIAL', 'Depósito judicial'),
  obito('OBITO', 'Óbito'),
  termo('TERMO', 'Termo'),
  privado('PRIVADO', 'Privado'),
  desistencia('DESISTENCIA', 'Desistência'),
  cejusc('CEJUSC', 'CEJUSC');

  const ClassificacaoSituacaoTipo(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static ClassificacaoSituacaoTipo? fromDb(String? v) {
    if (v == null || v.isEmpty) return null;
    final u = v.toUpperCase().replaceAll(' ', '_');
    for (final e in ClassificacaoSituacaoTipo.values) {
      if (e.dbValue == v || e.dbValue == u) return e;
    }
    return null;
  }
}

/// Situação geral de cumprimento (campo próprio; distinto de [StatusLiminar]).
enum SituacaoGeralLiminar {
  naoCumprido('NAO_CUMPRIDO', 'Não Cumprido'),
  emCumprimento('EM_CUMPRIMENTO', 'Em Cumprimento'),
  cumprido('CUMPRIDO', 'Cumprido');

  const SituacaoGeralLiminar(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static SituacaoGeralLiminar fromDb(String? v) {
    if (v == null || v.isEmpty) return SituacaoGeralLiminar.naoCumprido;
    final u = v.toUpperCase().replaceAll(' ', '_');
    for (final e in SituacaoGeralLiminar.values) {
      if (e.dbValue == v || e.dbValue == u) return e;
    }
    return SituacaoGeralLiminar.naoCumprido;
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

/// Correção de um campo do detalhe do histórico (texto original permanece em [HistoricoDetalheItem.valor]).
class HistoricoDetalheRetificacao {
  const HistoricoDetalheRetificacao({
    required this.quando,
    required this.usuario,
    this.usuarioMatricula,
    required this.valor,
  });

  final DateTime quando;
  final String usuario;
  final String? usuarioMatricula;
  final String valor;
}

/// Linha estruturada exibida no histórico (rótulo + valor preenchido).
class HistoricoDetalheItem {
  const HistoricoDetalheItem({
    required this.rotulo,
    required this.valor,
    this.retificacoes = const [],
  });

  final String rotulo;
  final String valor;
  final List<HistoricoDetalheRetificacao> retificacoes;
}

class HistoricoAlteracaoLiminar {
  HistoricoAlteracaoLiminar({
    required this.id,
    required this.quando,
    required this.usuario,
    this.usuarioMatricula,
    this.usuarioId,
    required this.campo,
    required this.valorAnterior,
    required this.valorNovo,
    this.detalhes = const [],
  });

  final String id;
  final DateTime quando;
  final String usuario;
  /// Matrícula do operador no evento (persistida em JSON quando informada).
  final String? usuarioMatricula;
  /// UUID em `usuarios.id` (retificação e auditoria; entradas antigas podem vir nulas).
  final String? usuarioId;
  final String campo;
  final String valorAnterior;
  final String valorNovo;
  /// Campos preenchidos associados ao evento (retrocompatível: entradas antigas vêm vazias).
  final List<HistoricoDetalheItem> detalhes;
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
    /// UUID em `usuarios.id`. `null` = alerta geral (legado / fallback sem destinatários cadastrados).
    this.destinatarioUsuarioId,
  });

  final String id;
  final String tipoBadge;
  final String titulo;
  final String mensagem;
  final DateTime criadoEm;
  bool lido;
  final String? liminarId;
  final String? destinatarioUsuarioId;
}

/// Entidade principal.
class Liminar {
  Liminar({
    required this.id,
    required this.processoSigadoc,
    this.processoApenso,
    this.processoInicial,
    this.valorCausa,
    required this.nomePaciente,
    this.cpfCns,
    this.sexoPaciente,
    this.pacienteId,
    this.representante,
    this.componente,
    required this.especialidade,
    required this.procedimento,
    required this.prioridade,
    this.prioridadeDpEstadual = PrioridadeDpEstadual.p3,
    /// Só faz sentido com [prioridadeDpEstadual] P0 — horas desde [dataRecebimento] (2 / 6 / 12 / 24).
    this.prioridadeDpP0Horas,
    this.faixaEtaria,
    required this.processoJudicial,
    this.numeroOficio,
    required this.natureza,
    this.patrono,
    required this.vara,
    required this.comarca,
    required this.assessorJuridicoId,
    required this.assessorJuridicoNome,
    this.tecnicoResponsavelId,
    this.tecnicoResponsavelNome,
    this.setorCompetente,
    this.setorCompetenteId,
    this.classificacaoStatus,
    this.classificacaoSituacao,
    this.classificacaoSituacaoComplemento,
    this.enviadaAssessorEm,
    this.setorRecebeuEncaminhamentoEm,
    required this.dataRecebimento,
    required this.meioRecebimento,
    this.situacaoGeral = SituacaoGeralLiminar.naoCumprido,
    this.registradoEm,
    this.registranteNome,
    this.registranteMatricula,
    /// `public.liminares.created_by` — usuário que realizou o cadastro (RLS de exclusão em extrajudiciais).
    this.cadastranteUsuarioId,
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
    this.categoriaRegistro = CategoriaRegistroLiminar.liminar,
    this.pacientesTodosIdsOrdenados = const [],
    this.pacientesClassEtariaPorPacienteId = const {},
    this.dataProtocoloCumprimento,
    this.tipoCumprimento,
    this.numeroProtocolo,
    this.observacoesCumprimento,
    this.dataManifestacaoAutos,
    this.protocoloRegistro,
    this.urgencia = false,
    this.ligadaSecretarioSaudeMt = false,
    List<LiminarAtendimentoItem>? atendimentoItens,
    List<AnexoLiminar>? anexos,
    List<HistoricoAlteracaoLiminar>? historico,
    List<LiminarTrilhaPasta>? fluxoPastas,
    List<LiminarMensagemChatInterno>? chatInterno,
  })  : atendimentoItens = atendimentoItens ?? [],
        anexos = anexos ?? [],
        historico = historico ?? [],
        fluxoPastas = fluxoPastas ?? [],
        chatInterno = chatInterno ?? [];

  final String id;
  final String processoSigadoc;
  final String? processoApenso;
  final String? processoInicial;
  final double? valorCausa;

  final String nomePaciente;
  final String? cpfCns;
  /// `M` masculino, `F` feminino (SisLiminar).
  final String? sexoPaciente;
  final String? pacienteId;
  final String? representante;

  final String? componente;
  final String especialidade;
  final String procedimento;
  final PrioridadeLiminar prioridade;
  final PrioridadeDpEstadual prioridadeDpEstadual;
  /// Com [prioridadeDpEstadual] P0 — prazo em horas desde data/hora de recebimento (persistido na API).
  final int? prioridadeDpP0Horas;
  final String? faixaEtaria;

  final String processoJudicial;
  /// Padrão: OFÍCIO Nº sequencial/ano/siglas (ex.: OFÍCIO Nº 15/2026/DGP/SETOR).
  final String? numeroOficio;
  final String natureza;
  final String? patrono;
  final String vara;
  final String comarca;

  final String assessorJuridicoId;
  final String assessorJuridicoNome;
  final String? tecnicoResponsavelId;
  final String? tecnicoResponsavelNome;
  final String? setorCompetente;
  final String? setorCompetenteId;
  ClassificacaoStatusProcesso? classificacaoStatus;
  ClassificacaoSituacaoTipo? classificacaoSituacao;
  String? classificacaoSituacaoComplemento;
  DateTime? enviadaAssessorEm;
  DateTime? setorRecebeuEncaminhamentoEm;

  final DateTime dataRecebimento;
  final String meioRecebimento;
  /// Situação geral agregada (`situacao_geral`), derivada das pastas ou informada pelos setores.
  SituacaoGeralLiminar situacaoGeral;
  /// Momento em que o cadastro foi confirmado (persistido em `registrado_em`).
  final DateTime? registradoEm;
  final String? registranteNome;
  final String? registranteMatricula;
  final String? cadastranteUsuarioId;
  DateTime? dataRecebimentoAssessor;
  final DateTime? prazoFinal;

  String? documentoElaborado;
  DateTime? dataEncaminhamentoSetor;
  int? prazoDadoSetorDias;
  DateTime? dataRetornoSetor;
  String? manifestacaoSetor;

  StatusLiminar status;
  String andamento;
  String situacaoAtual;

  /// Judicialização: [liminar] (padrão) ou [preliminar] (sobrestado; dados operacionais mínimos).
  final CategoriaRegistroLiminar categoriaRegistro;

  /// Outros vínculos além da coluna espelho [pacienteId], na ordem gravada (`liminar_pacientes_lnk`).
  final List<String> pacientesTodosIdsOrdenados;

  /// Classificação adulto/criança por paciente nesta liminar (`liminar_pacientes_lnk.classificacao_etaria`).
  final Map<String, PacienteClassificacaoEtariaVinculoLiminar>
      pacientesClassEtariaPorPacienteId;

  DateTime? dataProtocoloCumprimento;
  String? tipoCumprimento;
  String? numeroProtocolo;
  String? observacoesCumprimento;
  DateTime? dataManifestacaoAutos;
  /// Protocolo gerado no cadastro (distinto do protocolo de cumprimento).
  final String? protocoloRegistro;

  /// Destaque visual de urgência (além da prioridade).
  final bool urgencia;

  /// Prioridade institucional máxima: liminar diretamente ligada ao Secretário de Saúde de MT.
  final bool ligadaSecretarioSaudeMt;

  /// Itens em `atendimento_itens_json` (SIGTAP, consultas, cirurgias, fora SIGTAP).
  final List<LiminarAtendimentoItem> atendimentoItens;

  final List<AnexoLiminar> anexos;
  final List<HistoricoAlteracaoLiminar> historico;

  /// Trilha por pasta de assessoramento (alerta → assessor → setor → manifestação → retorno).
  final List<LiminarTrilhaPasta> fluxoPastas;

  /// Mensagens do chat interno (setor / assessor da pasta), persistidas na liminar.
  final List<LiminarMensagemChatInterno> chatInterno;

  /// Com pastas citadas, só é considerada cumprida quando **todas** tiverem
  /// [LiminarTrilhaPasta.situacaoCumprimento] == cumprido. Sem pastas, mantém
  /// o fecho pelo protocolo / status gravado.
  bool get isCumprida {
    if (fluxoPastas.isNotEmpty) {
      return fluxoPastas.every(
        (t) => t.situacaoCumprimento == SituacaoGeralLiminar.cumprido,
      );
    }
    return status == StatusLiminar.cumprida || dataProtocoloCumprimento != null;
  }

  /// Pelo menos uma pasta cumprida e outra ainda não (várias pastas citadas).
  bool get isPreliminar => categoriaRegistro == CategoriaRegistroLiminar.preliminar;

  /// Lista de IDs de todos os pacientes (sem duplicar o principal); vazio ⇒ só há [pacienteId] legado.
  List<String> get pacientesIdsEfetivos {
    final p = pacienteId?.trim();
    if (pacientesTodosIdsOrdenados.isEmpty) {
      return p != null && p.isNotEmpty ? [p] : [];
    }
    return pacientesTodosIdsOrdenados;
  }

  /// Nomes para listagens e cartões — combina [nomePaciente] com [pacientesIdsEfetivos] para não exibir
  /// mais pacientes do que os ainda vinculados quando `nome_paciente` ficou desatualizado.
  String get nomePacientesParaListagens {
    final ids = pacientesIdsEfetivos;
    final raw = nomePaciente.trim();
    if (raw.isEmpty || ids.isEmpty) return raw;
    final parts = raw
        .split(RegExp(r'\s·\s'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length <= ids.length) return raw;
    return parts.take(ids.length).join(' · ');
  }

  /// IDs mostrados nos cartões do topo — alinhados ao número de nomes no espelho quando há divergência.
  List<String> get pacientesIdsCoerentesComEspelhoNomes {
    final ids = pacientesIdsEfetivos;
    final raw = nomePaciente.trim();
    if (raw.isEmpty || ids.isEmpty) return ids;
    final parts = raw
        .split(RegExp(r'\s·\s'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return ids;
    final n =
        ids.length < parts.length ? ids.length : parts.length;
    return ids.take(n).toList();
  }

  bool get cumprimentoParcial {
    if (fluxoPastas.length < 2) return false;
    final ok = fluxoPastas.where((t) => t.situacaoCumprimento == SituacaoGeralLiminar.cumprido).length;
    return ok > 0 && ok < fluxoPastas.length;
  }

  /// Pastas ainda sem cumprimento protocolado (título de exibição por pasta).
  List<String> titulosPastasPendentesCumprimento(List<LiminarSetor> setores) {
    return [
      for (final t in fluxoPastas)
        if (t.situacaoCumprimento != SituacaoGeralLiminar.cumprido)
          t.pasta.tituloParaExibicao(setores),
    ];
  }
}

class RegistroCumprimentoDto {
  RegistroCumprimentoDto({
    required this.liminarId,
    required this.dataCumprimento,
    required this.tipoCumprimento,
    required this.setorResponsavel,
    required this.numeroProtocolo,
    this.observacoes,
    /// Com pastas citadas, o cumprimento deve ser registrado **por pasta** (1–5).
    this.pastaNumero,
    this.pastaTitulo,
    this.usuarioRegistroNome,
  });

  final String liminarId;
  final DateTime dataCumprimento;
  final String tipoCumprimento;
  final String setorResponsavel;
  final String numeroProtocolo;
  final String? observacoes;
  final int? pastaNumero;
  final String? pastaTitulo;
  final String? usuarioRegistroNome;
}

/// Representante cadastrado no SisLiminar (`public.liminar_representantes`).
class LiminarRepresentante {
  const LiminarRepresentante({
    required this.id,
    required this.nome,
  });

  final String id;
  final String nome;
}

/// Setor competente cadastrável (`public.liminar_setores`).
class LiminarSetor {
  const LiminarSetor({
    required this.id,
    required this.sigla,
    required this.descricao,
    required this.competencias,
    this.categoria,
    this.ativo = true,
    this.sortOrder = 0,
    /// Pasta de assessoramento (1–5): este registro é o setor de referência da pasta (SAF, ATCRUE, etc.).
    this.assessoramentoPasta,
    /// Assessores da pasta (UUID `usuarios.id`); módulo jurídico na UI.
    this.assessoresPastaUsuarioIds = const [],
    /// Responsáveis do setor nesta pasta (UUID `usuarios.id`); módulo jurídico na UI.
    this.responsaveisSetorUsuarioIds = const [],
    /// Opcional: nota ou contato além do cadastro em `usuarios`.
    this.assessorPastaContatoNome,
    this.assessorPastaContatoEmail,
    /// Árvore em dois níveis (categoria → folhas) para direcionar assessores por subpasta.
    this.subpastasAssessoramento = const [],
    /// Árvore em dois níveis para direcionar responsáveis do setor por subpasta.
    this.subpastasSetor = const [],
  });

  final String id;
  final String sigla;
  final String descricao;
  final String competencias;
  final String? categoria;
  final bool ativo;
  final int sortOrder;
  final int? assessoramentoPasta;
  final List<String> assessoresPastaUsuarioIds;
  final List<String> responsaveisSetorUsuarioIds;
  final String? assessorPastaContatoNome;
  final String? assessorPastaContatoEmail;
  final List<LiminarSubpastaNivel1> subpastasAssessoramento;
  final List<LiminarSubpastaNivel1> subpastasSetor;

  LiminarSubpastaFolha? folhaAssessoramentoPorId(String rawId) {
    final id = rawId.trim();
    if (id.isEmpty) return null;
    for (final n1 in subpastasAssessoramento) {
      for (final f in n1.filhos) {
        if (f.id.trim() == id) return f;
      }
    }
    return null;
  }

  LiminarSubpastaFolha? folhaSetorPorId(String rawId) {
    final id = rawId.trim();
    if (id.isEmpty) return null;
    for (final n1 in subpastasSetor) {
      for (final f in n1.filhos) {
        if (f.id.trim() == id) return f;
      }
    }
    return null;
  }

  LiminarSetor copyWith({
    String? id,
    String? sigla,
    String? descricao,
    String? competencias,
    String? categoria,
    bool? ativo,
    int? sortOrder,
    int? assessoramentoPasta,
    List<String>? assessoresPastaUsuarioIds,
    List<String>? responsaveisSetorUsuarioIds,
    String? assessorPastaContatoNome,
    String? assessorPastaContatoEmail,
    List<LiminarSubpastaNivel1>? subpastasAssessoramento,
    List<LiminarSubpastaNivel1>? subpastasSetor,
  }) {
    return LiminarSetor(
      id: id ?? this.id,
      sigla: sigla ?? this.sigla,
      descricao: descricao ?? this.descricao,
      competencias: competencias ?? this.competencias,
      categoria: categoria ?? this.categoria,
      ativo: ativo ?? this.ativo,
      sortOrder: sortOrder ?? this.sortOrder,
      assessoramentoPasta: assessoramentoPasta ?? this.assessoramentoPasta,
      assessoresPastaUsuarioIds:
          assessoresPastaUsuarioIds ?? this.assessoresPastaUsuarioIds,
      responsaveisSetorUsuarioIds:
          responsaveisSetorUsuarioIds ?? this.responsaveisSetorUsuarioIds,
      assessorPastaContatoNome:
          assessorPastaContatoNome ?? this.assessorPastaContatoNome,
      assessorPastaContatoEmail:
          assessorPastaContatoEmail ?? this.assessorPastaContatoEmail,
      subpastasAssessoramento:
          subpastasAssessoramento ?? this.subpastasAssessoramento,
      subpastasSetor: subpastasSetor ?? this.subpastasSetor,
    );
  }
}

/// Ordem usada em [LiminaresRepository.listarPacientesLiminar].
enum LiminarPacientesListagemOrdem {
  nomeAZ,
  nomeZA,
  atualizacaoRecente,
}

/// Ordena [lista] no lugar, conforme [ordem] (útil após busca textual).
void ordenarLiminarPacientesInPlace(
  List<LiminarPaciente> lista,
  LiminarPacientesListagemOrdem ordem,
) {
  int cmpNome(LiminarPaciente a, LiminarPaciente b) =>
      a.nomeCompleto.toLowerCase().compareTo(b.nomeCompleto.toLowerCase());
  switch (ordem) {
    case LiminarPacientesListagemOrdem.nomeAZ:
      lista.sort(cmpNome);
      break;
    case LiminarPacientesListagemOrdem.nomeZA:
      lista.sort((a, b) => cmpNome(b, a));
      break;
    case LiminarPacientesListagemOrdem.atualizacaoRecente:
      lista.sort((a, b) {
        final ta = a.atualizadoEm ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
        final tb = b.atualizadoEm ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
        final c = tb.compareTo(ta);
        if (c != 0) return c;
        return cmpNome(a, b);
      });
      break;
  }
}

/// Paciente cadastrado no SisLiminar (`public.liminar_pacientes`).
class LiminarPaciente {
  const LiminarPaciente({
    required this.id,
    required this.nomeCompleto,
    this.cpfDigitos,
    this.cnsDigitos,
    this.cpfCns,
    required this.sexo,
    this.dataNascimento,
    this.faixaEtariaCadastroSemDn,
    this.atualizadoEm,
  });

  final String id;
  final String nomeCompleto;
  /// 11 dígitos, sem máscara.
  final String? cpfDigitos;
  /// 15 dígitos (Cartão SUS), sem máscara.
  final String? cnsDigitos;
  /// Texto combinado persistido para listagens (legado ou gerado).
  final String? cpfCns;
  /// `M` ou `F`.
  final String sexo;
  /// Quando informada, a faixa etária em novas liminares é calculada pela idade na data de recebimento.
  final DateTime? dataNascimento;
  /// Usada só se [dataNascimento] for nula: valor escolhido no cadastro e reaproveitado nas próximas liminares.
  final FaixaEtariaLiminar? faixaEtariaCadastroSemDn;
  /// Atualização no banco (`updated_at`); usado para ordenação «mais recentes» após busca.
  final DateTime? atualizadoEm;

  LiminarPaciente copyWith({
    String? id,
    String? nomeCompleto,
    String? cpfDigitos,
    String? cnsDigitos,
    String? cpfCns,
    String? sexo,
    DateTime? dataNascimento,
    FaixaEtariaLiminar? faixaEtariaCadastroSemDn,
    DateTime? atualizadoEm,
    bool limparDataNascimento = false,
    bool limparFaixaCadastroSemDn = false,
    bool limparAtualizadoEm = false,
  }) {
    return LiminarPaciente(
      id: id ?? this.id,
      nomeCompleto: nomeCompleto ?? this.nomeCompleto,
      cpfDigitos: cpfDigitos ?? this.cpfDigitos,
      cnsDigitos: cnsDigitos ?? this.cnsDigitos,
      cpfCns: cpfCns ?? this.cpfCns,
      sexo: sexo ?? this.sexo,
      dataNascimento: limparDataNascimento ? null : (dataNascimento ?? this.dataNascimento),
      faixaEtariaCadastroSemDn: limparFaixaCadastroSemDn
          ? null
          : (faixaEtariaCadastroSemDn ?? this.faixaEtariaCadastroSemDn),
      atualizadoEm: limparAtualizadoEm ? null : (atualizadoEm ?? this.atualizadoEm),
    );
  }
}

/// CPF ou CNS já vinculado a outro paciente.
class LiminarPacienteDuplicadoException implements Exception {
  LiminarPacienteDuplicadoException(this.existente, {this.campo});

  final LiminarPaciente existente;
  /// Ex.: `CPF` ou `CNS`.
  final String? campo;

  @override
  String toString() => campo != null
      ? 'Já existe paciente cadastrado com este $campo.'
      : 'Já existe paciente cadastrado com este documento.';
}

/// Dados para nova liminar (persistência em `public.liminares`).
class LiminarCadastroDto {
  LiminarCadastroDto({
    required this.processoSigadoc,
    required List<String> pacientesTodosIdsOrdenados,
    this.categoriaRegistro = CategoriaRegistroLiminar.liminar,
    this.representante,
    this.componente,
    required this.atendimentoItens,
    required this.prioridade,
    this.prioridadeDpEstadual = PrioridadeDpEstadual.p3,
    /// Com DP P0: 2, 6, 12 ou 24 horas desde [dataRecebimento]. Ignorado quando não é P0.
    this.prioridadeDpP0Horas,
    required this.faixaEtaria,
    required this.processoJudicial,
    required this.numeroOficio,
    required this.natureza,
    this.patrono,
    required this.vara,
    required this.comarca,
    this.assessorJuridicoId,
    required this.assessorJuridicoNome,
    required this.dataRecebimento,
    required this.meioRecebimento,
    this.situacaoGeral = SituacaoGeralLiminar.naoCumprido,
    required this.registradoEm,
    required this.registranteNome,
    required this.registranteMatricula,
    this.processoApenso,
    this.processoInicial,
    this.valorCausa,
    this.setorCompetente,
    this.setorCompetenteId,
    this.classificacaoSituacao,
    this.classificacaoSituacaoComplemento,
    this.urgencia = false,
    this.ligadaSecretarioSaudeMt = false,
    this.notificarAssessorParaInicioFluxo = false,
    this.assessorPastaDirecionadoUsuarioId = const {},
    this.pastasDefinirAssessorDepois = const {},
    Map<String, PacienteClassificacaoEtariaVinculoLiminar>?
        pacientesClassEtariaPorPacienteId,
  })  : pacientesClassEtariaPorPacienteId =
            pacientesClassEtariaPorPacienteId ?? const {},
        pacientesTodosIdsOrdenados = pacientesTodosIdsOrdenados
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList() {
    if (pacientesTodosIdsOrdenados.isEmpty) {
      throw ArgumentError('Informe ao menos um paciente.');
    }
  }

  final String processoSigadoc;
  /// Pacientes ordenados para `liminar_pacientes_lnk`; o primeiro deve coincidir com [pacienteId].
  final List<String> pacientesTodosIdsOrdenados;

  /// Alias do primeiro vínculo (coluna espelho `paciente_id` na tabela principal).
  String get pacienteId => pacientesTodosIdsOrdenados.first;

  final CategoriaRegistroLiminar categoriaRegistro;
  final String? representante;
  final String? componente;
  final List<LiminarAtendimentoItem> atendimentoItens;
  final PrioridadeLiminar prioridade;
  final PrioridadeDpEstadual prioridadeDpEstadual;
  /// Com [prioridadeDpEstadual] P0 (2 / 6 / 12 ou 24 h corridas desde a data e hora de recebimento).
  final int? prioridadeDpP0Horas;
  /// Valor [FaixaEtariaLiminar.dbValue] persistido em `liminares.faixa_etaria`.
  final String faixaEtaria;
  final String processoJudicial;
  final String numeroOficio;
  final NaturezaLiminar natureza;
  final String? patrono;
  final String vara;
  final String comarca;
  final String? assessorJuridicoId;
  final String assessorJuridicoNome;
  final DateTime dataRecebimento;
  final String meioRecebimento;
  final SituacaoGeralLiminar situacaoGeral;
  final DateTime registradoEm;
  final String registranteNome;
  final String registranteMatricula;
  final String? processoApenso;
  final String? processoInicial;
  final double? valorCausa;
  final String? setorCompetente;
  final String? setorCompetenteId;
  final ClassificacaoSituacaoTipo? classificacaoSituacao;
  final String? classificacaoSituacaoComplemento;
  final bool urgencia;
  final bool ligadaSecretarioSaudeMt;
  /// Se true, grava [Liminar.enviadaAssessorEm] e gera alerta ao assessor jurídico.
  final bool notificarAssessorParaInicioFluxo;

  /// Por número da pasta (1–5): UUID do assessor escolhido ao salvar o cadastro.
  /// Persistido em [Liminar.fluxoPastas] / `fluxo_pastas_json`.
  final Map<int, String> assessorPastaDirecionadoUsuarioId;

  /// Pastas em que o usuário optou por definir o assessor depois (sem UUID nesta etapa).
  final Set<int> pastasDefinirAssessorDepois;

  /// Adulto/criança por `paciente_id` alinhado a [pacientesTodosIdsOrdenados].
  final Map<String, PacienteClassificacaoEtariaVinculoLiminar>
      pacientesClassEtariaPorPacienteId;
}

/// Aplica escolhas de direcionamento do cadastro sobre trilhas já montadas (insert ou merge).
void aplicarDirecionamentoAssessoresPastasCadastro(
  List<LiminarTrilhaPasta> trilhas,
  LiminarCadastroDto dto,
) {
  final ids = dto.assessorPastaDirecionadoUsuarioId;
  final depois = dto.pastasDefinirAssessorDepois;
  if (ids.isEmpty && depois.isEmpty) return;
  for (final t in trilhas) {
    final n = t.pasta.numero;
    if (depois.contains(n)) {
      t.assessorDirecionadoUsuarioId = null;
      t.definirAssessorPastaDepois = true;
    } else if (ids.containsKey(n)) {
      final v = ids[n]!.trim();
      t.assessorDirecionadoUsuarioId = v.isNotEmpty ? v : null;
      t.definirAssessorPastaDepois = false;
    }
  }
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
    this.apenasPrioridadeSecretarioSaude,
    this.processoJudicialTexto,
    this.pacienteTexto,
    this.protocoloRegistroTexto,
    this.processoInicialTexto,
    this.chipPedidoCategoria,
    this.patronoTituloExato,
    this.varaTexto,
    this.pastaAssessoramentoNumero,
    this.pastaBuscaTexto,
    this.itensContemTexto,
    this.assessorNomeContemTexto,
    this.responsavelNomeContemTexto,
    this.nomesUsuariosPorId = const {},
    this.setorCompetente,
    this.buscaTexto,
    this.page = 0,
    this.pageSize = 50,
    this.sortColumn,
    this.sortAsc = true,
    this.setoresTitulosPastas = const [],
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
  /// `true`: só ligadas ao secretário; `false`: só não ligadas; `null`: todas.
  final bool? apenasPrioridadeSecretarioSaude;
  final String? processoJudicialTexto;
  final String? pacienteTexto;
  final String? protocoloRegistroTexto;
  /// Trecho no número do processo **inicial** (CNJ opcional), mesmo critério do processo judicial.
  final String? processoInicialTexto;
  /// Um dos rótulos dos chips «O que se pede» ([LiminarComponenteChipLabels]); igual ao cadastro.
  final String? chipPedidoCategoria;
  /// Título canônico de patrono — mesmo formato das opções do cadastro.
  final String? patronoTituloExato;
  final String? varaTexto;
  /// Pasta citada na liminar (1–5).
  final int? pastaAssessoramentoNumero;
  /// Trecho em sigla, título ou «P1»… das pastas citadas (filtragem cumulativa com [pastaAssessoramentoNumero]).
  final String? pastaBuscaTexto;
  /// Busca só em itens de atendimento ativos, especialidade e procedimento do cadastro.
  final String? itensContemTexto;
  /// Trecho no nome do assessor principal ou dos assessores por pasta (exige [nomesUsuariosPorId] para UUIDs nas trilhas).
  final String? assessorNomeContemTexto;
  /// Trecho no técnico responsável (global) ou nos responsáveis citados nas trilhas.
  final String? responsavelNomeContemTexto;
  /// Nomes por `usuarios.id` (trim) para resolver assessores/responsáveis em [Liminar.fluxoPastas].
  final Map<String, String> nomesUsuariosPorId;
  final String? setorCompetente;
  final String? buscaTexto;
  final int page;
  final int pageSize;
  final String? sortColumn;
  final bool sortAsc;

  /// Setores do cadastro (SisLiminar) para resolver [PastaAssessoramentoRef.tituloParaExibicao] na busca por pasta.
  final List<LiminarSetor> setoresTitulosPastas;
}

class DashboardMetrics {
  DashboardMetrics({
    required this.totalAtivas,
    required this.sobrestadosPreliminar,
    required this.vencendo24h,
    required this.vencendo72h,
    required this.cumpridasSemana,
    required this.emAtraso,
    required this.aguardandoManifestacao,
    required this.valorEmRisco,
    required this.valorCausaCumpridas,
    required this.valorCausaCumpridasNoPrazo,
    required this.valorCausaCumpridasForaPrazo,
    required this.valorCausaPorStatusAberto,
    required this.ativasLigadasSecretarioSaudeMt,
    required this.porStatus,
    required this.porComarca,
    required this.entradasPorDia,
    required this.cumprimentosPorDia,
  });

  final int totalAtivas;
  /// Cadastros só no fluxo Sobrestado (PRELIMINAR).
  final int sobrestadosPreliminar;
  final int vencendo24h;
  final int vencendo72h;
  final int cumpridasSemana;
  /// Contagem alinhada à lista/ficha: [statusParaExibicao] == [StatusLiminar.atrasada] (não só prazo vencido).
  final int emAtraso;
  final int aguardandoManifestacao;
  /// Soma do valor da causa das liminares **ainda não cumpridas** (carteira em litígio).
  final double valorEmRisco;
  /// Soma do valor da causa das liminares já cumpridas (`isCumprida`).
  final double valorCausaCumpridas;
  /// Parcela cumprida **no prazo** (protocolo até o fim do prazo).
  final double valorCausaCumpridasNoPrazo;
  /// Parcela cumprida **fora do prazo**.
  final double valorCausaCumpridasForaPrazo;
  /// Valor da causa em carteira, por situação operacional (só não cumpridas integralmente).
  final Map<StatusLiminar, double> valorCausaPorStatusAberto;
  /// Liminares não cumpridas marcadas como ligação direta ao Secretário de Saúde de MT.
  final int ativasLigadasSecretarioSaudeMt;

  /// status -> quantidade
  final Map<StatusLiminar, int> porStatus;

  /// comarca -> quantidade (top)
  final Map<String, int> porComarca;

  /// últimos 30 dias, chave yyyy-MM-dd
  final Map<String, int> entradasPorDia;
  final Map<String, int> cumprimentosPorDia;

  /// Quantidade de liminares cumpridas no mesmo recorte de [porStatus].
  int get quantidadeLiminaresCumpridas =>
      porStatus[StatusLiminar.cumprida] ?? 0;

  /// Soma do valor da causa de todas as liminares do recorte (quitado + carteira).
  double get valorCausaTotalRecorte => valorEmRisco + valorCausaCumpridas;
}

class PaginatedResult<T> {
  PaginatedResult({required this.items, required this.total, required this.page, required this.pageSize});

  final List<T> items;
  final int total;
  final int page;
  final int pageSize;
}

extension LiminarMutacaoLeve on Liminar {
  Liminar comComarcaVara({required String comarca, required String vara}) {
    return Liminar(
      id: id,
      processoSigadoc: processoSigadoc,
      processoApenso: processoApenso,
      processoInicial: processoInicial,
      valorCausa: valorCausa,
      nomePaciente: nomePaciente,
      cpfCns: cpfCns,
      sexoPaciente: sexoPaciente,
      pacienteId: pacienteId,
      representante: representante,
      componente: componente,
      especialidade: especialidade,
      procedimento: procedimento,
      prioridade: prioridade,
      prioridadeDpEstadual: prioridadeDpEstadual,
      prioridadeDpP0Horas: prioridadeDpP0Horas,
      faixaEtaria: faixaEtaria,
      processoJudicial: processoJudicial,
      numeroOficio: numeroOficio,
      natureza: natureza,
      patrono: patrono,
      vara: vara,
      comarca: comarca,
      assessorJuridicoId: assessorJuridicoId,
      assessorJuridicoNome: assessorJuridicoNome,
      tecnicoResponsavelId: tecnicoResponsavelId,
      tecnicoResponsavelNome: tecnicoResponsavelNome,
      setorCompetente: setorCompetente,
      setorCompetenteId: setorCompetenteId,
      classificacaoStatus: classificacaoStatus,
      classificacaoSituacao: classificacaoSituacao,
      classificacaoSituacaoComplemento: classificacaoSituacaoComplemento,
      enviadaAssessorEm: enviadaAssessorEm,
      setorRecebeuEncaminhamentoEm: setorRecebeuEncaminhamentoEm,
      dataRecebimento: dataRecebimento,
      meioRecebimento: meioRecebimento,
      situacaoGeral: situacaoGeral,
      registradoEm: registradoEm,
      registranteNome: registranteNome,
      registranteMatricula: registranteMatricula,
      cadastranteUsuarioId: cadastranteUsuarioId,
      dataRecebimentoAssessor: dataRecebimentoAssessor,
      prazoFinal: prazoFinal,
      documentoElaborado: documentoElaborado,
      dataEncaminhamentoSetor: dataEncaminhamentoSetor,
      prazoDadoSetorDias: prazoDadoSetorDias,
      dataRetornoSetor: dataRetornoSetor,
      manifestacaoSetor: manifestacaoSetor,
      status: status,
      andamento: andamento,
      situacaoAtual: situacaoAtual,
      categoriaRegistro: categoriaRegistro,
      pacientesTodosIdsOrdenados: List<String>.from(pacientesTodosIdsOrdenados),
      pacientesClassEtariaPorPacienteId:
          Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
              pacientesClassEtariaPorPacienteId),
      dataProtocoloCumprimento: dataProtocoloCumprimento,
      tipoCumprimento: tipoCumprimento,
      numeroProtocolo: numeroProtocolo,
      observacoesCumprimento: observacoesCumprimento,
      dataManifestacaoAutos: dataManifestacaoAutos,
      protocoloRegistro: protocoloRegistro,
      urgencia: urgencia,
      ligadaSecretarioSaudeMt: ligadaSecretarioSaudeMt,
      atendimentoItens: List<LiminarAtendimentoItem>.from(atendimentoItens),
      anexos: List<AnexoLiminar>.from(anexos),
      historico: List<HistoricoAlteracaoLiminar>.from(historico),
      fluxoPastas: List<LiminarTrilhaPasta>.from(fluxoPastas),
      chatInterno: List<LiminarMensagemChatInterno>.from(chatInterno),
    );
  }

  Liminar comAssessorJuridicoEHistorico({
    required String assessorJuridicoId,
    required String assessorJuridicoNome,
    required List<HistoricoAlteracaoLiminar> historico,
  }) {
    return Liminar(
      id: id,
      processoSigadoc: processoSigadoc,
      processoApenso: processoApenso,
      processoInicial: processoInicial,
      valorCausa: valorCausa,
      nomePaciente: nomePaciente,
      cpfCns: cpfCns,
      sexoPaciente: sexoPaciente,
      pacienteId: pacienteId,
      representante: representante,
      componente: componente,
      especialidade: especialidade,
      procedimento: procedimento,
      prioridade: prioridade,
      prioridadeDpEstadual: prioridadeDpEstadual,
      prioridadeDpP0Horas: prioridadeDpP0Horas,
      faixaEtaria: faixaEtaria,
      processoJudicial: processoJudicial,
      numeroOficio: numeroOficio,
      natureza: natureza,
      patrono: patrono,
      vara: vara,
      comarca: comarca,
      assessorJuridicoId: assessorJuridicoId,
      assessorJuridicoNome: assessorJuridicoNome,
      tecnicoResponsavelId: tecnicoResponsavelId,
      tecnicoResponsavelNome: tecnicoResponsavelNome,
      setorCompetente: setorCompetente,
      setorCompetenteId: setorCompetenteId,
      classificacaoStatus: classificacaoStatus,
      classificacaoSituacao: classificacaoSituacao,
      classificacaoSituacaoComplemento: classificacaoSituacaoComplemento,
      enviadaAssessorEm: enviadaAssessorEm,
      setorRecebeuEncaminhamentoEm: setorRecebeuEncaminhamentoEm,
      dataRecebimento: dataRecebimento,
      meioRecebimento: meioRecebimento,
      situacaoGeral: situacaoGeral,
      registradoEm: registradoEm,
      registranteNome: registranteNome,
      registranteMatricula: registranteMatricula,
      cadastranteUsuarioId: cadastranteUsuarioId,
      dataRecebimentoAssessor: dataRecebimentoAssessor,
      prazoFinal: prazoFinal,
      documentoElaborado: documentoElaborado,
      dataEncaminhamentoSetor: dataEncaminhamentoSetor,
      prazoDadoSetorDias: prazoDadoSetorDias,
      dataRetornoSetor: dataRetornoSetor,
      manifestacaoSetor: manifestacaoSetor,
      status: status,
      andamento: andamento,
      situacaoAtual: situacaoAtual,
      categoriaRegistro: categoriaRegistro,
      pacientesTodosIdsOrdenados: List<String>.from(pacientesTodosIdsOrdenados),
      pacientesClassEtariaPorPacienteId:
          Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
              pacientesClassEtariaPorPacienteId),
      dataProtocoloCumprimento: dataProtocoloCumprimento,
      tipoCumprimento: tipoCumprimento,
      numeroProtocolo: numeroProtocolo,
      observacoesCumprimento: observacoesCumprimento,
      dataManifestacaoAutos: dataManifestacaoAutos,
      protocoloRegistro: protocoloRegistro,
      urgencia: urgencia,
      ligadaSecretarioSaudeMt: ligadaSecretarioSaudeMt,
      atendimentoItens: List<LiminarAtendimentoItem>.from(atendimentoItens),
      anexos: List<AnexoLiminar>.from(anexos),
      historico: historico,
      fluxoPastas: List<LiminarTrilhaPasta>.from(fluxoPastas),
      chatInterno: List<LiminarMensagemChatInterno>.from(chatInterno),
    );
  }

  Liminar comTecnicoResponsavelSetorEHistorico({
    required String? tecnicoResponsavelId,
    required String? tecnicoResponsavelNome,
    required List<HistoricoAlteracaoLiminar> historico,
  }) {
    return Liminar(
      id: id,
      processoSigadoc: processoSigadoc,
      processoApenso: processoApenso,
      processoInicial: processoInicial,
      valorCausa: valorCausa,
      nomePaciente: nomePaciente,
      cpfCns: cpfCns,
      sexoPaciente: sexoPaciente,
      pacienteId: pacienteId,
      representante: representante,
      componente: componente,
      especialidade: especialidade,
      procedimento: procedimento,
      prioridade: prioridade,
      prioridadeDpEstadual: prioridadeDpEstadual,
      prioridadeDpP0Horas: prioridadeDpP0Horas,
      faixaEtaria: faixaEtaria,
      processoJudicial: processoJudicial,
      numeroOficio: numeroOficio,
      natureza: natureza,
      patrono: patrono,
      vara: vara,
      comarca: comarca,
      assessorJuridicoId: assessorJuridicoId,
      assessorJuridicoNome: assessorJuridicoNome,
      tecnicoResponsavelId: tecnicoResponsavelId,
      tecnicoResponsavelNome: tecnicoResponsavelNome,
      setorCompetente: setorCompetente,
      setorCompetenteId: setorCompetenteId,
      classificacaoStatus: classificacaoStatus,
      classificacaoSituacao: classificacaoSituacao,
      classificacaoSituacaoComplemento: classificacaoSituacaoComplemento,
      enviadaAssessorEm: enviadaAssessorEm,
      setorRecebeuEncaminhamentoEm: setorRecebeuEncaminhamentoEm,
      dataRecebimento: dataRecebimento,
      meioRecebimento: meioRecebimento,
      situacaoGeral: situacaoGeral,
      registradoEm: registradoEm,
      registranteNome: registranteNome,
      registranteMatricula: registranteMatricula,
      cadastranteUsuarioId: cadastranteUsuarioId,
      dataRecebimentoAssessor: dataRecebimentoAssessor,
      prazoFinal: prazoFinal,
      documentoElaborado: documentoElaborado,
      dataEncaminhamentoSetor: dataEncaminhamentoSetor,
      prazoDadoSetorDias: prazoDadoSetorDias,
      dataRetornoSetor: dataRetornoSetor,
      manifestacaoSetor: manifestacaoSetor,
      status: status,
      andamento: andamento,
      situacaoAtual: situacaoAtual,
      categoriaRegistro: categoriaRegistro,
      pacientesTodosIdsOrdenados: List<String>.from(pacientesTodosIdsOrdenados),
      pacientesClassEtariaPorPacienteId:
          Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
              pacientesClassEtariaPorPacienteId),
      dataProtocoloCumprimento: dataProtocoloCumprimento,
      tipoCumprimento: tipoCumprimento,
      numeroProtocolo: numeroProtocolo,
      observacoesCumprimento: observacoesCumprimento,
      dataManifestacaoAutos: dataManifestacaoAutos,
      protocoloRegistro: protocoloRegistro,
      urgencia: urgencia,
      ligadaSecretarioSaudeMt: ligadaSecretarioSaudeMt,
      atendimentoItens: List<LiminarAtendimentoItem>.from(atendimentoItens),
      anexos: List<AnexoLiminar>.from(anexos),
      historico: historico,
      fluxoPastas: List<LiminarTrilhaPasta>.from(fluxoPastas),
      chatInterno: List<LiminarMensagemChatInterno>.from(chatInterno),
    );
  }
}

/// Número e natureza para cartões/listas (judicial × extrajudicial).
extension LiminarNumeroENaturezaUi on Liminar {
  NaturezaLiminar get naturezaEnum => NaturezaLiminar.fromDb(natureza);

  /// Referência principal: CNJ quando judicial; SES-PRO / administrativo quando extrajudicial.
  String get numeroParaCartoesLista {
    final pj = processoJudicial.trim();
    final sig = processoSigadoc.trim();
    if (naturezaEnum == NaturezaLiminar.extrajudicial) {
      if (sig.isNotEmpty) return sig;
      return pj.isNotEmpty ? pj : '—';
    }
    if (pj.isNotEmpty) return pj;
    return sig.isNotEmpty ? sig : '—';
  }
}
