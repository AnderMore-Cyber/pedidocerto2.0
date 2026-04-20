import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_fluxo_dtos.dart';
import '../domain/liminar_insumo_padronizacao.dart';
import '../domain/liminar_models.dart';
import '../domain/sis_liminar_perfil_operador.dart';

/// Fonte de dados do SisLiminar (mock em memória ou Supabase).
abstract class LiminaresRepository {
  void Function()? get onChanged;

  Future<void> init();

  List<Liminar> get all;

  List<AlertaLiminar> get alertas;

  int get alertasNaoLidos;

  Future<void> marcarAlertaLido(String id);

  Future<void> marcarTodosAlertasLidos();

  Liminar? getById(String id);

  /// Recarrega uma liminar na memória a partir da base (histórico `historico_json`, fluxo, etc.).
  /// Obrigatório antes de confiar em [Liminar.historico] para persistir — evita sobrescrever
  /// o histórico real com um snapshot stale do cache.
  Future<void> refreshLiminarCache(String id);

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

  /// Busca pacientes por nome ou por CPF/CNS (dígitos na consulta).
  Future<List<LiminarPaciente>> buscarPacientesLiminar(String consulta, {int limit = 30});

  /// Lista pacientes cadastrados. Sem [filtro], ordena por atualização recente. Com filtro, usa busca textual.
  Future<List<LiminarPaciente>> listarPacientesLiminar({String? filtro, int limit = 120});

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

  /// Lista nomes já cadastrados (para sugestões). [filtro] restringe por substring (sem case).
  Future<List<LiminarRepresentante>> listarRepresentantesLiminar({
    String? filtro,
    int limit = 300,
  });

  /// Normaliza com [nomeTitleCase] (regra de nomes próprios), grava se não existir e devolve o nome canônico do banco.
  Future<String> obterOuCadastrarRepresentanteLiminar(String nomeBruto);

  /// Setores competentes (`liminar_setores`), ordenados por [LiminarSetor.sortOrder] e sigla.
  Future<List<LiminarSetor>> listarSetoresLiminar({bool apenasAtivos = true});

  Future<LiminarSetor> criarLiminarSetor({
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
  });

  Future<void> atualizarLiminarSetor(LiminarSetor setor);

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

  /// Mensagem no chat interno da liminar ([chat_interno_json]).
  Future<void> enviarMensagemChatInternoLiminar(EnviarMensagemChatInternoLiminarDto dto);

  /// Substitui descrição de insumo (cadastro manual) em todas as liminares e no histórico local de sugestões.
  Future<InsumoPadronizacaoResultado> padronizarDescricaoInsumoGlobal({
    required String descricaoAtual,
    required String descricaoNova,
  });
}
