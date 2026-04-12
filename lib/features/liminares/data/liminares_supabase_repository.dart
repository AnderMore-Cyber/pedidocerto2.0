import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../utils/input_formatters.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_dashboard_metrics.dart';
import '../domain/liminar_filtro_lista.dart';
import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_rules.dart';
import 'liminar_supabase_mapper.dart';
import 'liminar_tjmt_supabase_mapper.dart';
import 'liminares_repository.dart';
import 'tjmt_comarcas_varas_seed.dart';

/// Persistência em `public.liminares` e `public.liminar_alertas` (script em docs).
class LiminaresSupabaseRepository implements LiminaresRepository {
  LiminaresSupabaseRepository({this.onChanged, SupabaseClient? client})
      : _c = client ?? Supabase.instance.client;

  final SupabaseClient _c;

  @override
  final void Function()? onChanged;

  static const _tLim = 'liminares';
  static const _tAlert = 'liminar_alertas';
  static const _tPac = 'liminar_pacientes';
  static const _tComTjmt = 'liminar_comarcas_tjmt';
  static const _tVaraTjmt = 'liminar_varas_tjmt';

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

  String? _nullIfEmpty(String? s) {
    if (s == null) return null;
    final t = s.trim();
    return t.isEmpty ? null : t;
  }

  @override
  Future<Liminar?> liminarPorProcessoSigadoc(String processoSigadoc) async {
    final key = normalizarProcessoSesPro(processoSigadoc)?.trim();
    if (key == null || key.isEmpty) return null;
    final ex = await _c.from(_tLim).select().eq('processo_sigadoc', key).maybeSingle();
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
    final nameQ = q.replaceAll(RegExp(r'\d'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (out.length < limit && nameQ.length >= 2) {
      final safe = nameQ.replaceAll('%', '').replaceAll('_', '');
      final r = await _c.from(_tPac).select().ilike('nome_completo', '%$safe%').limit(limit);
      for (final e in r as List<dynamic>) {
        addRow(e);
      }
    }

    return out;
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
  Future<List<Liminar>> liminaresPorPaciente(String pacienteId) async {
    final r = await _c.from(_tLim).select().eq('paciente_id', pacienteId);
    final list = r as List<dynamic>;
    return list
        .map((e) => liminarFromSupabaseRow(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  Future<String> criarLiminar(
    LiminarCadastroDto dto, {
    String operadorNome = 'Usuário',
    String? operadorId,
  }) async {
    final pacRow = await _c.from(_tPac).select().eq('id', dto.pacienteId).maybeSingle();
    if (pacRow == null) {
      throw StateError('Paciente não encontrado. Selecione ou cadastre o paciente novamente.');
    }
    final pac = liminarPacienteFromSupabaseRow(Map<String, dynamic>.from(pacRow as Map));

    final prazo =
        calcularPrazoFinalPorPrioridade(dto.dataRecebimento, dto.prioridade);
    final row = liminarCadastroToInsertRow(
      dto,
      prazoFinal: prazo,
      historicoAutorNome: operadorNome,
      createdByUuid: operadorId,
      pacienteId: pac.id,
      nomePaciente: pac.nomeCompleto,
      sexoPaciente: pac.sexo,
      cpfCns: legendaCpfCnsPaciente(
        cpfDigitos: pac.cpfDigitos,
        cnsDigitos: pac.cnsDigitos,
        legadoCpfCns: pac.cpfCns,
      ),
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
  Future<void> excluirLiminar(String id) async {
    await _c.from(_tLim).delete().eq('id', id);
    await _reloadFromDb();
    _notify();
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
}
