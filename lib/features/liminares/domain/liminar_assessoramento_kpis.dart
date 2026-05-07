import 'liminar_alertas_visibilidade.dart';
import 'liminar_assessoramento_pastas.dart';
import 'liminar_models.dart';
import 'liminar_rules.dart';
import 'sis_liminar_perfil_operador.dart';

/// KPIs táticos por pasta de assessoramento.
class PastaAssessoramentoKpi {
  const PastaAssessoramentoKpi({
    required this.pasta,
    required this.liminaresDistintas,
    required this.aCumprir,
    required this.emCumprimento,
    required this.cumpridas,
    required this.atrasadas,
    required this.aguardandoManifestacao,
    required this.novasUltimos30Dias,
    required this.alertasNaoLidosDestaPasta,
    required this.prioridadeSecretarioSaudeMt,
  });

  final PastaAssessoramentoRef pasta;
  final int liminaresDistintas;
  final int aCumprir;
  final int emCumprimento;
  final int cumpridas;
  final int atrasadas;
  final int aguardandoManifestacao;
  final int novasUltimos30Dias;
  final int alertasNaoLidosDestaPasta;
  /// Ativas com ligação direta ao Secretário de Saúde de MT (prioridade máxima).
  final int prioridadeSecretarioSaudeMt;

  int get emAberto =>
      aCumprir + emCumprimento + atrasadas + aguardandoManifestacao;
}

/// Calcula KPIs para todas as pastas com base nas liminares e alertas carregados no repositório.
///
/// [liminarIdsEscopoAlertas]: quando não nulo, conta alertas não lidos só se [AlertaLiminar.liminarId]
/// estiver neste conjunto (útil com filtro de KPI no dashboard).
List<PastaAssessoramentoKpi> computeKpisPastasAssessoramento({
  required List<Liminar> liminares,
  required List<AlertaLiminar> alertas,
  Set<String>? liminarIdsEscopoAlertas,
  String? usuarioIdAlertas,
  bool administradorVeTodasPastasAlertas = false,
  List<LiminarSetor> setoresAlertas = const [],
  SisLiminarPerfilOperador? perfilOperadorAlertas,
  Set<int>? pastasPermitidasOverrideAlertas,
  DateTime? referenciaStatus,
}) {
  final agora = referenciaStatus ?? DateTime.now();
  final limite30 = agora.subtract(const Duration(days: 30));
  final mapLim = {for (final l in liminares) l.id: l};

  int naoLidosPasta(PastaAssessoramentoRef p) {
    final badge = p.tipoBadge;
    return alertas.where((a) {
      if (a.lido || a.tipoBadge != badge) return false;
      if (!alertaLiminarVisivelParaUsuario(
        a,
        usuarioIdAlertas,
        verTodosOsAlertas: administradorVeTodasPastasAlertas,
        setores: setoresAlertas,
        perfilOperador: perfilOperadorAlertas,
        pastasPermitidasOverride: pastasPermitidasOverrideAlertas,
        liminarPorId: (id) => mapLim[id],
      )) {
        return false;
      }
      if (liminarIdsEscopoAlertas == null) return true;
      final id = a.liminarId?.trim();
      if (id == null || id.isEmpty) return false;
      return liminarIdsEscopoAlertas.contains(id);
    }).length;
  }

  PastaAssessoramentoKpi uma(PastaAssessoramentoRef pasta) {
    final conj = liminares.where((l) => pastasAssessoramentoParaLiminar(l).contains(pasta)).toList();

    var aCumprir = 0;
    var emCumprimento = 0;
    var cumpridas = 0;
    var atrasadas = 0;
    var aguardando = 0;
    var novas30 = 0;
    var priSecMt = 0;

    for (final l in conj) {
      final ref = l.registradoEm ?? l.dataRecebimento;
      if (!ref.isBefore(limite30)) novas30++;
      if (!l.isCumprida && l.ligadaSecretarioSaudeMt) priSecMt++;

      // Alinhado à ficha/lista: cumprida só quando todas as pastas citadas cumpriram.
      final st = statusParaExibicao(l, agora);
      switch (st) {
        case StatusLiminar.aCumprir:
          aCumprir++;
          break;
        case StatusLiminar.emCumprimento:
        case StatusLiminar.emCumprimentoParcial:
          emCumprimento++;
          break;
        case StatusLiminar.cumprida:
          cumpridas++;
          break;
        case StatusLiminar.atrasada:
          atrasadas++;
          break;
        case StatusLiminar.aguardandoManifestacao:
          aguardando++;
          break;
      }
    }

    return PastaAssessoramentoKpi(
      pasta: pasta,
      liminaresDistintas: conj.length,
      aCumprir: aCumprir,
      emCumprimento: emCumprimento,
      cumpridas: cumpridas,
      atrasadas: atrasadas,
      aguardandoManifestacao: aguardando,
      novasUltimos30Dias: novas30,
      alertasNaoLidosDestaPasta: naoLidosPasta(pasta),
      prioridadeSecretarioSaudeMt: priSecMt,
    );
  }

  return [for (final p in LiminarPastasCatalog.todasOrdenadas()) uma(p)];
}
