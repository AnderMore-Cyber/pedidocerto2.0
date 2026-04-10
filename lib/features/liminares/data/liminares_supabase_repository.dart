import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/liminar_dashboard_metrics.dart';
import '../domain/liminar_filtro_lista.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_rules.dart';
import 'liminar_supabase_mapper.dart';
import 'liminares_repository.dart';

/// Persistência em `public.liminares` e `public.liminar_alertas` (script em docs).
class LiminaresSupabaseRepository implements LiminaresRepository {
  LiminaresSupabaseRepository({this.onChanged, SupabaseClient? client})
      : _c = client ?? Supabase.instance.client;

  final SupabaseClient _c;

  @override
  final void Function()? onChanged;

  static const _tLim = 'liminares';
  static const _tAlert = 'liminar_alertas';

  List<Liminar> _items = [];
  final List<AlertaLiminar> _alertas = [];

  void _notify() => onChanged?.call();

  @override
  Future<void> init() async {
    await _reloadFromDb();
  }

  Future<void> _reloadFromDb() async {
    final res = await _c.from(_tLim).select().order('data_recebimento', ascending: false);
    final list = res as List<dynamic>;
    _items = list.map((e) => liminarFromSupabaseRow(Map<String, dynamic>.from(e as Map))).toList();
    _syncStatuses();

    final ar = await _c.from(_tAlert).select().order('created_at', ascending: false);
    final alist = ar as List<dynamic>;
    _alertas
      ..clear()
      ..addAll(
        alist.map((e) => alertaFromSupabaseRow(Map<String, dynamic>.from(e as Map))),
      );
  }

  void _syncStatuses() {
    final agora = DateTime.now();
    for (final l in _items) {
      if (l.dataProtocoloCumprimento != null) {
        l.status = StatusLiminar.cumprida;
        continue;
      }
      l.status = calcularStatusAutomatico(l, agora);
    }
  }

  @override
  List<Liminar> get all => List.unmodifiable(_items);

  @override
  List<AlertaLiminar> get alertas => List.unmodifiable(_alertas);

  @override
  int get alertasNaoLidos => _alertas.where((a) => !a.lido).length;

  @override
  Future<void> marcarAlertaLido(String id) async {
    await _c.from(_tAlert).update({'lido': true}).eq('id', id);
    await _reloadAlertasOnly();
    _notify();
  }

  Future<void> _reloadAlertasOnly() async {
    final ar = await _c.from(_tAlert).select().order('created_at', ascending: false);
    final alist = ar as List<dynamic>;
    _alertas
      ..clear()
      ..addAll(
        alist.map((e) => alertaFromSupabaseRow(Map<String, dynamic>.from(e as Map))),
      );
  }

  @override
  Future<void> marcarTodosAlertasLidos() async {
    await _c.from(_tAlert).update({'lido': true}).eq('lido', false);
    await _reloadAlertasOnly();
    _notify();
  }

  @override
  Liminar? getById(String id) {
    try {
      return _items.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  DashboardMetrics getDashboardMetrics() {
    _syncStatuses();
    return computeDashboardMetrics(_items, DateTime.now());
  }

  @override
  PaginatedResult<Liminar> getLiminares(FiltroLiminaresDto filtro) {
    _syncStatuses();
    return aplicarFiltroLiminares(_items, filtro);
  }

  @override
  List<Liminar> getCriticas({int limit = 10}) {
    _syncStatuses();
    final sorted = List<Liminar>.from(_items.where((l) => !l.isCumprida));
    sorted.sort((a, b) {
      final pa = a.prazoFinal;
      final pb = b.prazoFinal;
      if (pa == null) return 1;
      if (pb == null) return -1;
      return pa.compareTo(pb);
    });
    return sorted.take(limit).toList();
  }

  @override
  List<Liminar> getProximos7Dias() {
    _syncStatuses();
    final agora = DateTime.now();
    final lim = agora.add(const Duration(days: 7));
    return _items
        .where((l) {
          final p = l.prazoFinal;
          if (p == null || l.isCumprida) return false;
          return !p.isBefore(agora) && !p.isAfter(lim);
        })
        .toList()
      ..sort((a, b) => (a.prazoFinal ?? agora).compareTo(b.prazoFinal ?? agora));
  }

  @override
  Future<String> criarLiminar(
    LiminarCadastroDto dto, {
    String operadorNome = 'Usuário',
    String? operadorId,
  }) async {
    final prazo =
        calcularPrazoFinalPorPrioridade(dto.dataRecebimento, dto.prioridade);
    final row = liminarCadastroToInsertRow(
      dto,
      prazoFinal: prazo,
      historicoAutorNome: operadorNome,
      createdByUuid: operadorId,
    );
    final ins = await _c.from(_tLim).insert(row).select('id').single();
    final id = ins['id']?.toString();
    if (id == null || id.isEmpty) {
      throw Exception('Resposta sem id ao cadastrar liminar.');
    }
    await _reloadFromDb();
    _notify();
    return id;
  }

  @override
  Future<void> registrarCumprimento(RegistroCumprimentoDto dto) async {
    final l = getById(dto.liminarId);
    if (l == null) return;

    final novoHist = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..add(
        HistoricoAlteracaoLiminar(
          id: 'h-${DateTime.now().millisecondsSinceEpoch}',
          quando: DateTime.now(),
          usuario: 'Sistema',
          campo: 'cumprimento',
          valorAnterior: '-',
          valorNovo: dto.numeroProtocolo,
        ),
      );

    await _c.from(_tLim).update({
      'data_protocolo_cumprimento': dto.dataCumprimento.toIso8601String(),
      'tipo_cumprimento': dto.tipoCumprimento,
      'numero_protocolo': dto.numeroProtocolo,
      'observacoes_cumprimento': dto.observacoes,
      'status': StatusLiminar.cumprida.dbValue,
      'andamento':
          'Cumprida registrada em ${dto.dataCumprimento.day}/${dto.dataCumprimento.month}/${dto.dataCumprimento.year}',
      'situacao_atual': 'Cumprimento protocolado',
      'historico_json': historicoToJsonList(novoHist),
    }).eq('id', dto.liminarId);

    await _reloadFromDb();
    _notify();
  }

  @override
  List<String> get comarcasDistintas {
    final s = _items.map((e) => e.comarca).toSet().toList()..sort();
    return s;
  }

  @override
  List<String> get especialidadesDistintas {
    final s = _items.map((e) => e.especialidade).toSet().toList()..sort();
    return s;
  }

  @override
  List<(String id, String nome)> get assessoresDistintos {
    final m = <String, String>{};
    for (final l in _items) {
      final id = l.assessorJuridicoId.trim();
      if (id.isEmpty) continue;
      m[id] = l.assessorJuridicoNome;
    }
    return m.entries.map((e) => (e.key, e.value)).toList();
  }
}
