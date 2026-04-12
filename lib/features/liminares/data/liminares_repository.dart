import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_models.dart';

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

  /// Liminar já cadastrada com o mesmo [processoSigadoc] (ex.: `SES-PRO-2026/16052`).
  Future<Liminar?> liminarPorProcessoSigadoc(String processoSigadoc);

  /// Liminar com o mesmo processo judicial (20 dígitos CNJ, sem pontuação).
  Future<Liminar?> liminarPorProcessoJudicialNormalizado(String vinteDigitos);

  /// Remove a liminar e registros dependentes (ex.: alertas em cascata no Supabase).
  Future<void> excluirLiminar(String id);

  /// Busca pacientes por nome ou por CPF/CNS (dígitos na consulta).
  Future<List<LiminarPaciente>> buscarPacientesLiminar(String consulta, {int limit = 30});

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

  /// Por comarca: `true` se há varas no banco ou no seed local do app (comarcas 1–10).
  /// Passe [comarcas] já carregado para evitar segunda leitura no Supabase.
  Future<Map<String, bool>> mapaComarcasTjmtTemVarasCadastradas({
    List<LiminarComarcaTjmt>? comarcas,
  });
}
