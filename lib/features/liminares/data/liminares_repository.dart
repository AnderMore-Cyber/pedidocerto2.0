import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_fluxo_dtos.dart';
import '../domain/liminar_insumo_padronizacao.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_subpastas.dart';
import '../domain/liminar_pacientes_kpi.dart';
import '../domain/sis_liminar_perfil_operador.dart';

/// Fonte de dados do SisLiminar (mock em memória ou Supabase).
abstract class LiminaresRepository {
  void Function()? get onChanged;

  /// Quando `true`, a lista vem do mock local (fallback), não do Supabase — típico de ~18 registros de demonstração.
  bool get usaDadosDemonstracaoLocal;

  Future<void> init();

  /// Envia operações enfileiradas offline e tenta recarregar do Supabase (web / IndexedDB).
  Future<void> syncPendingOfflineOperations();

  List<Liminar> get all;

  List<AlertaLiminar> get alertas;

  int get alertasNaoLidos;

  /// Alertas não lidos que o usuário pode ver (RBAC e pasta / setor).
  int alertasNaoLidosParaUsuario({
    required String? usuarioId,
    required bool administradorVeTodasPastas,
    List<LiminarSetor> setores = const [],
    SisLiminarPerfilOperador? perfilOperador,
    Set<int>? pastasPermitidasOverride,
  });

  Future<void> marcarAlertaLido(String id);

  /// Marca como lidos apenas os alertas visíveis para [usuarioId] (exceto se [administradorVeTodasPastas]).
  Future<void> marcarTodosAlertasLidos({
    String? usuarioId,
    bool administradorVeTodasPastas = false,
    List<LiminarSetor> setores = const [],
    SisLiminarPerfilOperador? perfilOperador,
    Set<int>? pastasPermitidasOverride,
  });

  Liminar? getById(String id);

  /// Recarrega uma liminar na memória a partir da base (histórico `historico_json`, fluxo, etc.).
  /// Obrigatório antes de confiar em [Liminar.historico] para persistir — evita sobrescrever
  /// o histórico real com um snapshot stale do cache.
  Future<void> refreshLiminarCache(String id);

  /// Recarrega todos os dados do banco agora (pull manual; não há sincronização periódica automática).
  Future<void> recarregarDados();

  /// Encerramento legado (Realtime/polling); pode ser ignorado pelas implementações.
  void teardownRealtime();

  DashboardMetrics getDashboardMetrics();

  PaginatedResult<Liminar> getLiminares(FiltroLiminaresDto filtro);

  List<Liminar> getCriticas({int limit = 10});

  List<Liminar> getProximos7Dias();

  Future<void> registrarCumprimento(RegistroCumprimentoDto dto);

  /// Cria registro no banco (ou mock) e devolve o `id` da liminar.
  /// [operadorNome] / [operadorId] vêm do usuário logado no Macro Sigma-H.
  Future<String> criarLiminar(
    LiminarCadastroDto dto, {
    String operadorNome = 'Usuário',
    String? operadorId,
  });

  /// Atualiza dados de cadastro já gravados; acrescenta entrada em [Liminar.historico] com editor e data/hora.
  /// [historicoAdicionalAntesDaEdicao]: entradas gravadas **antes** do snapshot de `cadastro.edicao` (ex.: troca de vara, inclusão de item).
  Future<void> atualizarLiminarCadastro(
    String liminarId,
    LiminarCadastroDto dto, {
    required String editorNome,
    String? editorMatricula,
    List<HistoricoAlteracaoLiminar>? historicoAdicionalAntesDaEdicao,
  });

  /// Liminar já cadastrada com o mesmo [processoSigadoc] (ex.: `SES-PRO-2026/16052`).
  Future<Liminar?> liminarPorProcessoSigadoc(String processoSigadoc);

  /// Liminar com o mesmo processo judicial (20 dígitos CNJ, sem pontuação).
  Future<Liminar?> liminarPorProcessoJudicialNormalizado(String vinteDigitos);

  /// Remove a liminar e registros dependentes (ex.: alertas em cascata no Supabase).
  Future<void> excluirLiminar(String id);

  /// Busca pacientes por nome (várias palavras em qualquer ordem, AND em [nome_completo])
  /// ou por CPF/CNS (dígitos na consulta).
  Future<List<LiminarPaciente>> buscarPacientesLiminar(String consulta, {int limit = 30});

  /// Lista pacientes cadastrados com paginação (`offset` 0-based).
  ///
  /// Sem [filtro], [ordem] e o recorte são aplicados no banco (Supabase) ou em memória (mock).
  /// Com [filtro], busca até ~600 candidatos, ordena em memória com [ordenarLiminarPacientesInPlace] e devolve a página.
  Future<List<LiminarPaciente>> listarPacientesLiminar({
    String? filtro,
    int limit = 120,
    int offset = 0,
    LiminarPacientesListagemOrdem ordem = LiminarPacientesListagemOrdem.atualizacaoRecente,
  });

  /// Recorte completo para a tela de pacientes: sem [filtroTexto], todas as linhas
  /// (paginado internamente no Supabase); com texto, busca ampla até limite elevado.
  /// Usado para KPI e filtros por chip sem perder registros fora da página.
  Future<List<LiminarPaciente>> carregarUniversoPacientesLiminar(String? filtroTexto);

  /// Contagens do painel de KPI sem carregar o cadastro completo (colunas mínimas no Supabase).
  Future<LiminarPacientesKpiResumo> carregarResumoKpiPacientesLiminar(
    String? filtroBusca,
  );

  Future<LiminarPaciente?> pacienteLiminarPorId(String id);

  /// Insere paciente; lança [LiminarPacienteDuplicadoException] se CPF ou CNS já existir.
  /// [cpf] e [cns] são textos com ou sem máscara; vazios = não informado.
  /// Com [dataNascimento], [faixaSemDataNascimento] é ignorada.
  Future<LiminarPaciente> cadastrarPacienteLiminar({
    required String nomeCompleto,
    required String sexo,
    String? cpf,
    String? cns,
    DateTime? dataNascimento,
    FaixaEtariaLiminar? faixaSemDataNascimento,
  });

  /// Atualiza DN (zera faixa cadastro sem DN) ou só a faixa usada quando não há DN.
  Future<LiminarPaciente> atualizarDemografiaPacienteLiminar({
    required String pacienteId,
    DateTime? dataNascimento,
    bool limparDataNascimento = false,
    FaixaEtariaLiminar? faixaSemDataNascimento,
    bool limparFaixaSemDataNascimento = false,
  });

  /// Atualiza nome, sexo, documentos e demografia do paciente; verifica CPF/CNS duplicados (exceto o próprio registro).
  /// Espelha nome/sexo/documento nas liminares vinculadas (`nome_paciente`, `sexo_paciente`, `cpf_cns`).
  Future<LiminarPaciente> atualizarPacienteLiminar({
    required String pacienteId,
    required String nomeCompleto,
    required String sexo,
    String? cpf,
    String? cns,
    DateTime? dataNascimento,
    bool limparDataNascimento = false,
    FaixaEtariaLiminar? faixaSemDataNascimento,
    bool limparFaixaSemDataNascimento = false,
  });

  /// Liminares vinculadas ao paciente (para checagem após informar data de nascimento).
  Future<List<Liminar>> liminaresPorPaciente(String pacienteId);

  List<String> get comarcasDistintas;

  List<String> get especialidadesDistintas;

  List<(String id, String nome)> get assessoresDistintos;

  /// Comarcas TJMT em ordem 01–85 (dropdown cadastro de liminar).
  Future<List<LiminarComarcaTjmt>> listarComarcasTjMt();

  /// Varas/juizados da comarca (ex.: Cuiabá já populada no banco).
  /// [codigoTjmt] (1–85) permite fallback local quando [comarcaId] é UUID do Supabase.
  Future<List<LiminarVaraTjmt>> listarVarasTjMtPorComarca(
    String comarcaId, {
    int? codigoTjmt,
  });

  /// Por comarca: `true` se há varas no banco ou no seed local (1–79, 81–82, 84–85; 80 e 83 sem fórum no seed).
  /// Passe [comarcas] já carregado para evitar segunda leitura no Supabase.
  Future<Map<String, bool>> mapaComarcasTjmtTemVarasCadastradas({
    List<LiminarComarcaTjmt>? comarcas,
  });

  /// CRUD TJMT (tabelas `liminar_comarcas_tjmt` / `liminar_varas_tjmt`). Exige sessão com permissão no Supabase.
  Future<LiminarComarcaTjmt> inserirComarcaTjmt({
    required int codigo,
    required String nome,
    required String categoria,
    int? sortOrder,
  });

  Future<LiminarComarcaTjmt> atualizarComarcaTjmt({
    required String id,
    required int codigo,
    required String nome,
    required String categoria,
    required int sortOrder,
  });

  /// Latitude/longitude WGS84 da sede da comarca (Looker: fallback quando a vara não tem ponto).
  Future<LiminarComarcaTjmt> atualizarCoordenadasComarcaTjmt({
    required String id,
    double? latitude,
    double? longitude,
  });

  Future<void> excluirComarcaTjmt(String id);

  Future<LiminarVaraTjmt> inserirVaraTjmt({
    required String comarcaId,
    required String nome,
    required int sortOrder,
    String? endereco,
    String? cidadeUfCep,
    String? telefones,
    String? email,
    String? horarioFuncionamento,
    bool ehPlantao = false,
    double? latitude,
    double? longitude,
  });

  Future<LiminarVaraTjmt> atualizarVaraTjmt(LiminarVaraTjmt vara);

  Future<void> excluirVaraTjmt({
    required String comarcaId,
    required String varaId,
  });

  /// Quantas liminares usam exatamente este par comarca/vara (texto gravado no cadastro).
  int contarLiminaresComComarcaVaraTexto({
    required String comarcaRotulo,
    required String varaNome,
  });

  /// Painel: totais por par comarca + vara (apenas textos não vazios).
  List<LiminarContagemPorComarcaVara> contagemLiminaresAgrupadaComarcaVara();

  /// Atualiza o campo [Liminar.comarca] quando o rótulo TJMT muda.
  Future<int> propagarRenomeacaoComarcaEmLiminares({
    required String rotuloAnterior,
    required String rotuloNovo,
  });

  /// Atualiza [Liminar.vara] nas liminares da comarca cujo texto de vara mudou.
  Future<int> propagarRenomeacaoVaraEmLiminares({
    required String comarcaRotulo,
    required String nomeVaraAnterior,
    required String nomeVaraNovo,
  });

  /// Redistribuição interna do assessor jurídico; registra em [Liminar.historico].
  Future<void> redistribuirAssessorJuridicoLiminar({
    required String liminarId,
    required String novoAssessorId,
    required String novoAssessorNome,
    required String operadorNome,
    String? operadorMatricula,
    String? observacao,
  });

  /// Designação ou troca do técnico responsável pelo setor competente; registra em [Liminar.historico].
  Future<void> atualizarTecnicoResponsavelSetorLiminar({
    required String liminarId,
    required String novoTecnicoId,
    required String novoTecnicoNome,
    required String operadorNome,
    String? operadorMatricula,
    String? observacao,
  });

  /// Lista nomes já cadastrados (para sugestões). [filtro] restringe por substring (sem case).
  Future<List<LiminarRepresentante>> listarRepresentantesLiminar({
    String? filtro,
    int limit = 300,
  });

  /// Normaliza com [nomeTitleCase] (regra de nomes próprios), grava se não existir e devolve o nome canônico do banco.
  Future<String> obterOuCadastrarRepresentanteLiminar(String nomeBruto);

  /// Setores competentes (`liminar_setores`), ordenados por [LiminarSetor.sortOrder] e sigla.
  Future<List<LiminarSetor>> listarSetoresLiminar({bool apenasAtivos = true});

  Future<void> criarLiminarSetor({
    required String sigla,
    required String descricao,
    required String competencias,
    String? categoria,
    bool ativo = true,
    int sortOrder = 0,
    int? assessoramentoPasta,
    List<String>? assessoresPastaUsuarioIds,
    List<String>? responsaveisSetorUsuarioIds,
    String? assessorPastaContatoNome,
    String? assessorPastaContatoEmail,
    List<LiminarSubpastaNivel1> subpastasAssessoramento = const [],
    List<LiminarSubpastaNivel1> subpastasSetor = const [],
  });

  Future<void> atualizarLiminarSetor(LiminarSetor setor);

  /// Ativa ou desativa um setor sem alterar os outros campos.
  Future<void> toggleAtivoLiminarSetor(String setorId, {required bool ativo});

  /// Exclui o setor. Lança exceção se houver liminares vinculadas.
  Future<void> excluirLiminarSetor(String setorId);

  /// Quantas liminares têm [setorCompetenteId] igual a [setorId] (cache em memória).
  int contarLiminaresComSetorId(String setorId);

  /// Registra data/hora de abertura pelo assessor (se for o caso) e pelo setor (após encaminhamento).
  /// [perfilOperadorLiminar] quando informado (ex.: [SisLiminarPerfilOperadorEfetivo.paraUsuario]) substitui só a leitura de prefs.
  Future<void> registrarAberturaFluxoSeAplicavel(
    String liminarId, {
    String? usuarioId,
    required String usuarioNome,
    String? setorOperadorCompetenteId,
    SisLiminarPerfilOperador? perfilOperadorLiminar,
  });

  Future<void> assessorEncaminharAoSetorCompetente(AssessorEncaminharSetorDto dto);

  Future<void> setorAtualizarFluxoMarcacao(SetorAtualizacaoFluxoDto dto);

  /// Passo operacional por pasta (SAF / vaga SUS / trâmite privado), persistido em [fluxo_pastas_json].
  Future<void> registrarAcaoOperacionalTrilhaPasta(RegistroAcaoOperacionalTrilhaDto dto);

  /// Observação assessor ↔ setor na pasta ([LiminarTrilhaPasta.comunicacaoLog]).
  Future<void> registrarComunicacaoTrilhaPasta(RegistroComunicacaoTrilhaDto dto);

  /// Trâmite simplificado: após cadastro, notifica o assessor da pasta.
  Future<void> tramitarNotificarAssessorPasta(TramiteNotificarAssessorPastaDto dto);

  /// Assessor envia ao setor com processo / situação / observação.
  Future<void> tramitarAssessorEnviarAoSetor(TramiteAssessorEnviarSetorDto dto);

  /// Setor devolve ao assessor da pasta.
  Future<void> tramitarSetorEnviarAoAssessor(TramiteSetorEnviarAssessorDto dto);

  /// Retifica texto de um item de detalhe em evento de trâmite (histórico); atualiza fluxo se for o último do tipo.
  Future<void> retificarHistoricoTramiteDetalhe(RetificarHistoricoTramiteDetalheDto dto);

  /// Setor inicia o trâmite sem aguardar envio do assessor (registro explícito no histórico).
  Future<void> tramitarSetorInicioSemEnvioAssessor(TramiteSetorInicioSemEnvioAssessorDto dto);

  /// Item solicitado passa a responder por outra pasta (1–5), com justificativa no histórico.
  Future<void> transferirItemAtendimentoParaPasta({
    required String liminarId,
    required String itemId,
    required int pastaDestinoNumero,
    required String justificativa,
    required String usuarioNome,
    String? usuarioMatricula,
  });

  /// Pasta marcada como «Em cumprimento» sem registrar cumprimento final protocolado.
  Future<void> informarEmCumprimentoPasta({
    required String liminarId,
    required int pastaNumero,
    required String usuarioNome,
    String? usuarioMatricula,
  });

  /// Mensagem no chat interno da liminar ([chat_interno_json]).
  Future<void> enviarMensagemChatInternoLiminar(EnviarMensagemChatInternoLiminarDto dto);

  /// Substitui descrição de insumo (cadastro manual) em todas as liminares e no histórico local de sugestões.
  Future<InsumoPadronizacaoResultado> padronizarDescricaoInsumoGlobal({
    required String descricaoAtual,
    required String descricaoNova,
  });

  /// Define a folha de subpasta (cadastro em `liminar_setores.subpastas_json`) na trilha da pasta.
  Future<void> definirSubpastaFolhaTrilhaLiminar({
    required String liminarId,
    required int pastaNumero,
    String? subpastaFolhaId,
  });
}
