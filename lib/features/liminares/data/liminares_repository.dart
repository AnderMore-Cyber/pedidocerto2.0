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

  List<String> get comarcasDistintas;

  List<String> get especialidadesDistintas;

  List<(String id, String nome)> get assessoresDistintos;
}
