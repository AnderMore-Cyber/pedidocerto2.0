import 'liminar_dashboard_strategic.dart';
import 'liminar_models.dart';
import 'liminar_rules.dart';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Métricas do dashboard (mesma lógica do mock; reutilizável com qualquer lista em memória).
///
/// Contagens por situação e [emAtraso] usam [statusParaExibicao] — igual à lista / ficha SisLiminar,
/// não o campo persistido [Liminar.status] nem só "prazo vencido".
DashboardMetrics computeDashboardMetrics(List<Liminar> items, DateTime agora) {
  final inicioSemana = agora.subtract(Duration(days: agora.weekday - 1));
  final fimSemana = inicioSemana.add(const Duration(days: 7));

  var ativas = 0;
  var v24 = 0;
  var v72 = 0;
  var cumprSem = 0;
  var atraso = 0;
  var aguard = 0;
  var secMt = 0;
  var preliminar = 0;
  double valorRisco = 0;
  double valorCausaCumpridas = 0;
  var valorCausaCumpridasNoPrazo = 0.0;
  var valorCausaCumpridasForaPrazo = 0.0;
  final valorCausaPorStatusAberto = <StatusLiminar, double>{
    for (final s in StatusLiminar.values) s: 0,
  };

  final porStatus = <StatusLiminar, int>{for (final s in StatusLiminar.values) s: 0};
  final porComarca = <String, int>{};

  int horasAteFimDoDiaPrazo(DateTime prazo) {
    final fim = DateTime(prazo.year, prazo.month, prazo.day, 23, 59, 59);
    return fim.difference(agora).inHours;
  }

  for (final l in items) {
    final st = statusParaExibicao(l, agora);

    if (st == StatusLiminar.cumprida) {
      porStatus[StatusLiminar.cumprida] =
          (porStatus[StatusLiminar.cumprida] ?? 0) + 1;
      final v = l.valorCausa ?? 0;
      valorCausaCumpridas += v;
      if (liminarCumpridaNoPrazo(l)) {
        valorCausaCumpridasNoPrazo += v;
      } else {
        valorCausaCumpridasForaPrazo += v;
      }
      final dp = l.dataProtocoloCumprimento;
      if (dp != null && !dp.isBefore(inicioSemana) && dp.isBefore(fimSemana)) {
        cumprSem++;
      }
      continue;
    }

    ativas++;
    porStatus[st] = (porStatus[st] ?? 0) + 1;
    porComarca[l.comarca] = (porComarca[l.comarca] ?? 0) + 1;

    final pf = l.prazoFinal;
    if (pf != null) {
      final h = horasAteFimDoDiaPrazo(pf);
      if (h >= 0) {
        if (h <= 24) {
          v24++;
        } else if (h <= 72) {
          v72++;
        }
      }
    }

    if (st == StatusLiminar.atrasada) {
      atraso++;
    }
    if (st == StatusLiminar.aguardandoManifestacao) aguard++;
    if (l.ligadaSecretarioSaudeMt) secMt++;
    if (l.categoriaRegistro == CategoriaRegistroLiminar.preliminar) {
      preliminar++;
    }
    final v = l.valorCausa ?? 0;
    valorRisco += v;
    valorCausaPorStatusAberto[st] = valorCausaPorStatusAberto[st]! + v;
  }

  final entradas = <String, int>{};
  final cumpr = <String, int>{};
  for (var i = 0; i < 30; i++) {
    final d = DateTime(agora.year, agora.month, agora.day).subtract(Duration(days: 29 - i));
    final k =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    entradas[k] = items.where((l) => _sameDay(l.dataRecebimento, d)).length;
    cumpr[k] = items
        .where((l) => l.dataProtocoloCumprimento != null && _sameDay(l.dataProtocoloCumprimento!, d))
        .length;
  }

  return DashboardMetrics(
    totalAtivas: ativas,
    sobrestadosPreliminar: preliminar,
    vencendo24h: v24,
    vencendo72h: v72,
    cumpridasSemana: cumprSem,
    emAtraso: atraso,
    aguardandoManifestacao: aguard,
    valorEmRisco: valorRisco,
    valorCausaCumpridas: valorCausaCumpridas,
    valorCausaCumpridasNoPrazo: valorCausaCumpridasNoPrazo,
    valorCausaCumpridasForaPrazo: valorCausaCumpridasForaPrazo,
    valorCausaPorStatusAberto: Map<StatusLiminar, double>.from(valorCausaPorStatusAberto),
    ativasLigadasSecretarioSaudeMt: secMt,
    porStatus: porStatus,
    porComarca: porComarca,
    entradasPorDia: entradas,
    cumprimentosPorDia: cumpr,
  );
}
