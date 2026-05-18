import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../services/offline/connectivity_bridge.dart';
import '../../../services/offline/liminares_outbox.dart';
import '../../../services/offline/liminares_offline_snapshot.dart';
import '../../../utils/input_formatters.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_dashboard_metrics.dart';
import '../domain/liminar_filtro_lista.dart';
import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_pacientes_kpi.dart';
import '../domain/paciente_classificacao_etaria_vinculo_liminar.dart';
import '../domain/liminar_alertas_visibilidade.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_chat_interno.dart';
import '../domain/liminar_fluxo_dtos.dart';
import '../domain/liminar_historico_detalhes.dart';
import '../domain/liminar_fluxo_pasta.dart';
import '../domain/liminar_historico_retificacao.dart';
import '../domain/liminar_insumo_padronizacao.dart';
import '../domain/liminar_marcador_fluxo.dart';
import '../domain/liminar_protocolo_registro.dart';
import '../domain/liminar_rules.dart';
import '../domain/liminar_subpastas.dart';
import 'liminar_insumo_descricoes_prefs.dart';
import 'liminar_supabase_mapper.dart';
import 'liminar_tjmt_supabase_mapper.dart';
import 'liminares_repository.dart';
import '../utils/liminar_paciente_busca_nome.dart';
import 'sis_liminar_perfil_operador_prefs.dart';
import '../domain/sis_liminar_perfil_operador.dart';
import 'tjmt_comarcas_varas_seed.dart';

/// Garante tipos JSON serializáveis para colunas `jsonb` e evita surpresas no `jsonEncode` do cliente.
List<dynamic> _jsonbListaUuid(List<String> ids) {
  final limpos = ids.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  return jsonDecode(jsonEncode(limpos)) as List<dynamic>;
}

bool _rpcRetornoBoolPositivo(dynamic raw) {
  if (raw == null) return false;
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  final s = raw.toString().toLowerCase().trim();
  return s == 'true' || s == 't' || s == '1' || s == 'yes';
}

/// Só tratar ausência da RPC quando a migration ainda não foi aplicada ao projeto Supabase.
bool _rpcLiminarExcluirAusenteOuIndisponivel(Object e) {
  if (e is! PostgrestException) return false;
  final m = e.message.toLowerCase();
  final c = (e.code ?? '').toLowerCase();
  return c == '42883' || m.contains('does not exist') || m.contains('could not find the function');
}

String _mensagemErroLiminarSetorSupabase(PostgrestException e) {
  final m = e.message;
  final code = e.code;
  final lc = m.toLowerCase();
  if (code == '23505' &&
      (lc.contains('assessoramento_pasta') ||
          lc.contains('liminar_setores_assessoramento_pasta'))) {
    return 'Já existe outro setor com esta pasta de assessoramento. '
        'Cada pasta (1 a 5) pode ter apenas um setor.';
  }
  if (code == '23503') {
    return 'Usuário inválido ou inexistente: verifique assessores e responsáveis '
        '(UUID em usuários).';
  }
  if (m.trim().isNotEmpty) return m;
  final d = e.details?.toString() ?? '';
  if (d.trim().isNotEmpty) return d;
  final h = e.hint ?? '';
  if (h.trim().isNotEmpty) return h;
  return 'Erro ao gravar setor${(code != null && code.isNotEmpty) ? ' (código $code)' : ''}.';
}

/// Persistência em `public.liminares` e `public.liminar_alertas` (script em docs).
class LiminaresSupabaseRepository implements LiminaresRepository {
  LiminaresSupabaseRepository({this.onChanged, SupabaseClient? client})
      : _c = client ?? Supabase.instance.client;

  final SupabaseClient _c;

  @override
  final void Function()? onChanged;

  @override
  bool get usaDadosDemonstracaoLocal => false;

  static const _tLim = 'liminares';
  static const _tAlert = 'liminar_alertas';
  static const _tPac = 'liminar_pacientes';
  static const _tPacLnk = 'liminar_pacientes_lnk';
  static const _tComTjmt = 'liminar_comarcas_tjmt';
  static const _tVaraTjmt = 'liminar_varas_tjmt';
  static const _tRep = 'liminar_representantes';
  static const _tSetor = 'liminar_setores';

  /// Limite padrão do PostgREST (Supabase): cada `.select()` sem `range` retorna no máximo isto.
  /// Vários pedidos em páginas trazem o conjunto completo sem depender de aumentar `max_rows` no projeto.
  static const int _kPostgrestPageSize = 1000;

  List<Liminar> _items = [];
  final List<AlertaLiminar> _alertas = [];
  List<Map<String, dynamic>> _rawLiminares = [];
  List<Map<String, dynamic>> _rawAlertas = [];

  /// Evita full scan de `liminares` em toda recarga; usa incremental por `updated_at`.
  String? _liminaresSyncCursorIsoUtc;
  DateTime? _ultimaCargaCompletaLiminaresUtc;
  DateTime? _ultimaCargaAlertasUtc;
  static const Duration _kCargaCompletaLiminaresIntervalo = Duration(minutes: 12);
  static const Duration _kCargaCompletaAlertasIntervalo = Duration(minutes: 3);

  static const String _kAlertasColunas =
      'id,tipo_badge,titulo,mensagem,created_at,lido,liminar_id,usuario_destino_id';

  /// Evita sobreposição de `_reloadFromDb` (vários `await`/polling/ sync ao mesmo tempo).
  Future<void>? _reloadFromDbInFlight;

  void _notify() => onChanged?.call();

  bool _deveTentarModoOffline(Object e) {
    if (!ConnectivityBridge.isOnline) return true;
    final s = e.toString().toLowerCase();
    return s.contains('failed host lookup') ||
        s.contains('failed to fetch') ||
        s.contains('socketexception') ||
        s.contains('clientexception') ||
        s.contains('connection') ||
        s.contains('connection closed') ||
        s.contains('timed out') ||
        s.contains('timeout') ||
        s.contains('network') ||
        s.contains('xhr error');
  }

  Future<void> _saveOfflineSnapshot() async {
    await LiminaresOfflineSnapshot.save(
      liminares: _rawLiminares,
      alertas: _rawAlertas,
    );
  }

  Future<bool> _hydrateFromOfflineSnapshot() async {
    final snap = await LiminaresOfflineSnapshot.load();
    if (snap == null) return false;
    _rawLiminares = snap.liminares;
    _rawAlertas = snap.alertas;
    _items = _rawLiminares.map(liminarFromSupabaseRow).toList();
    _alertas
      ..clear()
      ..addAll(_rawAlertas.map(alertaFromSupabaseRow));
    _syncStatuses();
    _liminaresSyncCursorIsoUtc = _maiorCursorLiminarIsoUtc(_rawLiminares);
    final agora = DateTime.now().toUtc();
    _ultimaCargaCompletaLiminaresUtc = agora;
    _ultimaCargaAlertasUtc = agora;
    return true;
  }


  Future<void> _reloadFromDbENotificar({
    bool forceFullLiminares = false,
    bool forceReloadAlertas = false,
  }) async {
    try {
      await _reloadFromDb(
        forceFullLiminares: forceFullLiminares,
        forceReloadAlertas: forceReloadAlertas,
      );
      _notify();
    } catch (e, st) {
      debugPrint('SisLiminar: erro ao recarregar dados — $e');
      debugPrint('$st');
    }
  }

  void _removerLiminarDoCacheLocal(String id) {
    _items.removeWhere((e) => e.id == id);
    _rawLiminares.removeWhere((e) => e['id']?.toString() == id);
    _syncStatuses();
  }

  /// Só retira a liminar e alertas ligados do cache (evita recarregar todas as páginas).
  Future<void> _atualizarCacheAposExclusaoLiminarServidor(String id) async {
    _removerLiminarDoCacheLocal(id);
    _alertas.removeWhere((a) => a.liminarId == id);
    _rawAlertas.removeWhere((r) => r['liminar_id']?.toString() == id);
    await _saveOfflineSnapshot();
  }

  @override
  Future<void> init() async {
    try {
      await _reloadFromDb(
        forceFullLiminares: true,
        forceReloadAlertas: true,
      );
    } catch (_) {
      final ok = await _hydrateFromOfflineSnapshot();
      if (!ok) rethrow;
    }
  }

  /// Compatibilidade com telas que chamavam encerramento de Realtime/polling (hoje inexistentes).
  @override
  void teardownRealtime() {}

  @override
  Future<void> syncPendingOfflineOperations() async {
    if (!kIsWeb) return;
    if (!ConnectivityBridge.isOnline) return;
    await liminaresOutboxFlush(_c);
    try {
      await _reloadFromDb(
        forceFullLiminares: false,
        forceReloadAlertas: true,
      );
    } catch (_) {
      await _hydrateFromOfflineSnapshot();
    }
    _notify();
  }

  Future<Map<String, PacientesLiminarLinksSnapshot>> _pacientesLiminarPorConjuntoIds(
      Set<String> liminarIds,) async {
    if (liminarIds.isEmpty) return {};
    final tmp = <String, List<(int, String, PacienteClassificacaoEtariaVinculoLiminar)>>{};
    final idsList = liminarIds.toList();
    const chunk = 100;
    for (var i = 0; i < idsList.length; i += chunk) {
      final end = i + chunk > idsList.length ? idsList.length : i + chunk;
      final slice = idsList.sublist(i, end);
      final res = await _c
          .from(_tPacLnk)
          .select('liminar_id,paciente_id,ordem,classificacao_etaria')
          .inFilter('liminar_id', slice);
      final list = res as List<dynamic>;
      for (final e in list) {
        final r = Map<String, dynamic>.from(e as Map);
        final lid = r['liminar_id']?.toString() ?? '';
        final pid = r['paciente_id']?.toString() ?? '';
        if (lid.isEmpty || pid.isEmpty) continue;
        final o = int.tryParse(r['ordem']?.toString() ?? '0') ?? 0;
        final cls = PacienteClassificacaoEtariaVinculoLiminar.fromDb(
          r['classificacao_etaria']?.toString(),
        );
        tmp.putIfAbsent(lid, () => []).add((o, pid, cls));
      }
    }
    final out = <String, PacientesLiminarLinksSnapshot>{};
    for (final e in tmp.entries) {
      e.value.sort((a, b) => a.$1.compareTo(b.$1));
      final ids = <String>[];
      final clsMap = <String, PacienteClassificacaoEtariaVinculoLiminar>{};
      for (final x in e.value) {
        ids.add(x.$2);
        clsMap[x.$2] = x.$3;
      }
      out[e.key] = PacientesLiminarLinksSnapshot(
        idsOrdenados: ids,
        classEtariaPorPacienteId: clsMap,
      );
    }
    return out;
  }

  Future<void> _persistLinksPacientes(
    String liminarId,
    List<String> pacienteIdsOrdenados,
    Map<String, PacienteClassificacaoEtariaVinculoLiminar> classPorPaciente,
  ) async {
    final limpo = pacienteIdsOrdenados.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    await _c.from(_tPacLnk).delete().eq('liminar_id', liminarId);
    if (limpo.isEmpty) return;
    final rows = <Map<String, dynamic>>[
      for (var i = 0; i < limpo.length; i++)
        {
          'liminar_id': liminarId,
          'paciente_id': limpo[i],
          'ordem': i,
          'classificacao_etaria':
              (classPorPaciente[limpo[i]] ?? PacienteClassificacaoEtariaVinculoLiminar.adulto)
                  .dbValue,
        },
    ];
    await _c.from(_tPacLnk).insert(rows);
  }

  Future<Set<String>> _usuarioIdsVisaoAmplaAlertasSisLiminar() async {
    try {
      final res = await _c.from('usuarios').select('id').or(
            'sis_liminar_gerente_modulo.eq.true,sis_liminar_alta_gestao_modulo.eq.true,admin_modulo_juridica.eq.true',
          );
      final list = res as List<dynamic>;
      final out = <String>{};
      for (final e in list) {
        final m = Map<String, dynamic>.from(e as Map);
        final id = m['id']?.toString() ?? '';
        if (id.isNotEmpty) out.add(id);
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<String> _nomesPacientesListaOrdenada(List<String> idsOrdenados) async {
    if (idsOrdenados.isEmpty) return '';
    final res = await _c.from(_tPac).select('id,nome_completo').inFilter('id', idsOrdenados);
    final raw = res as List<dynamic>;
    final porId = <String, String>{};
    for (final e in raw) {
      final m = Map<String, dynamic>.from(e as Map);
      final id = m['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      porId[id] = (m['nome_completo'] ?? '').toString().trim().isEmpty
          ? '?'
          : m['nome_completo'].toString().trim();
    }
    final partes = <String>[
      for (final id in idsOrdenados) porId[id] ?? '?',
    ];
    return partes.join(' · ');
  }

  Future<List<Map<String, dynamic>>> _selectAllRowsPaged(
    Future<List<dynamic>> Function(int start, int endInclusive) fetchPage,
  ) async {
    final out = <Map<String, dynamic>>[];
    var start = 0;
    while (true) {
      final end = start + _kPostgrestPageSize - 1;
      final page = await fetchPage(start, end);
      if (page.isEmpty) break;
      for (final e in page) {
        out.add(Map<String, dynamic>.from(e as Map));
      }
      if (page.length < _kPostgrestPageSize) break;
      start += _kPostgrestPageSize;
    }
    return out;
  }

  DateTime? _parseDateTimeUtc(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value.toUtc();
    return DateTime.tryParse(value.toString())?.toUtc();
  }

  DateTime? _cursorLiminarFromRow(Map<String, dynamic> row) {
    return _parseDateTimeUtc(row['updated_at']) ??
        _parseDateTimeUtc(row['data_recebimento']) ??
        _parseDateTimeUtc(row['registrado_em']) ??
        _parseDateTimeUtc(row['created_at']);
  }

  String? _maiorCursorLiminarIsoUtc(List<Map<String, dynamic>> rows) {
    DateTime? maior;
    for (final r in rows) {
      final ts = _cursorLiminarFromRow(r);
      if (ts == null) continue;
      if (maior == null || ts.isAfter(maior)) maior = ts;
    }
    return maior?.toIso8601String();
  }

  void _atualizarCursorLiminares(List<Map<String, dynamic>> rows) {
    final maior = _maiorCursorLiminarIsoUtc(rows);
    if (maior != null) _liminaresSyncCursorIsoUtc = maior;
  }

  bool _deveCargaCompletaLiminares(DateTime agoraUtc) {
    return _rawLiminares.isEmpty ||
        _liminaresSyncCursorIsoUtc == null ||
        _ultimaCargaCompletaLiminaresUtc == null ||
        agoraUtc.difference(_ultimaCargaCompletaLiminaresUtc!) >=
            _kCargaCompletaLiminaresIntervalo;
  }

  bool _deveCargaCompletaAlertas(DateTime agoraUtc) {
    return _rawAlertas.isEmpty ||
        _ultimaCargaAlertasUtc == null ||
        agoraUtc.difference(_ultimaCargaAlertasUtc!) >=
            _kCargaCompletaAlertasIntervalo;
  }

  Future<Map<String, PacientesLiminarLinksSnapshot>> _carregarLinksComResiliencia(
    Set<String> ids,
  ) async {
    try {
      return await _pacientesLiminarPorConjuntoIds(ids);
    } catch (e, st) {
      debugPrint(
        'SisLiminar: liminares carregadas; vínculos paciente falhou (continua sem multi-paciente): $e',
      );
      debugPrint('$st');
      return <String, PacientesLiminarLinksSnapshot>{};
    }
  }

  void _ordenarCacheLiminares() {
    _items.sort((a, b) => b.dataRecebimento.compareTo(a.dataRecebimento));
  }

  void _aplicarLiminarNoCache(
    Map<String, dynamic> row,
    PacientesLiminarLinksSnapshot? snap,
  ) {
    final id = row['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final lim = liminarFromSupabaseRow(
      row,
      pacientesTodosIdsOrdenados: snap?.idsOrdenados ?? const [],
      pacientesClassEtariaPorPacienteId:
          snap?.classEtariaPorPacienteId ?? const {},
    );

    final i = _items.indexWhere((e) => e.id == id);
    if (i >= 0) {
      _items[i] = lim;
    } else {
      _items.add(lim);
    }

    final ri = _rawLiminares.indexWhere((e) => e['id']?.toString() == id);
    if (ri >= 0) {
      _rawLiminares[ri] = row;
    } else {
      _rawLiminares.add(row);
    }
  }

  Future<void> _recarregarLiminaresCompleto() async {
    _rawLiminares = await _selectAllRowsPaged((start, end) async {
      final res = await _c
          .from(_tLim)
          .select()
          .order('data_recebimento', ascending: false)
          .range(start, end);
      return res as List<dynamic>;
    });
    final ids = _rawLiminares.map((e) => e['id']?.toString()).whereType<String>().toSet();
    final links = await _carregarLinksComResiliencia(ids);
    _items = [
      for (final row in _rawLiminares)
        liminarFromSupabaseRow(
          row,
          pacientesTodosIdsOrdenados:
              links[row['id']?.toString() ?? '']?.idsOrdenados ?? const [],
          pacientesClassEtariaPorPacienteId:
              links[row['id']?.toString() ?? '']?.classEtariaPorPacienteId ??
                  const {},
        ),
    ];
    _ordenarCacheLiminares();
    _syncStatuses();
    _atualizarCursorLiminares(_rawLiminares);
    _ultimaCargaCompletaLiminaresUtc = DateTime.now().toUtc();
  }

  Future<void> _recarregarLiminaresIncremental() async {
    final cursorBase = _liminaresSyncCursorIsoUtc;
    if (cursorBase == null) {
      await _recarregarLiminaresCompleto();
      return;
    }
    final dtCursor = DateTime.tryParse(cursorBase)?.toUtc();
    final isoComMargem = (dtCursor ?? DateTime.now().toUtc())
        .subtract(const Duration(seconds: 2))
        .toIso8601String();

    final alteradas = await _selectAllRowsPaged((start, end) async {
      final res = await _c
          .from(_tLim)
          .select()
          .gte('updated_at', isoComMargem)
          .order('updated_at', ascending: true)
          .order('id', ascending: true)
          .range(start, end);
      return res as List<dynamic>;
    });
    if (alteradas.isEmpty) return;

    final ids = alteradas.map((e) => e['id']?.toString()).whereType<String>().toSet();
    final links = await _carregarLinksComResiliencia(ids);

    for (final row in alteradas) {
      final id = row['id']?.toString() ?? '';
      _aplicarLiminarNoCache(row, links[id]);
    }

    _ordenarCacheLiminares();
    _syncStatuses();
    _atualizarCursorLiminares(alteradas);
  }

  Future<void> _recarregarAlertasCompleto() async {
    _rawAlertas = await _selectAllRowsPaged((start, end) async {
      final ar = await _c
          .from(_tAlert)
          .select(_kAlertasColunas)
          .order('created_at', ascending: false)
          .range(start, end);
      return ar as List<dynamic>;
    });
    _alertas
      ..clear()
      ..addAll(_rawAlertas.map(alertaFromSupabaseRow));
    _ultimaCargaAlertasUtc = DateTime.now().toUtc();
  }

  Future<void> _reloadFromDb({
    bool forceFullLiminares = false,
    bool forceReloadAlertas = false,
  }) {
    return _reloadFromDbInFlight ??= _reloadFromDbBody(
      forceFullLiminares: forceFullLiminares,
      forceReloadAlertas: forceReloadAlertas,
    ).whenComplete(() => _reloadFromDbInFlight = null);
  }

  Future<void> _reloadFromDbBody({
    bool forceFullLiminares = false,
    bool forceReloadAlertas = false,
  }) async {
    final agoraUtc = DateTime.now().toUtc();
    final usarCargaCompleta = forceFullLiminares || _deveCargaCompletaLiminares(agoraUtc);

    if (usarCargaCompleta) {
      await _recarregarLiminaresCompleto();
    } else {
      try {
        await _recarregarLiminaresIncremental();
      } on PostgrestException catch (e, st) {
        // Fallback seguro se houver schema legado sem `updated_at` ou erro transitório.
        debugPrint('SisLiminar: incremental indisponível, voltando para carga completa: $e');
        debugPrint('$st');
        await _recarregarLiminaresCompleto();
      }
    }

    if (forceReloadAlertas || _deveCargaCompletaAlertas(agoraUtc)) {
      try {
        await _recarregarAlertasCompleto();
      } catch (e, st) {
        debugPrint('SisLiminar: liminares OK; alertas não carregados: $e');
        debugPrint('$st');
        _rawAlertas = [];
        _alertas.clear();
      }
    }
    await _saveOfflineSnapshot();
  }

  void _marcarAlertasLidosLocal(Set<String> ids) {
    if (ids.isEmpty) return;
    for (final a in _alertas) {
      if (ids.contains(a.id)) a.lido = true;
    }
    for (final row in _rawAlertas) {
      final rid = row['id']?.toString();
      if (rid != null && ids.contains(rid)) row['lido'] = true;
    }
  }

  /// Recarrega uma linha de [liminares] no cache sem refazer a lista inteira.
  Future<void> _reloadLiminarRowIntoCache(String id) async {
    final row = await _c.from(_tLim).select().eq('id', id).maybeSingle();
    if (row == null) return;
    final map = Map<String, dynamic>.from(row as Map);
    final snap = (await _pacientesLiminarPorConjuntoIds({id}))[id];
    _aplicarLiminarNoCache(map, snap);
    _ordenarCacheLiminares();
    _syncStatuses();
    _atualizarCursorLiminares([map]);
    await _saveOfflineSnapshot();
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
  int alertasNaoLidosParaUsuario({
    required String? usuarioId,
    required bool administradorVeTodasPastas,
    List<LiminarSetor> setores = const [],
    SisLiminarPerfilOperador? perfilOperador,
    Set<int>? pastasPermitidasOverride,
  }) {
    return contarAlertasNaoLidosVisiveis(
      _alertas,
      usuarioId,
      verTodosOsAlertas: administradorVeTodasPastas,
      setores: setores,
      perfilOperador: perfilOperador,
      pastasPermitidasOverride: pastasPermitidasOverride,
      liminarPorId: getById,
    );
  }

  @override
  Future<void> marcarAlertaLido(String id) async {
    try {
      await _c.from(_tAlert).update({'lido': true}).eq('id', id);
      _marcarAlertasLidosLocal({id});
      await _saveOfflineSnapshot();
    } catch (e) {
      if (!_deveTentarModoOffline(e)) rethrow;
      await _marcarAlertaLidoOffline(id);
    }
    _notify();
  }

  Future<void> _marcarAlertaLidoOffline(String id) async {
    for (final a in _alertas) {
      if (a.id == id) a.lido = true;
    }
    for (final row in _rawAlertas) {
      if (row['id']?.toString() == id) row['lido'] = true;
    }
    await liminaresOutboxEnqueue(LiminaresOutboxOp.alertaLido, {'id': id});
    await _saveOfflineSnapshot();
  }

  @override
  Future<void> marcarTodosAlertasLidos({
    String? usuarioId,
    bool administradorVeTodasPastas = false,
    List<LiminarSetor> setores = const [],
    SisLiminarPerfilOperador? perfilOperador,
    Set<int>? pastasPermitidasOverride,
  }) async {
    final alvos = _alertas
        .where((a) =>
            !a.lido &&
            alertaLiminarVisivelParaUsuario(
              a,
              usuarioId,
              verTodosOsAlertas: administradorVeTodasPastas,
              setores: setores,
              perfilOperador: perfilOperador,
              pastasPermitidasOverride: pastasPermitidasOverride,
              liminarPorId: getById,
            ))
        .map((a) => a.id)
        .where((id) => id.trim().isNotEmpty)
        .toList();
    if (alvos.isEmpty) return;
    try {
      // PostgREST envia filtros na query string; centenas de UUIDs estouram limites de URL.
      const chunkSize = 80;
      for (var i = 0; i < alvos.length; i += chunkSize) {
        final end = i + chunkSize > alvos.length ? alvos.length : i + chunkSize;
        await _c.from(_tAlert).update({'lido': true}).inFilter('id', alvos.sublist(i, end));
      }
      _marcarAlertasLidosLocal(alvos.toSet());
      await _saveOfflineSnapshot();
    } catch (e) {
      if (!_deveTentarModoOffline(e)) rethrow;
      final setAlvos = alvos.toSet();
      _marcarAlertasLidosLocal(setAlvos);
      for (final id in alvos) {
        await liminaresOutboxEnqueue(LiminaresOutboxOp.alertaLido, {'id': id});
      }
      await _saveOfflineSnapshot();
    }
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
  Future<void> refreshLiminarCache(String id) => _reloadLiminarRowIntoCache(id);

  @override
  Future<void> recarregarDados() async {
    if (!ConnectivityBridge.isOnline) return;
    await _reloadFromDbENotificar(
      forceFullLiminares: false,
      forceReloadAlertas: true,
    );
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

  String? _nullIfEmpty(String? s) {
    if (s == null) return null;
    final t = s.trim();
    return t.isEmpty ? null : t;
  }

  @override
  Future<Liminar?> liminarPorProcessoSigadoc(String processoSigadoc) async {
    final key = normalizarProcessoSesPro(processoSigadoc)?.trim();
    if (key == null || key.isEmpty) return null;
    dynamic ex =
        await _c.from(_tLim).select().eq('processo_sigadoc', key).maybeSingle();
    ex ??= await _c
        .from(_tLim)
        .select()
        .eq('processo_sigadoc', '#$key')
        .maybeSingle();
    if (ex == null) return null;
    return liminarFromSupabaseRow(Map<String, dynamic>.from(ex as Map));
  }

  @override
  Future<Liminar?> liminarPorProcessoJudicialNormalizado(String vinteDigitos) async {
    if (vinteDigitos.length != 20) return null;
    final ex = await _c.from(_tLim).select().eq('processo_judicial_norm', vinteDigitos).maybeSingle();
    if (ex == null) return null;
    return liminarFromSupabaseRow(Map<String, dynamic>.from(ex as Map));
  }

  @override
  Future<List<LiminarPaciente>> buscarPacientesLiminar(String consulta, {int limit = 30}) async {
    final q = consulta.trim();
    if (q.isEmpty) return [];
    final digits = cpfApenasDigitos(q);
    final seen = <String>{};
    final out = <LiminarPaciente>[];

    void addRow(dynamic row) {
      if (row == null || out.length >= limit) return;
      final m = Map<String, dynamic>.from(row as Map);
      final id = m['id']?.toString() ?? '';
      if (id.isEmpty || seen.contains(id)) return;
      seen.add(id);
      out.add(liminarPacienteFromSupabaseRow(m));
    }

    if (digits.length == 11) {
      final ex = await _c.from(_tPac).select().eq('cpf_digitos', digits).maybeSingle();
      addRow(ex);
    }
    if (out.length < limit && digits.length == 15) {
      final ex = await _c.from(_tPac).select().eq('cns_digitos', digits).maybeSingle();
      addRow(ex);
    }
    if (out.length < limit && digits.length >= 4) {
      final r1 = await _c.from(_tPac).select().ilike('cpf_digitos', '%$digits%').limit(limit);
      for (final e in r1 as List<dynamic>) {
        addRow(e);
      }
    }
    if (out.length < limit && digits.length >= 4) {
      final r2 = await _c.from(_tPac).select().ilike('cns_digitos', '%$digits%').limit(limit);
      for (final e in r2 as List<dynamic>) {
        addRow(e);
      }
    }
    final nameTokens = liminarPacienteNomeTokensAND(q);
    if (out.length < limit && nameTokens.isNotEmpty) {
      var nameQuery = _c.from(_tPac).select();
      for (final tok in nameTokens) {
        nameQuery = nameQuery.ilike('nome_completo', '%$tok%');
      }
      final r = await nameQuery.limit(limit);
      for (final e in r as List<dynamic>) {
        addRow(e);
      }
    }

    return out;
  }

  @override
  Future<List<LiminarPaciente>> listarPacientesLiminar({
    String? filtro,
    int limit = 120,
    int offset = 0,
    LiminarPacientesListagemOrdem ordem = LiminarPacientesListagemOrdem.atualizacaoRecente,
  }) async {
    final q = filtro?.trim() ?? '';
    if (q.isNotEmpty) {
      const tetoBusca = 600;
      final full = await buscarPacientesLiminar(q, limit: tetoBusca);
      ordenarLiminarPacientesInPlace(full, ordem);
      if (offset >= full.length) return [];
      final end = offset + limit;
      if (end >= full.length) return full.sublist(offset);
      return full.sublist(offset, end);
    }

    final (String col, bool asc) = switch (ordem) {
      LiminarPacientesListagemOrdem.nomeAZ => ('nome_completo', true),
      LiminarPacientesListagemOrdem.nomeZA => ('nome_completo', false),
      LiminarPacientesListagemOrdem.atualizacaoRecente => ('updated_at', false),
    };
    final start = offset;
    final endInclusive = offset + limit - 1;
    final r = await _c.from(_tPac).select().order(col, ascending: asc).range(start, endInclusive);
    final list = r as List<dynamic>;
    return list.map((e) => liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(e as Map))).toList();
  }

  @override
  Future<List<LiminarPaciente>> carregarUniversoPacientesLiminar(String? filtroTexto) async {
    final q = filtroTexto?.trim() ?? '';
    if (q.isNotEmpty) {
      return buscarPacientesLiminar(q, limit: 20000);
    }
    final rows = await _selectAllRowsPaged((start, end) async {
      final r = await _c
          .from(_tPac)
          .select()
          .order('updated_at', ascending: false)
          .range(start, end);
      return r as List<dynamic>;
    });
    return rows.map(liminarPacienteFromSupabaseRow).toList();
  }

  @override
  Future<LiminarPacientesKpiResumo> carregarResumoKpiPacientesLiminar(
    String? filtroBusca,
  ) async {
    final q = filtroBusca?.trim() ?? '';
    if (q.isNotEmpty) {
      final u = await buscarPacientesLiminar(q, limit: 20000);
      return LiminarPacientesKpiResumo.calcular(u);
    }
    final rows = await _selectAllRowsPaged((start, end) async {
      final r = await _c
          .from(_tPac)
          .select('id, sexo, data_nascimento, faixa_etaria_cadastro')
          .order('id', ascending: true)
          .range(start, end);
      return r as List<dynamic>;
    });
    final lean = rows.map(liminarPacienteKpiLeanFromSupabaseRow).toList();
    return LiminarPacientesKpiResumo.calcular(lean);
  }

  @override
  Future<LiminarPaciente?> pacienteLiminarPorId(String id) async {
    final ex = await _c.from(_tPac).select().eq('id', id).maybeSingle();
    if (ex == null) return null;
    return liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(ex as Map));
  }

  String _sqlDateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<LiminarPaciente> cadastrarPacienteLiminar({
    required String nomeCompleto,
    required String sexo,
    String? cpf,
    String? cns,
    DateTime? dataNascimento,
    FaixaEtariaLiminar? faixaSemDataNascimento,
  }) async {
    final nomeNorm = nomeTitleCase(nomeCompleto.trim());
    final cpfD = cpfApenasDigitos(cpf);
    final cnsD = cpfApenasDigitos(cns);
    if (cpfD.isNotEmpty && cpfD.length != 11) {
      throw ArgumentError('CPF deve ter exatamente 11 dígitos (000.000.000-00) ou fique em branco.');
    }
    if (cnsD.isNotEmpty && cnsD.length != 15) {
      throw ArgumentError('CNS deve ter exatamente 15 dígitos ou fique em branco.');
    }
    if (dataNascimento != null) {
      final dn = DateTime(dataNascimento.year, dataNascimento.month, dataNascimento.day);
      final hoje = DateTime.now();
      if (dn.isAfter(DateTime(hoje.year, hoje.month, hoje.day))) {
        throw ArgumentError('Data de nascimento não pode ser futura.');
      }
    }
    if (cpfD.length == 11) {
      final exist = await _c.from(_tPac).select().eq('cpf_digitos', cpfD).maybeSingle();
      if (exist != null) {
        throw LiminarPacienteDuplicadoException(
          liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(exist as Map)),
          campo: 'CPF',
        );
      }
    }
    if (cnsD.length == 15) {
      final exist = await _c.from(_tPac).select().eq('cns_digitos', cnsD).maybeSingle();
      if (exist != null) {
        throw LiminarPacienteDuplicadoException(
          liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(exist as Map)),
          campo: 'CNS',
        );
      }
    }
    final legenda = legendaCpfCnsPaciente(cpfDigitos: cpfD.isEmpty ? null : cpfD, cnsDigitos: cnsD.isEmpty ? null : cnsD);
    final rowPac = <String, dynamic>{
      'nome_completo': nomeNorm,
      'sexo': sexo,
      'cpf_digitos': cpfD.isEmpty ? null : cpfD,
      'cns_digitos': cnsD.isEmpty ? null : cnsD,
      'cpf_cns': _nullIfEmpty(legenda),
    };
    if (dataNascimento != null) {
      rowPac['data_nascimento'] = _sqlDateOnly(dataNascimento);
    } else if (faixaSemDataNascimento != null) {
      rowPac['faixa_etaria_cadastro'] = faixaSemDataNascimento.dbValue;
    }
    try {
      final ins = await _c.from(_tPac).insert(rowPac).select().single();
      return liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(ins as Map));
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        if (cpfD.length == 11) {
          final exist = await _c.from(_tPac).select().eq('cpf_digitos', cpfD).maybeSingle();
          if (exist != null) {
            throw LiminarPacienteDuplicadoException(
              liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(exist as Map)),
              campo: 'CPF',
            );
          }
        }
        if (cnsD.length == 15) {
          final exist = await _c.from(_tPac).select().eq('cns_digitos', cnsD).maybeSingle();
          if (exist != null) {
            throw LiminarPacienteDuplicadoException(
              liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(exist as Map)),
              campo: 'CNS',
            );
          }
        }
      }
      rethrow;
    }
  }

  @override
  Future<LiminarPaciente> atualizarDemografiaPacienteLiminar({
    required String pacienteId,
    DateTime? dataNascimento,
    bool limparDataNascimento = false,
    FaixaEtariaLiminar? faixaSemDataNascimento,
    bool limparFaixaSemDataNascimento = false,
  }) async {
    final patch = <String, dynamic>{};
    if (limparDataNascimento) {
      patch['data_nascimento'] = null;
    } else if (dataNascimento != null) {
      final dn = DateTime(dataNascimento.year, dataNascimento.month, dataNascimento.day);
      final hoje = DateTime.now();
      if (dn.isAfter(DateTime(hoje.year, hoje.month, hoje.day))) {
        throw ArgumentError('Data de nascimento não pode ser futura.');
      }
      patch['data_nascimento'] = _sqlDateOnly(dn);
      patch['faixa_etaria_cadastro'] = null;
    }
    if (limparFaixaSemDataNascimento) {
      patch['faixa_etaria_cadastro'] = null;
    } else if (faixaSemDataNascimento != null) {
      patch['faixa_etaria_cadastro'] = faixaSemDataNascimento.dbValue;
    }
    if (patch.isEmpty) {
      final cur = await pacienteLiminarPorId(pacienteId);
      if (cur == null) throw StateError('Paciente não encontrado');
      return cur;
    }
    await _c.from(_tPac).update(patch).eq('id', pacienteId);
    final again = await pacienteLiminarPorId(pacienteId);
    if (again == null) throw StateError('Paciente não encontrado após atualização');
    _notify();
    return again;
  }

  @override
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
  }) async {
    final atual = await pacienteLiminarPorId(pacienteId);
    if (atual == null) throw StateError('Paciente não encontrado');

    final nomeNorm = nomeTitleCase(nomeCompleto.trim());
    final cpfD = cpfApenasDigitos(cpf);
    final cnsD = cpfApenasDigitos(cns);
    if (cpfD.isNotEmpty && cpfD.length != 11) {
      throw ArgumentError('CPF deve ter exatamente 11 dígitos ou fique em branco.');
    }
    if (cnsD.isNotEmpty && cnsD.length != 15) {
      throw ArgumentError('CNS deve ter exatamente 15 dígitos ou fique em branco.');
    }

    if (cpfD.length == 11) {
      final exist = await _c.from(_tPac).select().eq('cpf_digitos', cpfD).maybeSingle();
      if (exist != null && (exist['id']?.toString() ?? '') != pacienteId) {
        throw LiminarPacienteDuplicadoException(
          liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(exist as Map)),
          campo: 'CPF',
        );
      }
    }
    if (cnsD.length == 15) {
      final exist = await _c.from(_tPac).select().eq('cns_digitos', cnsD).maybeSingle();
      if (exist != null && (exist['id']?.toString() ?? '') != pacienteId) {
        throw LiminarPacienteDuplicadoException(
          liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(exist as Map)),
          campo: 'CNS',
        );
      }
    }

    final legenda = legendaCpfCnsPaciente(
      cpfDigitos: cpfD.isEmpty ? null : cpfD,
      cnsDigitos: cnsD.isEmpty ? null : cnsD,
    );
    final patch = <String, dynamic>{
      'nome_completo': nomeNorm,
      'sexo': sexo,
      'cpf_digitos': cpfD.isEmpty ? null : cpfD,
      'cns_digitos': cnsD.isEmpty ? null : cnsD,
      'cpf_cns': _nullIfEmpty(legenda),
    };

    if (limparDataNascimento) {
      patch['data_nascimento'] = null;
    } else if (dataNascimento != null) {
      final dn = DateTime(dataNascimento.year, dataNascimento.month, dataNascimento.day);
      final hoje = DateTime.now();
      if (dn.isAfter(DateTime(hoje.year, hoje.month, hoje.day))) {
        throw ArgumentError('Data de nascimento não pode ser futura.');
      }
      patch['data_nascimento'] = _sqlDateOnly(dn);
      patch['faixa_etaria_cadastro'] = null;
    }
    if (limparFaixaSemDataNascimento) {
      patch['faixa_etaria_cadastro'] = null;
    } else if (faixaSemDataNascimento != null) {
      patch['faixa_etaria_cadastro'] = faixaSemDataNascimento.dbValue;
    }

    try {
      await _c.from(_tPac).update(patch).eq('id', pacienteId);
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        if (cpfD.length == 11) {
          final exist = await _c.from(_tPac).select().eq('cpf_digitos', cpfD).maybeSingle();
          if (exist != null && (exist['id']?.toString() ?? '') != pacienteId) {
            throw LiminarPacienteDuplicadoException(
              liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(exist as Map)),
              campo: 'CPF',
            );
          }
        }
        if (cnsD.length == 15) {
          final exist = await _c.from(_tPac).select().eq('cns_digitos', cnsD).maybeSingle();
          if (exist != null && (exist['id']?.toString() ?? '') != pacienteId) {
            throw LiminarPacienteDuplicadoException(
              liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(exist as Map)),
              campo: 'CNS',
            );
          }
        }
      }
      rethrow;
    }

    await _c.from(_tLim).update({
      'nome_paciente': nomeNorm,
      'sexo_paciente': sexo,
      'cpf_cns': _nullIfEmpty(legenda),
    }).eq('paciente_id', pacienteId);

    await _reloadFromDb();
    _notify();
    final again = await pacienteLiminarPorId(pacienteId);
    if (again == null) throw StateError('Paciente não encontrado após atualização');
    return again;
  }

  @override
  Future<List<Liminar>> liminaresPorPaciente(String pacienteId) async {
    final rows = await _selectAllRowsPaged((start, end) async {
      final r = await _c
          .from(_tLim)
          .select()
          .eq('paciente_id', pacienteId)
          .order('data_recebimento', ascending: false)
          .range(start, end);
      return r as List<dynamic>;
    });
    return rows
        .map((e) => liminarFromSupabaseRow(e))
        .toList();
  }

  @override
  Future<String> criarLiminar(
    LiminarCadastroDto dto, {
    String operadorNome = 'Usuário',
    String? operadorId,
  }) async {
    final ids = dto.pacientesTodosIdsOrdenados;
    if (ids.isEmpty) {
      throw StateError('Informe ao menos um paciente.');
    }
    final pacRow = await _c.from(_tPac).select().eq('id', ids.first).maybeSingle();
    if (pacRow == null) {
      throw StateError('Paciente não encontrado. Selecione ou cadastre o paciente novamente.');
    }
    final pac = liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(pacRow as Map));

    final pre = dto.categoriaRegistro == CategoriaRegistroLiminar.preliminar;
    final prazoComputado = pre
        ? null
        : calcularPrazoFinalPorClassificacao(
            dto.dataRecebimento,
            dto.prioridade,
            dto.prioridadeDpEstadual,
            prioridadeDpP0Horas: dto.prioridadeDpP0Horas,
          );

    final nomeLista =
        ids.length <= 1 ? pac.nomeCompleto.trim() : await _nomesPacientesListaOrdenada(ids);

    final protocoloReg = gerarProtocoloRegistroLiminar();
    final row = liminarCadastroToInsertRow(
      dto,
      prazoFinal: prazoComputado,
      historicoAutorNome: operadorNome,
      createdByUuid: operadorId,
      pacienteId: pac.id,
      nomePaciente: nomeLista,
      sexoPaciente: pac.sexo,
      cpfCns: legendaCpfCnsPaciente(
        cpfDigitos: pac.cpfDigitos,
        cnsDigitos: pac.cnsDigitos,
        legadoCpfCns: pac.cpfCns,
      ),
      protocoloRegistro: protocoloReg,
    );
    final ins = await _c.from(_tLim).insert(row).select('id').single();
    final id = ins['id']?.toString();
    if (id == null || id.isEmpty) {
      throw Exception('Resposta sem id ao cadastrar liminar.');
    }
    await _persistLinksPacientes(id, ids, dto.pacientesClassEtariaPorPacienteId);
    if (!pre && dto.notificarAssessorParaInicioFluxo) {
      final refFluxo = dto.processoJudicial.trim().isNotEmpty
          ? 'CNJ ${dto.processoJudicial.trim()}'
          : nomeLista;
      final fluxoRow = <String, dynamic>{
        'liminar_id': id,
        'tipo_badge': 'Fluxo',
        'titulo': 'Nova liminar — assessor jurídico',
        'mensagem':
            '$refFluxo: use Liminares para abrir o processo e registrar o recebimento.',
        'lido': false,
      };
      final aj = dto.assessorJuridicoId?.trim();
      if (aj != null && aj.isNotEmpty) {
        fluxoRow['usuario_destino_id'] = aj;
      }
      await _c.from(_tAlert).insert(fluxoRow);
    }
    final pastas = pastasAssessoramentoParaCadastroDto(dto);
    if (!pre) {
      final setoresAlerta = await listarSetoresLiminar(apenasAtivos: true);
      final refPastas =
          dto.processoJudicial.trim().isNotEmpty ? dto.processoJudicial.trim() : nomeLista;
      final idsFallback = await _usuarioIdsVisaoAmplaAlertasSisLiminar();
      final alertasPastas = liminarAlertasPastasAssessoramentoSupabaseRows(
        liminarId: id,
        refIdentificacaoLiminar: refPastas,
        nomePaciente: nomeLista,
        pastas: pastas,
        setores: setoresAlerta,
        dtoResumoObjeto: dto,
        assessorPastaDirecionadoUsuarioId: dto.assessorPastaDirecionadoUsuarioId,
        pastasDefinirAssessorDepois: dto.pastasDefinirAssessorDepois,
        usuarioIdsQuandoSemAssessorDirecionado: idsFallback,
      );
      if (alertasPastas.isNotEmpty) {
        await _c.from(_tAlert).insert(alertasPastas);
      }
    }
    await _reloadFromDb();
    _notify();
    return id;
  }

  @override
  Future<void> atualizarLiminarCadastro(
    String liminarId,
    LiminarCadastroDto dto, {
    required String editorNome,
    String? editorMatricula,
    List<HistoricoAlteracaoLiminar>? historicoAdicionalAntesDaEdicao,
  }) async {
    await _reloadLiminarRowIntoCache(liminarId);
    final l = getById(liminarId);
    if (l == null) {
      throw StateError('Liminar não encontrada.');
    }
    final pacRow = await _c.from(_tPac).select().eq('id', dto.pacienteId).maybeSingle();
    if (pacRow == null) {
      throw StateError('Paciente não encontrado. Selecione ou cadastre o paciente novamente.');
    }
    final pac = liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(pacRow as Map));

    final pre = dto.categoriaRegistro == CategoriaRegistroLiminar.preliminar;
    final prazo = pre
        ? null
        : calcularPrazoFinalPorClassificacao(
            dto.dataRecebimento,
            dto.prioridade,
            dto.prioridadeDpEstadual,
            prioridadeDpP0Horas: dto.prioridadeDpP0Horas,
          );
    final pastas = pastasAssessoramentoParaCadastroDto(dto);
    final refTrilha = l.registradoEm ?? l.dataRecebimento;
    final merged = mergeTrilhasAposEdicaoCadastro(
      atuais: l.fluxoPastas,
      pastasDesejadas: pastas,
      referenciaNovaPasta: refTrilha,
    );
    aplicarDirecionamentoAssessoresPastasCadastro(merged, dto);
    final agoraHist = DateTime.now();
    final df = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
    final mat = editorMatricula?.trim();
    final matTxt = (mat != null && mat.isNotEmpty) ? ' · mat. $mat' : '';
    final textoHist =
        'Edição de cadastro em ${df.format(agoraHist)} · ${editorNome.trim()}$matTxt';
    final novoHist = List<HistoricoAlteracaoLiminar>.from(l.historico);
    if (historicoAdicionalAntesDaEdicao != null && historicoAdicionalAntesDaEdicao.isNotEmpty) {
      novoHist.addAll(historicoAdicionalAntesDaEdicao);
    }
    final nomeLista = dto.pacientesTodosIdsOrdenados.length <= 1
        ? pac.nomeCompleto.trim()
        : await _nomesPacientesListaOrdenada(dto.pacientesTodosIdsOrdenados);

    novoHist.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agoraHist.millisecondsSinceEpoch}-edit',
        quando: agoraHist,
        usuario: editorNome.trim(),
        usuarioMatricula: (mat != null && mat.isNotEmpty) ? mat : null,
        campo: 'cadastro.edicao',
        valorAnterior: '—',
        valorNovo: textoHist,
        detalhes: historicoDetalhesSnapshotCadastroDto(
          dto,
          prazoFinal: prazo,
          nomePaciente: nomeLista,
        ),
      ),
    );

    final row = liminarCadastroToUpdateRow(
      dto,
      prazoFinal: prazo,
      pac: pac,
      nomePacienteLista: nomeLista,
      fluxoPastas: merged,
      historico: novoHist,
    );

    await _c.from(_tLim).update(row).eq('id', liminarId);
    await _persistLinksPacientes(
      liminarId,
      dto.pacientesTodosIdsOrdenados,
      dto.pacientesClassEtariaPorPacienteId,
    );
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> excluirLiminar(String id) async {
    try {
      // RPC SECURITY DEFINER: aplica as mesmas regras da RLS e remove a linha no servidor,
      // evitando falhas onde DELETE direto pelo PostgREST retorna 0 linhas mesmo para admin global.
      var excluida = false;
      try {
        final rpcRaw =
            await _c.rpc('liminar_excluir_se_permitido', params: {'p_id': id});
        excluida = _rpcRetornoBoolPositivo(rpcRaw);
      } catch (e) {
        if (_rpcLiminarExcluirAusenteOuIndisponivel(e)) {
          debugPrint('liminar_excluir_se_permitido não disponível, usando DELETE REST: $e');
        } else {
          rethrow;
        }
      }
      if (excluida) {
        await _atualizarCacheAposExclusaoLiminarServidor(id);
      } else {
        final res = await _c.from(_tLim).delete().eq('id', id).select('id');
        final deleted = List<dynamic>.from(res as List<dynamic>);
        if (deleted.isEmpty) {
          throw StateError(
            'A exclusão não foi aplicada no servidor (nenhuma linha removida). '
            'Liminares judiciais: só administrador do sistema pode excluir. '
            'Extrajudiciais: administrador ou quem cadastrou o registro.',
          );
        }
        await _atualizarCacheAposExclusaoLiminarServidor(id);
      }
    } catch (e) {
      if (!_deveTentarModoOffline(e)) rethrow;
      await _atualizarCacheAposExclusaoLiminarServidor(id);
      await liminaresOutboxEnqueue(LiminaresOutboxOp.liminarExcluir, {'id': id});
    }
    _notify();
  }

  @override
  Future<void> registrarCumprimento(RegistroCumprimentoDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) return;

    final agora = DateTime.now();
    final quem = dto.usuarioRegistroNome?.trim() ?? 'Sistema';

    if (l.fluxoPastas.isNotEmpty) {
      final n = dto.pastaNumero;
      if (n == null) {
        throw StateError(
          'Esta liminar possui pastas citadas. Registre o cumprimento em cada pasta (aba Fluxo e trâmites das pastas competentes).',
        );
      }
      LiminarTrilhaPasta? trilha;
      for (final t in l.fluxoPastas) {
        if (t.pasta.numero == n) {
          trilha = t;
          break;
        }
      }
      if (trilha == null) {
        throw StateError('Pasta $n não está citada nesta liminar.');
      }
      if (trilha.situacaoCumprimento == SituacaoGeralLiminar.cumprido) {
        throw StateError('O cumprimento desta pasta já foi registrado.');
      }

      trilha.situacaoCumprimento = SituacaoGeralLiminar.cumprido;
      trilha.cumprimentoRegistradoEm = dto.dataCumprimento;
      trilha.cumprimentoProtocoloResumo = dto.numeroProtocolo.trim();

      final todas =
          l.fluxoPastas.every((t) => t.situacaoCumprimento == SituacaoGeralLiminar.cumprido);
      final setoresPend = await listarSetoresLiminar(apenasAtivos: true);
      final pend = l.titulosPastasPendentesCumprimento(setoresPend);

      final novoHist = List<HistoricoAlteracaoLiminar>.from(l.historico)
        ..add(
          HistoricoAlteracaoLiminar(
            id: 'h-${agora.millisecondsSinceEpoch}-cp',
            quando: agora,
            usuario: quem,
            campo: 'cumprimento.pasta.$n',
            valorAnterior: '—',
            valorNovo: dto.numeroProtocolo.trim(),
            detalhes: historicoDetalhesCumprimento(dto),
          ),
        );

      final sitAg = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
      final patch = <String, dynamic>{
        'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
        'situacao_geral': sitAg.dbValue,
        'historico_json': historicoToJsonList(novoHist),
      };

      if (todas) {
        patch['data_protocolo_cumprimento'] = dto.dataCumprimento.toIso8601String();
        patch['tipo_cumprimento'] = dto.tipoCumprimento;
        patch['numero_protocolo'] = dto.numeroProtocolo;
        patch['observacoes_cumprimento'] = dto.observacoes;
        patch['status'] = StatusLiminar.cumprida.dbValue;
        patch['andamento'] =
            'Cumprida em todas as pastas citadas (${dto.dataCumprimento.day}/${dto.dataCumprimento.month}/${dto.dataCumprimento.year})';
        patch['situacao_atual'] = 'Cumprimento protocolado (todas as pastas)';
      } else {
        patch['status'] = StatusLiminar.emCumprimento.dbValue;
        patch['andamento'] =
            'Cumprida parcialmente — pendente: ${pend.join(', ')}';
        patch['situacao_atual'] =
            'Cumprida parcialmente — aguardando: ${pend.join(', ')}';
      }

      await _c.from(_tLim).update(patch).eq('id', dto.liminarId);
      await _reloadFromDb();
      _notify();
      return;
    }

    final novoHist = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..add(
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}',
          quando: agora,
          usuario: quem,
          campo: 'cumprimento',
          valorAnterior: '-',
          valorNovo: dto.numeroProtocolo,
          detalhes: historicoDetalhesCumprimento(dto),
        ),
      );

    for (final t in l.fluxoPastas) {
      t.situacaoCumprimento = SituacaoGeralLiminar.cumprido;
    }
    final sitAg = l.fluxoPastas.isEmpty
        ? SituacaoGeralLiminar.cumprido
        : situacaoGeralAgregadaDasPastas(l.fluxoPastas);

    await _c.from(_tLim).update({
      'data_protocolo_cumprimento': dto.dataCumprimento.toIso8601String(),
      'tipo_cumprimento': dto.tipoCumprimento,
      'numero_protocolo': dto.numeroProtocolo,
      'observacoes_cumprimento': dto.observacoes,
      'situacao_geral': sitAg.dbValue,
      if (l.fluxoPastas.isNotEmpty) 'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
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
    final set = <String>{};
    for (final e in _items) {
      if (e.especialidade.trim().isNotEmpty && e.especialidade != '—') {
        set.add(e.especialidade);
      }
      for (final i in e.atendimentoItens) {
        if (i.tipo == LiminarAtendimentoTipo.consulta &&
            (i.especialidadeNome?.isNotEmpty ?? false)) {
          set.add(i.especialidadeNome!);
        }
      }
    }
    return set.toList()..sort();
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

  @override
  Future<List<LiminarComarcaTjmt>> listarComarcasTjMt() async {
    try {
      final res = await _c.from(_tComTjmt).select().order('sort_order', ascending: true);
      final list = res as List<dynamic>;
      if (list.isEmpty) return comarcasTjmtMock();
      return list
          .map((e) => comarcaTjmtFromRow(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      // Tabela inexistente, RLS, rede ou migração não aplicada — lista local (mesma ordem TJMT).
      return comarcasTjmtMock();
    }
  }

  List<LiminarVaraTjmt> _varasTjmtFallbackLocal(String comarcaId, {int? codigoTjmt}) {
    if (codigoTjmt != null) {
      final fromCodigo = varasTjmtMockParaComarcaComId(comarcaId, codigoTjmt);
      if (fromCodigo.isNotEmpty) return fromCodigo;
    }
    return varasTjmtMockParaComarca(comarcaId);
  }

  @override
  Future<List<LiminarVaraTjmt>> listarVarasTjMtPorComarca(
    String comarcaId, {
    int? codigoTjmt,
  }) async {
    if (comarcaId.isEmpty) return [];
    try {
      final res = await _c
          .from(_tVaraTjmt)
          .select()
          .eq('comarca_id', comarcaId)
          .order('sort_order', ascending: true);
      final list = res as List<dynamic>;
      final out =
          list.map((e) => varaTjmtFromRow(Map<String, dynamic>.from(e as Map))).toList();
      if (out.isNotEmpty) return out;
    } catch (_) {}
    return _varasTjmtFallbackLocal(comarcaId, codigoTjmt: codigoTjmt);
  }

  @override
  Future<Map<String, bool>> mapaComarcasTjmtTemVarasCadastradas({
    List<LiminarComarcaTjmt>? comarcas,
  }) async {
    final list = comarcas ?? await listarComarcasTjMt();
    final comVarasDb = <String>{};
    try {
      final res = await _c.from(_tVaraTjmt).select('comarca_id');
      for (final e in res as List<dynamic>) {
        final row = Map<String, dynamic>.from(e as Map);
        final id = row['comarca_id']?.toString();
        if (id != null && id.isNotEmpty) comVarasDb.add(id);
      }
    } catch (_) {}
    return {
      for (final c in list)
        c.id: comVarasDb.contains(c.id) ||
            varasTjmtMockParaComarca('tjmt-com-${c.codigo}').isNotEmpty,
    };
  }

  @override
  Future<LiminarComarcaTjmt> inserirComarcaTjmt({
    required int codigo,
    required String nome,
    required String categoria,
    int? sortOrder,
  }) async {
    final sort = sortOrder ?? codigo;
    final row = await _c.from(_tComTjmt).insert({
      'codigo': codigo,
      'nome': nome.trim(),
      'categoria': categoria,
      'sort_order': sort,
    }).select().single();
    _notify();
    return comarcaTjmtFromRow(Map<String, dynamic>.from(row as Map));
  }

  @override
  Future<LiminarComarcaTjmt> atualizarComarcaTjmt({
    required String id,
    required int codigo,
    required String nome,
    required String categoria,
    required int sortOrder,
  }) async {
    final row = await _c.from(_tComTjmt).update({
      'codigo': codigo,
      'nome': nome.trim(),
      'categoria': categoria,
      'sort_order': sortOrder,
    }).eq('id', id).select().single();
    _notify();
    return comarcaTjmtFromRow(Map<String, dynamic>.from(row as Map));
  }

  @override
  Future<LiminarComarcaTjmt> atualizarCoordenadasComarcaTjmt({
    required String id,
    double? latitude,
    double? longitude,
  }) async {
    final row = await _c.from(_tComTjmt).update({
      'latitude': latitude,
      'longitude': longitude,
    }).eq('id', id).select().single();
    _notify();
    return comarcaTjmtFromRow(Map<String, dynamic>.from(row as Map));
  }

  @override
  Future<void> excluirComarcaTjmt(String id) async {
    await _c.from(_tComTjmt).delete().eq('id', id);
    _notify();
  }

  String? _tjmtTextoOpcional(String? s) {
    final t = s?.trim();
    if (t == null || t.isEmpty) return null;
    return t;
  }

  @override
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
  }) async {
    final row = await _c.from(_tVaraTjmt).insert({
      'comarca_id': comarcaId,
      'nome': nome.trim(),
      'sort_order': sortOrder,
      'endereco': _tjmtTextoOpcional(endereco),
      'cidade_uf_cep': _tjmtTextoOpcional(cidadeUfCep),
      'telefones': _tjmtTextoOpcional(telefones),
      'email': _tjmtTextoOpcional(email),
      'horario_funcionamento': _tjmtTextoOpcional(horarioFuncionamento),
      'eh_plantao': ehPlantao,
      'latitude': latitude,
      'longitude': longitude,
    }).select().single();
    _notify();
    return varaTjmtFromRow(Map<String, dynamic>.from(row as Map));
  }

  @override
  Future<LiminarVaraTjmt> atualizarVaraTjmt(LiminarVaraTjmt vara) async {
    final row = await _c.from(_tVaraTjmt).update({
      'comarca_id': vara.comarcaId,
      'nome': vara.nome.trim(),
      'sort_order': vara.sortOrder,
      'endereco': _tjmtTextoOpcional(vara.endereco),
      'cidade_uf_cep': _tjmtTextoOpcional(vara.cidadeUfCep),
      'telefones': _tjmtTextoOpcional(vara.telefones),
      'email': _tjmtTextoOpcional(vara.email),
      'horario_funcionamento': _tjmtTextoOpcional(vara.horarioFuncionamento),
      'eh_plantao': vara.ehPlantao,
      'latitude': vara.latitude,
      'longitude': vara.longitude,
    }).eq('id', vara.id).select().single();
    _notify();
    return varaTjmtFromRow(Map<String, dynamic>.from(row as Map));
  }

  @override
  Future<void> excluirVaraTjmt({
    required String comarcaId,
    required String varaId,
  }) async {
    await _c.from(_tVaraTjmt).delete().eq('id', varaId).eq('comarca_id', comarcaId);
    _notify();
  }

  bool _mesmaComarcaVaraTexto(Liminar l, String comarcaRotulo, String varaNome) {
    return l.comarca.trim() == comarcaRotulo.trim() &&
        l.vara.trim() == varaNome.trim();
  }

  @override
  int contarLiminaresComComarcaVaraTexto({
    required String comarcaRotulo,
    required String varaNome,
  }) {
    var n = 0;
    for (final l in all) {
      if (_mesmaComarcaVaraTexto(l, comarcaRotulo, varaNome)) n++;
    }
    return n;
  }

  @override
  List<LiminarContagemPorComarcaVara> contagemLiminaresAgrupadaComarcaVara() {
    final map = <String, int>{};
    for (final l in all) {
      final c = l.comarca.trim();
      final v = l.vara.trim();
      if (c.isEmpty && v.isEmpty) continue;
      final k = '$c\x00$v';
      map[k] = (map[k] ?? 0) + 1;
    }
    final out = <LiminarContagemPorComarcaVara>[];
    for (final e in map.entries) {
      final parts = e.key.split('\x00');
      out.add(LiminarContagemPorComarcaVara(
        comarca: parts[0],
        vara: parts.length > 1 ? parts[1] : '',
        total: e.value,
      ));
    }
    out.sort((a, b) => b.total.compareTo(a.total));
    return out;
  }

  @override
  Future<int> propagarRenomeacaoComarcaEmLiminares({
    required String rotuloAnterior,
    required String rotuloNovo,
  }) async {
    final a = rotuloAnterior.trim();
    final b = rotuloNovo.trim();
    if (a.isEmpty || b.isEmpty || a == b) return 0;
    final nAntes = all.where((l) => l.comarca.trim() == a).length;
    if (nAntes == 0) return 0;
    await _c.from(_tLim).update({'comarca': b}).eq('comarca', a);
    await _reloadFromDb();
    _notify();
    return nAntes;
  }

  @override
  Future<int> propagarRenomeacaoVaraEmLiminares({
    required String comarcaRotulo,
    required String nomeVaraAnterior,
    required String nomeVaraNovo,
  }) async {
    final c = comarcaRotulo.trim();
    final va = nomeVaraAnterior.trim();
    final vn = nomeVaraNovo.trim();
    if (c.isEmpty || va.isEmpty || vn.isEmpty || va == vn) return 0;
    final nAntes = contarLiminaresComComarcaVaraTexto(
      comarcaRotulo: c,
      varaNome: va,
    );
    if (nAntes == 0) return 0;
    await _c
        .from(_tLim)
        .update({'vara': vn})
        .eq('comarca', c)
        .eq('vara', va);
    await _reloadFromDb();
    _notify();
    return nAntes;
  }

  @override
  Future<void> redistribuirAssessorJuridicoLiminar({
    required String liminarId,
    required String novoAssessorId,
    required String novoAssessorNome,
    required String operadorNome,
    String? operadorMatricula,
    String? observacao,
  }) async {
    final nid = novoAssessorId.trim();
    final nnome = novoAssessorNome.trim();
    if (nid.isEmpty || nnome.isEmpty) {
      throw StateError('Assessor de destino obrigatório.');
    }
    await _reloadLiminarRowIntoCache(liminarId);
    final l = getById(liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final anteriorId = l.assessorJuridicoId.trim();
    final anteriorNome = l.assessorJuridicoNome.trim();
    if (nid == anteriorId) {
      throw StateError('O assessor selecionado já está vinculado a esta liminar.');
    }
    final agora = DateTime.now();
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico);
    final obs = observacao?.trim();
    novos.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agora.millisecondsSinceEpoch}-assr',
        quando: agora,
        usuario: operadorNome.trim(),
        usuarioMatricula: () {
          final m = operadorMatricula?.trim();
          if (m == null || m.isEmpty) return null;
          return m;
        }(),
        campo: 'assessor_juridico.redistribuicao',
        valorAnterior: anteriorNome.isEmpty
            ? '—'
            : (anteriorId.isEmpty
                ? anteriorNome
                : '$anteriorNome (id $anteriorId)'),
        valorNovo: '$nnome (id $nid)',
        detalhes: (obs != null && obs.isNotEmpty)
            ? [HistoricoDetalheItem(rotulo: 'Observação', valor: obs)]
            : const [],
      ),
    );
    await _c.from(_tLim).update({
      'assessor_juridico_id': nid,
      'assessor_juridico_nome': nnome,
      'historico_json': historicoToJsonList(novos),
    }).eq('id', liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> atualizarTecnicoResponsavelSetorLiminar({
    required String liminarId,
    required String novoTecnicoId,
    required String novoTecnicoNome,
    required String operadorNome,
    String? operadorMatricula,
    String? observacao,
  }) async {
    final nid = novoTecnicoId.trim();
    final nnome = novoTecnicoNome.trim();
    if (nid.isEmpty || nnome.isEmpty) {
      throw StateError('Técnico responsável de destino obrigatório.');
    }
    await _reloadLiminarRowIntoCache(liminarId);
    final l = getById(liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final anteriorId = (l.tecnicoResponsavelId ?? '').trim();
    final anteriorNome = (l.tecnicoResponsavelNome ?? '').trim();
    if (nid == anteriorId) {
      throw StateError('O técnico selecionado já está vinculado a esta liminar.');
    }
    final agora = DateTime.now();
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico);
    final obs = observacao?.trim();
    novos.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agora.millisecondsSinceEpoch}-tecr',
        quando: agora,
        usuario: operadorNome.trim(),
        usuarioMatricula: () {
          final m = operadorMatricula?.trim();
          if (m == null || m.isEmpty) return null;
          return m;
        }(),
        campo: 'tecnico_responsavel.setor.designacao',
        valorAnterior: anteriorNome.isEmpty
            ? '—'
            : (anteriorId.isEmpty
                ? anteriorNome
                : '$anteriorNome (id $anteriorId)'),
        valorNovo: '$nnome (id $nid)',
        detalhes: (obs != null && obs.isNotEmpty)
            ? [HistoricoDetalheItem(rotulo: 'Observação', valor: obs)]
            : const [],
      ),
    );
    await _c.from(_tLim).update({
      'tecnico_responsavel_id': nid,
      'tecnico_responsavel_nome': nnome,
      'historico_json': historicoToJsonList(novos),
    }).eq('id', liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<List<LiminarRepresentante>> listarRepresentantesLiminar({
    String? filtro,
    int limit = 300,
  }) async {
    try {
      final res = await _c
          .from(_tRep)
          .select('id,nome')
          .order('nome', ascending: true)
          .limit(limit.clamp(1, 2000));
      final list = res as List<dynamic>;
      var out = list
          .map((e) {
            final row = Map<String, dynamic>.from(e as Map);
            return LiminarRepresentante(
              id: row['id']?.toString() ?? '',
              nome: row['nome']?.toString() ?? '',
            );
          })
          .where((r) => r.id.isNotEmpty && r.nome.isNotEmpty)
          .toList();
      final f = filtro?.trim().toLowerCase();
      if (f != null && f.isNotEmpty) {
        out = out.where((r) => r.nome.toLowerCase().contains(f)).toList();
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  @override
  Future<String> obterOuCadastrarRepresentanteLiminar(String nomeBruto) async {
    final norm = nomeTitleCase(nomeBruto.trim());
    if (norm.isEmpty) {
      throw ArgumentError('Nome do representante vazio.');
    }
    final res = await _c.rpc(
      'fn_liminar_representante_obter_ou_inserir',
      params: {'p_nome': norm},
    );
    final s = res?.toString().trim();
    if (s == null || s.isEmpty) {
      throw StateError('Não foi possível gravar o representante.');
    }
    return s;
  }

  @override
  Future<List<LiminarSetor>> listarSetoresLiminar({bool apenasAtivos = true}) async {
    try {
      final res = apenasAtivos
          ? await _c
              .from(_tSetor)
              .select()
              .eq('ativo', true)
              .order('sort_order', ascending: true)
              .order('sigla', ascending: true)
          : await _c
              .from(_tSetor)
              .select()
              .order('sort_order', ascending: true)
              .order('sigla', ascending: true);
      final list = res as List<dynamic>;
      return list
          .map((e) => liminarSetorFromSupabaseRow(Map<String, dynamic>.from(e as Map)))
          .where((s) => s.id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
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
  }) async {
    final row = <String, dynamic>{
      'sigla': sigla.trim(),
      'descricao': descricao.trim(),
      'competencias': competencias.trim(),
      'ativo': ativo,
      'sort_order': sortOrder,
    };
    final c = categoria?.trim();
    if (c != null && c.isNotEmpty) row['categoria'] = c;
    final ap = assessoramentoPasta;
    row['assessoramento_pasta'] =
        (ap != null && ap >= 1 && ap <= 5) ? ap : null;
    final ass = (assessoresPastaUsuarioIds ?? const <String>[])
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final resp = (responsaveisSetorUsuarioIds ?? const <String>[])
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    row['assessores_pasta_usuario_ids'] = _jsonbListaUuid(ass);
    row['responsaveis_setor_usuario_ids'] = _jsonbListaUuid(resp);
    row['assessor_pasta_usuario_id'] = ass.isEmpty ? null : ass.first;
    row['responsavel_setor_usuario_id'] = resp.isEmpty ? null : resp.first;
    final arn = assessorPastaContatoNome?.trim();
    row['assessor_responsavel_nome'] =
        (arn == null || arn.isEmpty) ? null : arn;
    final are = assessorPastaContatoEmail?.trim();
    row['assessor_responsavel_email'] =
        (are == null || are.isEmpty) ? null : are;
    row['subpastas_json'] = liminarSetorSubpastasToJsonMap(
      assessoramento: subpastasAssessoramento,
      setor: subpastasSetor,
    );
    try {
      // Sem `.select()` após insert: no web o cliente Supabase costumava não completar o Future
      // com `insert(…).select().single()` mesmo com a linha criada no Postgres.
      await _c.from(_tSetor).insert(row);
    } on PostgrestException catch (e) {
      throw Exception(_mensagemErroLiminarSetorSupabase(e));
    }
  }

  @override
  Future<void> atualizarLiminarSetor(LiminarSetor setor) async {
    final row = <String, dynamic>{
      'sigla': setor.sigla.trim(),
      'descricao': setor.descricao.trim(),
      'competencias': setor.competencias.trim(),
      'ativo': setor.ativo,
      'sort_order': setor.sortOrder,
    };
    final c = setor.categoria?.trim();
    row['categoria'] = (c == null || c.isEmpty) ? null : c;
    final ap = setor.assessoramentoPasta;
    row['assessoramento_pasta'] =
        (ap != null && ap >= 1 && ap <= 5) ? ap : null;
    final ass = setor.assessoresPastaUsuarioIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final resp = setor.responsaveisSetorUsuarioIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    row['assessores_pasta_usuario_ids'] = _jsonbListaUuid(ass);
    row['responsaveis_setor_usuario_ids'] = _jsonbListaUuid(resp);
    row['assessor_pasta_usuario_id'] = ass.isEmpty ? null : ass.first;
    row['responsavel_setor_usuario_id'] = resp.isEmpty ? null : resp.first;
    final arn = setor.assessorPastaContatoNome?.trim();
    row['assessor_responsavel_nome'] =
        (arn == null || arn.isEmpty) ? null : arn;
    final are = setor.assessorPastaContatoEmail?.trim();
    row['assessor_responsavel_email'] =
        (are == null || are.isEmpty) ? null : are;
    row['subpastas_json'] = liminarSetorSubpastasToJsonMap(
      assessoramento: setor.subpastasAssessoramento,
      setor: setor.subpastasSetor,
    );
    try {
      // Sem `.select()` após update: em alguns ambientes web o cliente aguardava o corpo indefinidamente
      // mesmo com a linha já gravada no Postgres — o modal ficava em loading.
      await _c.from(_tSetor).update(row).eq('id', setor.id);
    } on PostgrestException catch (e) {
      throw Exception(_mensagemErroLiminarSetorSupabase(e));
    }
  }

  @override
  Future<void> toggleAtivoLiminarSetor(String setorId, {required bool ativo}) async {
    try {
      await _c.from(_tSetor).update({'ativo': ativo}).eq('id', setorId.trim());
    } on PostgrestException catch (e) {
      throw Exception(_mensagemErroLiminarSetorSupabase(e));
    }
  }

  @override
  int contarLiminaresComSetorId(String setorId) {
    final sid = setorId.trim();
    if (sid.isEmpty) return 0;
    return _items.where((l) => l.setorCompetenteId?.trim() == sid).length;
  }

  @override
  Future<void> excluirLiminarSetor(String setorId) async {
    final id = setorId.trim();
    if (id.isEmpty) return;
    final row = await _c.from(_tSetor).select().eq('id', id).maybeSingle();
    if (row == null) return;
    final map = Map<String, dynamic>.from(row as Map);
    final setor = liminarSetorFromSupabaseRow(map);
    if (setor.assessoramentoPasta != null) {
      throw Exception(
        'Setores vinculados a uma pasta de assessoramento não podem ser excluídos.',
      );
    }
    final vinculadas = contarLiminaresComSetorId(id);
    if (vinculadas > 0) {
      throw Exception(
        'Não é possível excluir: $vinculadas liminar(es) vinculada(s) a este setor.',
      );
    }
    try {
      await _c.from(_tSetor).delete().eq('id', id);
    } on PostgrestException catch (e) {
      throw Exception(_mensagemErroLiminarSetorSupabase(e));
    }
  }

  @override
  Future<void> registrarAberturaFluxoSeAplicavel(
    String liminarId, {
    String? usuarioId,
    required String usuarioNome,
    String? setorOperadorCompetenteId,
    SisLiminarPerfilOperador? perfilOperadorLiminar,
  }) async {
    await _reloadLiminarRowIntoCache(liminarId);
    final l = getById(liminarId);
    if (l == null) return;
    final agora = DateTime.now().toUtc();
    final patch = <String, dynamic>{};
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico);
    var mudouFluxoPastas = false;

    final uid = usuarioId?.trim();
    final aid = l.assessorJuridicoId.trim();
    if (uid != null &&
        uid.isNotEmpty &&
        uid == aid &&
        l.enviadaAssessorEm != null &&
        l.dataRecebimentoAssessor == null) {
      patch['data_recebimento_assessor'] = agora.toIso8601String();
      novos.add(
        HistoricoAlteracaoLiminar(
          id: 'h-${DateTime.now().millisecondsSinceEpoch}-ass',
          quando: agora,
          usuario: usuarioNome,
          campo: 'fluxo.abertura_assessor',
          valorAnterior: '—',
          valorNovo: 'Recebimento pelo assessor registrado ao abrir o processo',
        ),
      );
    }

    final sop = setorOperadorCompetenteId?.trim();
    final sid = l.setorCompetenteId?.trim();
    if (sop != null &&
        sid != null &&
        sop == sid &&
        l.dataEncaminhamentoSetor != null &&
        l.setorRecebeuEncaminhamentoEm == null) {
      patch['setor_recebeu_encaminhamento_em'] = agora.toIso8601String();
      novos.add(
        HistoricoAlteracaoLiminar(
          id: 'h-${DateTime.now().millisecondsSinceEpoch}-set',
          quando: agora,
          usuario: usuarioNome,
          campo: 'fluxo.abertura_setor',
          valorAnterior: '—',
          valorNovo: 'Recebimento pelo setor competente registrado ao abrir',
        ),
      );
    }

    final perfil = perfilOperadorLiminar ??
        await SisLiminarPerfilOperadorPrefs.getPerfil();
    List<LiminarSetor>? setoresFluxoCache;
    Future<List<LiminarSetor>> setoresParaFluxoPastas() async =>
        setoresFluxoCache ??= await listarSetoresLiminar(apenasAtivos: true);

    if (uid != null && uid.isNotEmpty) {
      final setoresLista = await setoresParaFluxoPastas();
      final leituras = registrarLeituraAssessorDaPastaPorUsuario(
        fluxoPastas: l.fluxoPastas,
        setores: setoresLista,
        usuarioId: uid,
        agora: agora,
      );
      if (leituras.isNotEmpty) {
        mudouFluxoPastas = true;
        for (final n in leituras) {
          var titulo = 'Pasta $n';
          for (final p in PastaAssessoramento.values) {
            if (p.numero == n) {
              titulo = p.tituloAmigavel;
              break;
            }
          }
          novos.add(
            HistoricoAlteracaoLiminar(
              id: 'h-${DateTime.now().millisecondsSinceEpoch}-assp$n',
              quando: agora,
              usuario: usuarioNome,
              campo: 'fluxo_pasta.$n.assessor_leu',
              valorAnterior: '—',
              valorNovo: 'Assessor da pasta registrou leitura ($titulo)',
            ),
          );
        }
      }
    }

    if ((perfil == SisLiminarPerfilOperador.responsavelSetor &&
            sop != null &&
            sop.isNotEmpty) ||
        (uid != null && uid.isNotEmpty)) {
      final setoresLista = await setoresParaFluxoPastas();
      final sopEff =
          perfil == SisLiminarPerfilOperador.responsavelSetor ? sop : null;
      final registros = registrarRecebimentoPastasPorResponsavelDoSetor(
        fluxoPastas: l.fluxoPastas,
        setores: setoresLista,
        usuarioId: uid,
        setorOperadorCompetenteId: sopEff,
        agora: agora,
      );
      if (registros.isNotEmpty) {
        mudouFluxoPastas = true;
        for (final r in registros) {
          final n = r.pastaNumero;
          novos.add(
            HistoricoAlteracaoLiminar(
              id: 'h-${DateTime.now().millisecondsSinceEpoch}-sr$n',
              quando: agora,
              usuario: usuarioNome,
              campo: 'fluxo_pasta.$n.setor_recebeu',
              valorAnterior: '—',
              valorNovo:
                  'Setor ${r.siglaSetor} registrou recebimento nesta pasta',
            ),
          );
        }
      }
    }

    if (mudouFluxoPastas) {
      patch['fluxo_pastas_json'] = fluxoPastasToJsonList(l.fluxoPastas);
      if (l.fluxoPastas.isNotEmpty) {
        patch['situacao_geral'] =
            situacaoGeralAgregadaDasPastas(l.fluxoPastas).dbValue;
      }
    }
    if (patch.isEmpty && novos.length == l.historico.length) return;
    patch['historico_json'] = historicoToJsonList(novos);
    await _c.from(_tLim).update(patch).eq('id', liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> assessorEncaminharAoSetorCompetente(AssessorEncaminharSetorDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) return;
    final agora = DateTime.now().toUtc();
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..add(
        HistoricoAlteracaoLiminar(
          id: 'h-${DateTime.now().millisecondsSinceEpoch}-enc',
          quando: agora,
          usuario: dto.usuarioNome,
          campo: 'fluxo.encaminhamento_setor',
          valorAnterior: '—',
          valorNovo:
              'Documento encaminhado ao setor · prazo ${dto.prazoDadoSetorDias} dia(s)',
        ),
      );
    await _c.from(_tLim).update({
      'documento_elaborado': dto.documentoElaborado.trim(),
      'data_encaminhamento_setor': agora.toIso8601String(),
      'prazo_dado_setor_dias': dto.prazoDadoSetorDias,
      'historico_json': historicoToJsonList(novos),
      'andamento': 'Encaminhado ao setor competente',
      'situacao_atual': 'Aguardando retorno do setor',
    }).eq('id', dto.liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> setorAtualizarFluxoMarcacao(SetorAtualizacaoFluxoDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) return;
    final agora = DateTime.now().toUtc();
    final par = classificacaoAposMarcador(l, dto.marcador);
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..add(
        HistoricoAlteracaoLiminar(
          id: 'h-${DateTime.now().millisecondsSinceEpoch}-marc',
          quando: agora,
          usuario: dto.usuarioNome,
          campo: 'fluxo.marcacao_setor',
          valorAnterior: '—',
          valorNovo: dto.marcador.labelPt,
        ),
      );

    var mudouFluxoPastasMarc = false;
    if (dto.situacaoCumprimentoPorPasta.isNotEmpty) {
      for (final e in dto.situacaoCumprimentoPorPasta.entries) {
        for (final t in l.fluxoPastas) {
          if (t.pasta.numero == e.key) {
            t.situacaoCumprimento = e.value;
            mudouFluxoPastasMarc = true;
            break;
          }
        }
      }
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    } else if (dto.situacaoGeralQuandoSemPastas != null) {
      l.situacaoGeral = dto.situacaoGeralQuandoSemPastas!;
    }

    final patch = <String, dynamic>{
      if (par.$1 != null) 'classificacao_status': par.$1!.dbValue,
      if (par.$2 != null) 'classificacao_situacao': par.$2!.dbValue,
      'situacao_geral': l.situacaoGeral.dbValue,
      'historico_json': historicoToJsonList(novos),
      'situacao_atual': 'Atualizado pelo setor · ${dto.marcador.labelPt}',
    };
    if (mudouFluxoPastasMarc) {
      patch['fluxo_pastas_json'] = fluxoPastasToJsonList(l.fluxoPastas);
    }
    if (dto.classificacaoSituacaoComplemento != null) {
      final t = dto.classificacaoSituacaoComplemento!.trim();
      patch['classificacao_situacao_complemento'] = t.isEmpty ? null : t;
    }
    if (dto.numeroProtocolo != null && dto.numeroProtocolo!.trim().isNotEmpty) {
      patch['numero_protocolo'] = dto.numeroProtocolo!.trim();
    }
    if (dto.dataProtocoloCumprimento != null) {
      patch['data_protocolo_cumprimento'] =
          dto.dataProtocoloCumprimento!.toUtc().toIso8601String();
      patch['status'] = StatusLiminar.cumprida.dbValue;
      patch['andamento'] = 'Cumprimento protocolado (setor)';
    }
    await _c.from(_tLim).update(patch).eq('id', dto.liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> registrarAcaoOperacionalTrilhaPasta(RegistroAcaoOperacionalTrilhaDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) return;
    LiminarTrilhaPasta? trilha;
    for (final t in l.fluxoPastas) {
      if (t.pasta.numero == dto.pastaNumero) {
        trilha = t;
        break;
      }
    }
    if (trilha == null) return;
    final agora = DateTime.now().toUtc();
    aplicarAcaoOperacionalTrilhaPasta(
      trilha,
      dto.acao,
      agora,
      textoManifestacaoCumprimentoParcial: dto.textoManifestacaoCumprimentoParcial,
    );
    if (l.fluxoPastas.isNotEmpty) {
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    }
    l.historico.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${DateTime.now().millisecondsSinceEpoch}-op',
        quando: agora,
        usuario: dto.usuarioNome,
        campo: 'fluxo.operacional_pasta_${dto.pastaNumero}',
        valorAnterior: '—',
        valorNovo: labelAcaoOperacional(dto.acao),
      ),
    );
    await _c.from(_tLim).update({
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
      'situacao_geral': l.situacaoGeral.dbValue,
      'historico_json': historicoToJsonList(l.historico),
      'situacao_atual':
          'Fluxo operacional · Pasta ${dto.pastaNumero} · ${labelAcaoOperacional(dto.acao)}',
    }).eq('id', dto.liminarId);
    if (dto.acao == AcaoOperacionalTrilhaPasta.vagaInformarAssessorDesfecho) {
      final fb = await _usuarioIdsVisaoAmplaAlertasSisLiminar();
      final destInf = destinatariosAlertaAssessorNaTrilhaOuFallback(
        trilha: trilha,
        usuarioIdsQuandoSemAssessorDirecionado: fb,
      );
      final rowsInf = liminarAlertasInformouAssessorPastaSupabaseRows(
        liminarId: l.id,
        trilha: trilha,
        processoSigadoc: l.processoSigadoc,
        nomePaciente: l.nomePaciente,
        destinatariosUsuarioIds: destInf,
      );
      if (rowsInf.isNotEmpty) {
        await _c.from(_tAlert).insert(rowsInf);
      }
    }
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> registrarComunicacaoTrilhaPasta(RegistroComunicacaoTrilhaDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) return;
    if (!registroComunicacaoTrilhaDtoTemConteudo(dto)) return;
    final textoPersistido = comunicacaoTrilhaTextoPersistido(dto);
    LiminarTrilhaPasta? trilha;
    for (final t in l.fluxoPastas) {
      if (t.pasta.numero == dto.pastaNumero) {
        trilha = t;
        break;
      }
    }
    if (trilha == null) return;
    final agora = DateTime.now().toUtc();
    final papel = dto.papel.trim().toLowerCase();
    final p = papel == 'setor' ? 'setor' : 'assessor';
    final nums =
        dto.numerosDocumento.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    trilha.comunicacaoLog.add(
      ComunicacaoTrilhaEntrada(
        quando: agora,
        papel: p,
        texto: textoPersistido,
        usuarioNome: dto.usuarioNome.trim(),
        documentoElaborado: dto.documentoElaborado?.trim(),
        situacao: dto.situacao?.trim(),
        numerosDocumento: nums,
        solicitadoProvidenciasSetor: dto.solicitadoProvidenciasSetor,
        liminarConcluida: dto.liminarConcluida,
        observacaoSetor: dto.observacaoSetor?.trim(),
        acompanhamentoPaciente: dto.acompanhamentoPaciente?.trim(),
      ),
    );
    if (p == 'setor' && dto.liminarConcluida != null) {
      trilha.situacaoCumprimento = dto.liminarConcluida!
          ? SituacaoGeralLiminar.cumprido
          : SituacaoGeralLiminar.emCumprimento;
    }
    if (l.fluxoPastas.isNotEmpty) {
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    }
    final resumoHist = textoPersistido.length > 80
        ? '${textoPersistido.substring(0, 80)}…'
        : textoPersistido;
    l.historico.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${DateTime.now().millisecondsSinceEpoch}-com',
        quando: agora,
        usuario: dto.usuarioNome.trim(),
        campo: 'fluxo.comunicacao_pasta_${dto.pastaNumero}',
        valorAnterior: '—',
        valorNovo: '${p == 'setor' ? 'Setor' : 'Assessor'}: $resumoHist',
        detalhes: historicoDetalhesComunicacaoTrilha(dto),
      ),
    );
    await _c.from(_tLim).update({
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
      'historico_json': historicoToJsonList(l.historico),
      'situacao_geral': l.situacaoGeral.dbValue,
      'situacao_atual': 'Comunicação · Pasta ${dto.pastaNumero} · ${p == 'setor' ? 'setor' : 'assessor'}',
    }).eq('id', dto.liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> enviarMensagemChatInternoLiminar(EnviarMensagemChatInternoLiminarDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) return;
    final tx = dto.texto.trim();
    if (tx.isEmpty) return;
    final agora = DateTime.now().toUtc();
    final m = LiminarMensagemChatInterno(
      id: 'chat-${DateTime.now().millisecondsSinceEpoch}',
      texto: tx,
      usuarioNome: dto.usuarioNome.trim(),
      usuarioMatricula: dto.usuarioMatricula.trim(),
      quando: agora,
      pastaNumero: dto.pastaNumero,
      papel: dto.papel,
    );
    l.chatInterno.add(m);
    l.historico.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${DateTime.now().millisecondsSinceEpoch}-chat',
        quando: agora,
        usuario: dto.usuarioNome.trim(),
        campo: 'chat.interno',
        valorAnterior: '—',
        valorNovo: '${dto.papel.labelPt} · Pasta ${dto.pastaNumero}',
        detalhes: historicoDetalhesChatInterno(
          pastaNumero: dto.pastaNumero,
          papelLabel: dto.papel.labelPt,
          mensagem: tx,
        ),
      ),
    );
    await _c.from(_tLim).update({
      'chat_interno_json': chatInternoToJsonList(l.chatInterno),
      'historico_json': historicoToJsonList(l.historico),
      'situacao_atual': 'Nova mensagem no chat interno',
    }).eq('id', dto.liminarId);
    await _reloadFromDb();
    _notify();
  }

  LiminarTrilhaPasta? _trilhaPorNumero(Liminar l, int pastaNumero) {
    for (final t in l.fluxoPastas) {
      if (t.pasta.numero == pastaNumero) return t;
    }
    return null;
  }

  @override
  Future<void> tramitarNotificarAssessorPasta(TramiteNotificarAssessorPastaDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _trilhaPorNumero(l, dto.pastaNumero);
    if (trilha == null) throw StateError('Pasta não citada nesta liminar.');
    if (trilha.tramiteSolicitacaoAoAssessorEm != null) {
      throw StateError('Esta pasta já foi encaminhada ao assessor. Use o trâmite atual.');
    }
    final agora = DateTime.now().toUtc();
    trilha.tramiteSolicitacaoAoAssessorEm = agora;
    trilha.tramitePendencia = 'assessor';
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..add(
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-tn',
          quando: agora,
          usuario: dto.usuarioNome.trim(),
          usuarioMatricula: dto.usuarioMatricula?.trim().isNotEmpty == true
              ? dto.usuarioMatricula!.trim()
              : null,
          campo: 'tramite.pasta.${dto.pastaNumero}.notificar_assessor',
          valorAnterior: '—',
          valorNovo: 'Solicitação registrada: assessor da pasta deve analisar e enviar ao setor responsável.',
          detalhes: historicoDetalhesTramiteNotificarAssessor(
            pastaNumero: dto.pastaNumero,
            tituloPasta: trilha.pasta.tituloAmigavel,
          ),
        ),
      );
    await _c.from(_tLim).update({
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
      'historico_json': historicoToJsonList(novos),
      'situacao_atual': 'Trâmite · Pasta ${dto.pastaNumero} · aguardando assessor',
    }).eq('id', dto.liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> tramitarAssessorEnviarAoSetor(TramiteAssessorEnviarSetorDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _trilhaPorNumero(l, dto.pastaNumero);
    if (trilha == null) throw StateError('Pasta não citada nesta liminar.');
    final agora = DateTime.now().toUtc();
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico);
    if (trilha.tramiteSolicitacaoAoAssessorEm == null) {
      trilha.tramiteSolicitacaoAoAssessorEm = agora;
      trilha.tramitePendencia = 'assessor';
      novos.add(
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-tn-auto',
          quando: agora,
          usuario: dto.usuarioNome.trim(),
          usuarioMatricula: dto.usuarioMatricula?.trim().isNotEmpty == true
              ? dto.usuarioMatricula!.trim()
              : null,
          campo: 'tramite.pasta.${dto.pastaNumero}.notificar_assessor',
          valorAnterior: '—',
          valorNovo:
              'Trâmite iniciado automaticamente ao enviar ao setor (passo único).',
          detalhes: historicoDetalhesTramiteNotificarAssessor(
            pastaNumero: dto.pastaNumero,
            tituloPasta: trilha.pasta.tituloAmigavel,
          ),
        ),
      );
    }
    if (trilha.tramitePendencia != 'assessor') {
      throw StateError('Não há pendência para o assessor nesta pasta neste momento.');
    }
    final proc = dto.processoRef.trim();
    final sit = dto.situacaoProcesso.trim();
    final obs = dto.observacao.trim();
    if (proc.isEmpty && sit.isEmpty && obs.isEmpty) {
      throw StateError('Preencha processo, situação do processo ou observação.');
    }
    final setores = await listarSetoresLiminar(apenasAtivos: true);
    LiminarSetor? setorPasta;
    for (final s in setores) {
      if (s.ativo && s.assessoramentoPasta == dto.pastaNumero) {
        setorPasta = s;
        break;
      }
    }
    final respCad = setorPasta?.responsaveisSetorUsuarioIds ?? const <String>[];
    final destino = resolverDestinoEnvioAssessorAoSetor(
      responsaveisCadastradosIds: respCad,
      pedidoVisivelTodoSetor: dto.enviarVisivelTodoSetor,
      pedidoDestinatariosIds: dto.destinatariosResponsavelUsuarioIds,
    );
    final nomesHist = <String>[];
    if (!destino.visivelTodos) {
      for (final id in destino.destinatarioIds) {
        var nome = id;
        final pedIds = dto.destinatariosResponsavelUsuarioIds;
        final pedNomes = dto.destinatariosResponsavelNomes;
        for (var i = 0; i < pedIds.length; i++) {
          if (pedIds[i].trim() == id &&
              i < pedNomes.length &&
              pedNomes[i].trim().isNotEmpty) {
            nome = pedNomes[i].trim();
            break;
          }
        }
        nomesHist.add(nome);
      }
    }
    trilha.tramiteUltimoEnvioVisivelTodosSetor = destino.visivelTodos;
    trilha.tramiteUltimoEnvioDestinatariosResponsavelIds.clear();
    trilha.tramiteUltimoEnvioDestinatariosResponsavelIds
        .addAll(destino.destinatarioIds);
    trilha.tramiteProcessoRef = proc;
    trilha.tramiteSituacaoProcesso = sit;
    trilha.tramiteObservacaoAssessor = obs;
    trilha.tramiteUltimoEnvioAoSetorEm = agora;
    trilha.tramitePendencia = 'setor';
    trilha.encaminhouAoSetorEm ??= agora;
    trilha.setorRecebeuEm ??= agora;
    final sesNorm = normalizarProcessoSesPro(proc);
    if (sesNorm != null && sesNorm.isNotEmpty) {
      trilha.processoSesProPasta = sesNorm;
    } else if (proc.isNotEmpty) {
      trilha.processoSesProPasta = proc;
    }
    aplicarEmCumprimentoAoAbrirPasta(trilha);
    if (l.fluxoPastas.isNotEmpty) {
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    }
    novos.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agora.millisecondsSinceEpoch}-tas',
        quando: agora,
        usuario: dto.usuarioNome.trim(),
        usuarioMatricula: dto.usuarioMatricula?.trim().isNotEmpty == true
            ? dto.usuarioMatricula!.trim()
            : null,
        usuarioId: dto.usuarioId?.trim().isNotEmpty == true
            ? dto.usuarioId!.trim()
            : null,
        campo: 'tramite.pasta.${dto.pastaNumero}.assessor_para_setor',
        valorAnterior: '—',
        valorNovo: destino.visivelTodos
            ? 'Assessor encaminhou ao setor (visível para todo o setor).'
            : 'Assessor encaminhou ao setor com responsáveis citados no detalhe do histórico.',
        detalhes: historicoDetalhesTramiteAssessorParaSetor(
          pastaNumero: dto.pastaNumero,
          tituloPasta: trilha.pasta.tituloAmigavel,
          processoRef: proc,
          situacaoProcesso: sit,
          observacao: obs,
          visivelTodoSetor: destino.visivelTodos,
          responsaveisCitadosNomes: nomesHist,
        ),
      ),
    );
    await _c.from(_tLim).update({
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
      'historico_json': historicoToJsonList(novos),
      'situacao_geral': l.situacaoGeral.dbValue,
      'situacao_atual': 'Trâmite · Pasta ${dto.pastaNumero} · aguardando setor',
    }).eq('id', dto.liminarId);
    try {
      final fb = await _usuarioIdsVisaoAmplaAlertasSisLiminar();
      var destinatarios = destinatariosAlertaEnvioAssessorAoSetor(
        visivelTodoSetor: destino.visivelTodos,
        destinatariosExplicitosIds: destino.destinatarioIds,
        responsaveisSetorIds:
            setorPasta?.responsaveisSetorUsuarioIds ?? const [],
        assessoresPastaIds: setorPasta?.assessoresPastaUsuarioIds ?? const [],
      );
      if (destinatarios.isEmpty) {
        destinatarios = fb.toList();
      }
      final refLim = l.processoJudicial.trim().isNotEmpty
          ? l.processoJudicial.trim()
          : l.nomePaciente.trim();
      final siglaSetor = setorPasta?.sigla.trim().isNotEmpty == true
          ? setorPasta!.sigla.trim()
          : trilha.pasta.setorEncaminhamentoResolvido(setores);
      final rowsEnvio = liminarAlertasEnvioAssessorAoSetorSupabaseRows(
        liminarId: dto.liminarId,
        pasta: trilha.pasta,
        refIdentificacaoLiminar: refLim,
        nomePaciente: l.nomePaciente,
        natureza: NaturezaLiminar.fromDb(l.natureza),
        setorSigla: siglaSetor,
        destinatariosUsuarioIds: destinatarios,
      );
      if (rowsEnvio.isNotEmpty) {
        await _c.from(_tAlert).insert(rowsEnvio);
      }
    } catch (_) {}
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> tramitarSetorEnviarAoAssessor(TramiteSetorEnviarAssessorDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _trilhaPorNumero(l, dto.pastaNumero);
    if (trilha == null) throw StateError('Pasta não citada nesta liminar.');
    if (trilha.tramitePendencia != 'setor') {
      throw StateError('Não há pendência para o setor nesta pasta neste momento.');
    }
    final agora = DateTime.now().toUtc();
    final obs = dto.observacao.trim();
    trilha.tramiteObservacaoSetor = obs;
    trilha.tramiteUltimoRetornoAoAssessorEm = agora;
    trilha.tramitePendencia = 'assessor';
    trilha.retornouAoAssessorEm ??= agora;
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..add(
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-tsa',
          quando: agora,
          usuario: dto.usuarioNome.trim(),
          usuarioMatricula: dto.usuarioMatricula?.trim().isNotEmpty == true
              ? dto.usuarioMatricula!.trim()
              : null,
          usuarioId: dto.usuarioId?.trim().isNotEmpty == true
              ? dto.usuarioId!.trim()
              : null,
          campo: 'tramite.pasta.${dto.pastaNumero}.setor_para_assessor',
          valorAnterior: '—',
          valorNovo: 'Setor devolveu ao assessor da pasta com observação.',
          detalhes: historicoDetalhesTramiteSetorParaAssessor(
            pastaNumero: dto.pastaNumero,
            tituloPasta: trilha.pasta.tituloAmigavel,
            observacao: obs,
          ),
        ),
      );
    await _c.from(_tLim).update({
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
      'historico_json': historicoToJsonList(novos),
      'situacao_atual': 'Trâmite · Pasta ${dto.pastaNumero} · aguardando assessor',
    }).eq('id', dto.liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> retificarHistoricoTramiteDetalhe(
      RetificarHistoricoTramiteDetalheDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final texto = dto.textoCorrigido.trim();
    if (texto.isEmpty) {
      throw StateError('Informe o texto retificado.');
    }
    final idxEvento = l.historico.indexWhere((e) => e.id == dto.historicoEventoId);
    if (idxEvento < 0) throw StateError('Evento de histórico não encontrado.');
    final ev = l.historico[idxEvento];
    final rotulo = dto.detalheRotulo.trim();
    if (!detalheTramitePodeSerRetificado(ev.campo, rotulo)) {
      throw StateError('Este campo não admite retificação.');
    }
    final uidOp = dto.operadorUsuarioId?.trim();
    final gerente = dto.operadorEhGerenteModuloSisLiminar;
    final aut = ev.usuarioId?.trim();
    var ok = gerente;
    if (!ok &&
        uidOp != null &&
        uidOp.isNotEmpty &&
        aut != null &&
        aut.isNotEmpty &&
        uidOp == aut) {
      ok = true;
    }
    if (!ok && (aut == null || aut.isEmpty)) {
      final a = ev.usuario.trim().toLowerCase();
      final b = dto.operadorNome.trim().toLowerCase();
      if (a.isNotEmpty && a == b) ok = true;
    }
    if (!ok) {
      throw StateError(
        'Somente quem registrou o trâmite ou um gerente do módulo SisLiminar pode retificar.',
      );
    }
    final agora = DateTime.now().toUtc();
    final nx = <HistoricoDetalheItem>[];
    var achou = false;
    for (final d in ev.detalhes) {
      if (d.rotulo.trim() == rotulo) {
        achou = true;
        nx.add(HistoricoDetalheItem(
          rotulo: d.rotulo,
          valor: d.valor,
          retificacoes: [
            ...d.retificacoes,
            HistoricoDetalheRetificacao(
              quando: agora,
              usuario: dto.operadorNome.trim(),
              usuarioMatricula:
                  dto.operadorMatricula?.trim().isNotEmpty == true
                      ? dto.operadorMatricula!.trim()
                      : null,
              valor: texto,
            ),
          ],
        ));
      } else {
        nx.add(d);
      }
    }
    if (!achou) throw StateError('Detalhe não encontrado no evento.');
    final novoEv = HistoricoAlteracaoLiminar(
      id: ev.id,
      quando: ev.quando,
      usuario: ev.usuario,
      usuarioMatricula: ev.usuarioMatricula,
      usuarioId: ev.usuarioId,
      campo: ev.campo,
      valorAnterior: ev.valorAnterior,
      valorNovo: ev.valorNovo,
      detalhes: nx,
    );
    final syncFluxo = eventoTramiteEhUltimoDoTipoNaPasta(l, ev);
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico);
    novos[idxEvento] = novoEv;
    l.historico[idxEvento] = novoEv;

    final m = RegExp(
      r'^tramite\.pasta\.(\d+)\.(assessor_para_setor|setor_para_assessor)$',
    ).firstMatch(ev.campo);
    if (m != null && syncFluxo) {
      final n = int.parse(m.group(1)!);
      final tipo = m.group(2)!;
      final trilha = _trilhaPorNumero(l, n);
      if (trilha != null) {
        if (tipo == 'assessor_para_setor') {
          if (rotulo == 'Situação do processo') {
            trilha.tramiteSituacaoProcesso = texto;
          } else if (rotulo == 'Observação (assessor)') {
            trilha.tramiteObservacaoAssessor = texto;
          }
        } else if (tipo == 'setor_para_assessor' &&
            rotulo == 'Observação (setor)') {
          trilha.tramiteObservacaoSetor = texto;
        }
      }
    }

    await _c.from(_tLim).update({
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
      'historico_json': historicoToJsonList(novos),
    }).eq('id', dto.liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> tramitarSetorInicioSemEnvioAssessor(
      TramiteSetorInicioSemEnvioAssessorDto dto) async {
    await _reloadLiminarRowIntoCache(dto.liminarId);
    final l = getById(dto.liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _trilhaPorNumero(l, dto.pastaNumero);
    if (trilha == null) throw StateError('Pasta não citada nesta liminar.');
    if (!trilha.setorPodeIniciarTramiteSemEnvioAssessor) {
      throw StateError(
        'Não é possível usar esta ação agora: aguarde o fluxo ou utilize o trâmite normal.',
      );
    }
    final agora = DateTime.now().toUtc();
    trilha.tramiteSolicitacaoAoAssessorEm ??= agora;
    trilha.tramitePendencia = 'setor';
    trilha.setorRecebeuEm ??= agora;
    aplicarEmCumprimentoAoAbrirPasta(trilha);
    if (l.fluxoPastas.isNotEmpty) {
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    }
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..add(
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-tss',
          quando: agora,
          usuario: dto.usuarioNome.trim(),
          usuarioMatricula: dto.usuarioMatricula?.trim().isNotEmpty == true
              ? dto.usuarioMatricula!.trim()
              : null,
          campo:
              'tramite.pasta.${dto.pastaNumero}.setor_inicio_sem_envio_assessor',
          valorAnterior: '—',
          valorNovo:
              'Setor responsável deu início ao trâmite sem aguardar o envio do assessor da pasta.',
          detalhes: historicoDetalhesTramiteSetorInicioSemEnvioAssessor(
            pastaNumero: dto.pastaNumero,
            tituloPasta: trilha.pasta.tituloAmigavel,
          ),
        ),
      );
    await _c.from(_tLim).update({
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
      'historico_json': historicoToJsonList(novos),
      'situacao_geral': l.situacaoGeral.dbValue,
      'situacao_atual':
          'Trâmite · Pasta ${dto.pastaNumero} · setor iniciou sem envio do assessor',
    }).eq('id', dto.liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> transferirItemAtendimentoParaPasta({
    required String liminarId,
    required String itemId,
    required int pastaDestinoNumero,
    required String justificativa,
    required String usuarioNome,
    String? usuarioMatricula,
  }) async {
    final j = justificativa.trim();
    if (j.isEmpty) {
      throw StateError('Informe a justificativa da transferência.');
    }
    if (pastaDestinoNumero < 1 || pastaDestinoNumero > 99) {
      throw StateError('Pasta de destino inválida.');
    }
    await _reloadLiminarRowIntoCache(liminarId);
    final l = getById(liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    var idx = -1;
    LiminarAtendimentoItem? itemAtivo;
    for (var i = 0; i < l.atendimentoItens.length; i++) {
      final it = l.atendimentoItens[i];
      if (it.id == itemId && it.competenciaAtiva) {
        idx = i;
        itemAtivo = it;
        break;
      }
    }
    if (idx < 0 || itemAtivo == null) {
      throw StateError('Item ativo não encontrado nesta liminar.');
    }
    final item = itemAtivo;
    final origPasta = pastaAssessoramentoDoItem(item);
    final destRef = LiminarPastasCatalog.refPorNumero(pastaDestinoNumero);
    if (destRef == null) {
      throw StateError(
        'Pasta $pastaDestinoNumero não está no catálogo. Cadastre a pasta em Configurações.',
      );
    }
    if (origPasta.numero == pastaDestinoNumero) {
      throw StateError('O item já está vinculado a esta pasta.');
    }
    final novoItem = item.copyNovaCompetenciaNaPasta(pastaDestinoNumero);
    final listaItens = List<LiminarAtendimentoItem>.from(l.atendimentoItens);
    listaItens[idx] = item.copyMarcandoCompetenciaInativa();
    listaItens.add(novoItem);
    l.atendimentoItens
      ..clear()
      ..addAll(listaItens);
    final pastas = pastasAssessoramentoParaLiminar(l);
    final refTrilha = l.registradoEm ?? l.dataRecebimento;
    final merged = mergeTrilhasAposEdicaoCadastro(
      atuais: l.fluxoPastas,
      pastasDesejadas: pastas,
      referenciaNovaPasta: refTrilha,
    );
    l.fluxoPastas
      ..clear()
      ..addAll(merged);
    final agora = DateTime.now().toUtc();
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..add(
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-txitem',
          quando: agora,
          usuario: usuarioNome.trim(),
          usuarioMatricula: usuarioMatricula?.trim().isNotEmpty == true
              ? usuarioMatricula!.trim()
              : null,
          campo: 'atendimento.transferir_pasta',
          valorAnterior: 'Pasta ${origPasta.numero}',
          valorNovo: 'Pasta $pastaDestinoNumero',
          detalhes: historicoDetalhesTransferenciaItemCompetencia(
            pastaOrigem: origPasta.numero,
            tituloPastaOrigem: origPasta.tituloAmigavel,
            pastaDestino: destRef.numero,
            tituloPastaDestino: destRef.tituloAmigavel,
            itemResumo: novoItem.displayLabel,
            justificativa: j,
          ),
        ),
      );
    final resProc = resumoProcedimentosColuna(l.atendimentoItens).trim();
    final resEsp = resumoEspecialidadesColuna(l.atendimentoItens).trim();
    l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    await _c.from(_tLim).update({
      'atendimento_itens_json': atendimentoItensToJson(l.atendimentoItens),
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
      'historico_json': historicoToJsonList(novos),
      'procedimento': resProc.isEmpty ? '—' : resProc,
      'especialidade': resEsp.isEmpty ? '—' : resEsp,
      'situacao_geral': l.situacaoGeral.dbValue,
    }).eq('id', liminarId);
    try {
      final fb = await _usuarioIdsVisaoAmplaAlertasSisLiminar();
      LiminarTrilhaPasta? trilhaDest;
      for (final t in l.fluxoPastas) {
        if (t.pasta.numero == destRef.numero) {
          trilhaDest = t;
          break;
        }
      }
      var definirDepois = false;
      String? aid;
      if (trilhaDest != null) {
        definirDepois = trilhaDest.definirAssessorPastaDepois;
        aid = trilhaDest.assessorDirecionadoUsuarioId?.trim();
      }
      final refLim = l.processoJudicial.trim().isNotEmpty
          ? l.processoJudicial.trim()
          : l.nomePaciente.trim();
      final txRows = liminarAlertasTransferenciaCompetenciaItemSupabaseRows(
        liminarId: liminarId,
        pastaDestino: destRef,
        refIdentificacaoLiminar: refLim,
        nomePaciente: l.nomePaciente,
        itemResumo: novoItem.displayLabel,
        usuarioTransferiuNome: usuarioNome.trim(),
        assessorPastaDestinoUsuarioId:
            (!definirDepois && aid != null && aid.isNotEmpty) ? aid : null,
        usuarioIdsQuandoSemAssessorDirecionado: fb,
      );
      if (txRows.isNotEmpty) {
        await _c.from(_tAlert).insert(txRows);
      }
    } catch (_) {}
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<void> informarEmCumprimentoPasta({
    required String liminarId,
    required int pastaNumero,
    required String usuarioNome,
    String? usuarioMatricula,
  }) async {
    await _reloadLiminarRowIntoCache(liminarId);
    final l = getById(liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _trilhaPorNumero(l, pastaNumero);
    if (trilha == null) throw StateError('Pasta não citada nesta liminar.');
    if (trilha.situacaoCumprimento == SituacaoGeralLiminar.cumprido) {
      throw StateError('Esta pasta já está cumprida.');
    }
    if (trilha.situacaoCumprimento == SituacaoGeralLiminar.emCumprimento) {
      throw StateError('Esta pasta já está «Em cumprimento».');
    }
    trilha.situacaoCumprimento = SituacaoGeralLiminar.emCumprimento;
    if (l.fluxoPastas.isNotEmpty) {
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    }
    final agora = DateTime.now().toUtc();
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..add(
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-emc',
          quando: agora,
          usuario: usuarioNome.trim(),
          usuarioMatricula: usuarioMatricula?.trim().isNotEmpty == true
              ? usuarioMatricula!.trim()
              : null,
          campo: 'fluxo.pasta.$pastaNumero.em_cumprimento',
          valorAnterior: 'Não cumprido',
          valorNovo: 'Em cumprimento (informado pelo operador).',
          detalhes: historicoDetalhesInformarEmCumprimentoPasta(
            pastaNumero: pastaNumero,
            tituloPasta: trilha.pasta.tituloAmigavel,
          ),
        ),
      );
    await _c.from(_tLim).update({
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
      'historico_json': historicoToJsonList(novos),
      'situacao_geral': l.situacaoGeral.dbValue,
    }).eq('id', liminarId);
    await _reloadFromDb();
    _notify();
  }

  @override
  Future<InsumoPadronizacaoResultado> padronizarDescricaoInsumoGlobal({
    required String descricaoAtual,
    required String descricaoNova,
  }) async {
    final a = descricaoAtual.trim();
    final n = descricaoNova.trim();
    if (a.isEmpty || n.isEmpty || a == n) {
      return const InsumoPadronizacaoResultado(liminaresAtualizadas: 0, itensAlterados: 0);
    }
    var limAtualizadas = 0;
    var itensAlterados = 0;
    for (final l in _items) {
      final preview = previewPadronizacaoDescricaoInsumo([l], a);
      if (preview.ocorrenciasItens == 0) continue;
      final novos = aplicarPadronizacaoDescricaoInsumo(l.atendimentoItens, a, n);
      final resProc = resumoProcedimentosColuna(novos).trim();
      final resEsp = resumoEspecialidadesColuna(novos).trim();
      await _c.from(_tLim).update({
        'atendimento_itens_json': atendimentoItensToJson(novos),
        'procedimento': resProc.isEmpty ? '—' : resProc,
        'especialidade': resEsp.isEmpty ? '—' : resEsp,
      }).eq('id', l.id);
      limAtualizadas++;
      itensAlterados += preview.ocorrenciasItens;
    }
    await LiminarInsumoDescricoesPrefs.substituirTextoNaListaLocal(a, n);
    await _reloadFromDb();
    _notify();
    return InsumoPadronizacaoResultado(
      liminaresAtualizadas: limAtualizadas,
      itensAlterados: itensAlterados,
    );
  }

  @override
  Future<void> definirSubpastaFolhaTrilhaLiminar({
    required String liminarId,
    required int pastaNumero,
    String? subpastaFolhaId,
  }) async {
    await _reloadLiminarRowIntoCache(liminarId);
    final l = getById(liminarId);
    if (l == null) return;
    final v = subpastaFolhaId?.trim();
    final novo = (v == null || v.isEmpty) ? null : v;
    var mudou = false;
    for (final t in l.fluxoPastas) {
      if (t.pasta.numero == pastaNumero) {
        if (t.subpastaFolhaId != novo) {
          t.subpastaFolhaId = novo;
          mudou = true;
        }
        break;
      }
    }
    if (!mudou) return;
    await _c.from(_tLim).update({
      'fluxo_pastas_json': fluxoPastasToJsonList(l.fluxoPastas),
    }).eq('id', liminarId);
    await _reloadFromDb();
    _notify();
  }
}
