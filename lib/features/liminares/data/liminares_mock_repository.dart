import '../../../utils/input_formatters.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_dashboard_metrics.dart';
import '../domain/liminar_filtro_lista.dart';
import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_rules.dart';
import 'liminares_repository.dart';
import 'tjmt_comarcas_varas_seed.dart';

/// Repositório em memória (fallback local ou desenvolvimento sem tabela).
class LiminaresMockRepository implements LiminaresRepository {
  LiminaresMockRepository({this.onChanged});

  @override
  final void Function()? onChanged;
  late List<Liminar> _items;
  final List<AlertaLiminar> _alertas = [];
  final List<LiminarPaciente> _pacientes = [];
  List<LiminarComarcaTjmt>? _cacheComarcasTjmt;

  void _notify() => onChanged?.call();

  @override
  Future<void> init() async {
    _items = _seedLiminares();
    _pacientes
      ..clear()
      ..addAll(_pacientesFromLiminares(_items));
    _seedAlertas();
    _syncStatuses();
  }

  List<LiminarPaciente> _pacientesFromLiminares(List<Liminar> items) {
    final byId = <String, LiminarPaciente>{};
    for (final l in items) {
      final pid = l.pacienteId;
      if (pid == null || pid.isEmpty || byId.containsKey(pid)) continue;
      final d = cpfApenasDigitos(l.cpfCns);
      String? cpfD;
      String? cnsD;
      if (d.length == 11) {
        cpfD = d;
      } else if (d.length == 15) {
        cnsD = d;
      }
      byId[pid] = LiminarPaciente(
        id: pid,
        nomeCompleto: l.nomePaciente,
        cpfDigitos: cpfD,
        cnsDigitos: cnsD,
        cpfCns: legendaCpfCnsPaciente(cpfDigitos: cpfD, cnsDigitos: cnsD, legadoCpfCns: l.cpfCns),
        sexo: l.sexoPaciente ?? 'M',
        dataNascimento: null,
        faixaEtariaCadastroSemDn: null,
      );
    }
    return byId.values.toList();
  }

  @override
  List<Liminar> get all => List.unmodifiable(_items);

  @override
  List<AlertaLiminar> get alertas => List.unmodifiable(_alertas);

  @override
  int get alertasNaoLidos => _alertas.where((a) => !a.lido).length;

  @override
  Future<void> marcarAlertaLido(String id) async {
    for (final a in _alertas) {
      if (a.id == id) {
        a.lido = true;
        break;
      }
    }
    _notify();
  }

  @override
  Future<void> marcarTodosAlertasLidos() async {
    for (final a in _alertas) {
      a.lido = true;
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
  Future<Liminar?> liminarPorProcessoSigadoc(String processoSigadoc) async {
    final key = normalizarProcessoSesPro(processoSigadoc);
    if (key == null || key.isEmpty) return null;
    for (final l in _items) {
      final ln = normalizarProcessoSesPro(l.processoSigadoc) ?? l.processoSigadoc.trim();
      if (ln == key) return l;
    }
    return null;
  }

  @override
  Future<Liminar?> liminarPorProcessoJudicialNormalizado(String vinteDigitos) async {
    if (vinteDigitos.length != 20) return null;
    for (final l in _items) {
      if (digitosNumeroProcessoJudicial(l.processoJudicial) == vinteDigitos) return l;
    }
    return null;
  }

  @override
  Future<List<LiminarPaciente>> buscarPacientesLiminar(String consulta, {int limit = 30}) async {
    final q = consulta.trim().toLowerCase();
    if (q.isEmpty) return [];
    final digits = cpfApenasDigitos(consulta);
    final out = <LiminarPaciente>[];
    for (final p in _pacientes) {
      if (out.length >= limit) break;
      final okNome = p.nomeCompleto.toLowerCase().contains(q);
      final okCpf = digits.length >= 3 &&
          p.cpfDigitos != null &&
          p.cpfDigitos!.contains(digits);
      final okCns = digits.length >= 3 &&
          p.cnsDigitos != null &&
          p.cnsDigitos!.contains(digits);
      if (okNome || okCpf || okCns) out.add(p);
    }
    return out;
  }

  @override
  Future<LiminarPaciente?> pacienteLiminarPorId(String id) async {
    for (final p in _pacientes) {
      if (p.id == id) return p;
    }
    return null;
  }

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
      throw ArgumentError('CPF deve ter exatamente 11 dígitos ou fique em branco.');
    }
    if (cnsD.isNotEmpty && cnsD.length != 15) {
      throw ArgumentError('CNS deve ter exatamente 15 dígitos ou fique em branco.');
    }
    DateTime? dn;
    if (dataNascimento != null) {
      dn = DateTime(dataNascimento.year, dataNascimento.month, dataNascimento.day);
      final hoje = DateTime.now();
      if (dn.isAfter(DateTime(hoje.year, hoje.month, hoje.day))) {
        throw ArgumentError('Data de nascimento não pode ser futura.');
      }
    }
    FaixaEtariaLiminar? fxCadastro;
    if (dn == null && faixaSemDataNascimento != null) {
      fxCadastro = faixaSemDataNascimento;
    }
    for (final p in _pacientes) {
      if (cpfD.length == 11 && p.cpfDigitos == cpfD) {
        throw LiminarPacienteDuplicadoException(p, campo: 'CPF');
      }
      if (cnsD.length == 15 && p.cnsDigitos == cnsD) {
        throw LiminarPacienteDuplicadoException(p, campo: 'CNS');
      }
    }
    final id = 'pac-${DateTime.now().millisecondsSinceEpoch}';
    final novo = LiminarPaciente(
      id: id,
      nomeCompleto: nomeNorm,
      cpfDigitos: cpfD.isEmpty ? null : cpfD,
      cnsDigitos: cnsD.isEmpty ? null : cnsD,
      cpfCns: legendaCpfCnsPaciente(cpfDigitos: cpfD.isEmpty ? null : cpfD, cnsDigitos: cnsD.isEmpty ? null : cnsD),
      sexo: sexo,
      dataNascimento: dn,
      faixaEtariaCadastroSemDn: fxCadastro,
    );
    _pacientes.add(novo);
    return novo;
  }

  @override
  Future<LiminarPaciente> atualizarDemografiaPacienteLiminar({
    required String pacienteId,
    DateTime? dataNascimento,
    bool limparDataNascimento = false,
    FaixaEtariaLiminar? faixaSemDataNascimento,
    bool limparFaixaSemDataNascimento = false,
  }) async {
    final i = _pacientes.indexWhere((p) => p.id == pacienteId);
    if (i < 0) throw StateError('Paciente não encontrado');
    var p = _pacientes[i];
    if (limparDataNascimento) {
      p = p.copyWith(limparDataNascimento: true);
    } else if (dataNascimento != null) {
      final dn = DateTime(dataNascimento.year, dataNascimento.month, dataNascimento.day);
      final hoje = DateTime.now();
      if (dn.isAfter(DateTime(hoje.year, hoje.month, hoje.day))) {
        throw ArgumentError('Data de nascimento não pode ser futura.');
      }
      p = p.copyWith(dataNascimento: dn, limparFaixaCadastroSemDn: true);
    }
    if (limparFaixaSemDataNascimento) {
      p = p.copyWith(limparFaixaCadastroSemDn: true);
    } else if (faixaSemDataNascimento != null) {
      p = p.copyWith(faixaEtariaCadastroSemDn: faixaSemDataNascimento);
    }
    _pacientes[i] = p;
    _notify();
    return p;
  }

  @override
  Future<List<Liminar>> liminaresPorPaciente(String pacienteId) async {
    return _items.where((l) => l.pacienteId == pacienteId).toList();
  }

  @override
  Future<String> criarLiminar(
    LiminarCadastroDto dto, {
    String operadorNome = 'Usuário',
    String? operadorId,
  }) async {
    LiminarPaciente? pac;
    for (final p in _pacientes) {
      if (p.id == dto.pacienteId) {
        pac = p;
        break;
      }
    }
    if (pac == null) {
      throw StateError('Paciente não encontrado. Selecione ou cadastre o paciente novamente.');
    }

    final prazo =
        calcularPrazoFinalPorPrioridade(dto.dataRecebimento, dto.prioridade);
    final id = 'lim-${DateTime.now().millisecondsSinceEpoch}';
    final assessorId = dto.assessorJuridicoId?.trim();
    String? opt(String? s) {
      if (s == null) return null;
      final t = s.trim();
      return t.isEmpty ? null : t;
    }

    final resEsp = resumoEspecialidadesColuna(dto.atendimentoItens).trim();
    final resProc = resumoProcedimentosColuna(dto.atendimentoItens).trim();

    final l = Liminar(
      id: id,
      processoSigadoc: dto.processoSigadoc.trim(),
      processoApenso: opt(dto.processoApenso),
      valorCausa: dto.valorCausa,
      nomePaciente: pac.nomeCompleto,
      cpfCns: legendaCpfCnsPaciente(
        cpfDigitos: pac.cpfDigitos,
        cnsDigitos: pac.cnsDigitos,
        legadoCpfCns: pac.cpfCns,
      ),
      sexoPaciente: pac.sexo,
      pacienteId: pac.id,
      representante: opt(dto.representante),
      componente: opt(dto.componente),
      especialidade: resEsp.isEmpty ? '—' : resEsp,
      procedimento: resProc.isEmpty ? '—' : resProc,
      atendimentoItens: List<LiminarAtendimentoItem>.from(dto.atendimentoItens),
      prioridade: dto.prioridade,
      prioridadeDpEstadual: dto.prioridadeDpEstadual,
      faixaEtaria: dto.faixaEtaria.trim(),
      processoJudicial: dto.processoJudicial.trim(),
      natureza: dto.natureza.dbValue,
      patrono: opt(dto.patrono),
      vara: dto.vara.trim(),
      comarca: dto.comarca.trim(),
      assessorJuridicoId: (assessorId == null || assessorId.isEmpty) ? '' : assessorId,
      assessorJuridicoNome: dto.assessorJuridicoNome.trim().isEmpty
          ? '—'
          : dto.assessorJuridicoNome.trim(),
      tecnicoResponsavelId: null,
      tecnicoResponsavelNome: null,
      setorCompetente: opt(dto.setorCompetente),
      dataRecebimento: dto.dataRecebimento,
      meioRecebimento: dto.meioRecebimento.trim(),
      registradoEm: dto.registradoEm,
      registranteNome: dto.registranteNome.trim(),
      registranteMatricula: dto.registranteMatricula.trim(),
      dataRecebimentoAssessor: null,
      prazoFinal: prazo,
      documentoElaborado: null,
      dataEncaminhamentoSetor: null,
      prazoDadoSetorDias: null,
      dataRetornoSetor: null,
      manifestacaoSetor: null,
      status: StatusLiminar.aCumprir,
      andamento: 'Cadastrada no sistema',
      situacaoAtual: 'Aguardando análise e distribuição',
      dataProtocoloCumprimento: null,
      tipoCumprimento: null,
      numeroProtocolo: null,
      observacoesCumprimento: null,
      dataManifestacaoAutos: null,
      urgencia: dto.urgencia,
      historico: [
        HistoricoAlteracaoLiminar(
          id: 'h-${DateTime.now().millisecondsSinceEpoch}',
          quando: DateTime.now(),
          usuario: operadorNome,
          campo: 'cadastro',
          valorAnterior: '',
          valorNovo: 'Liminar cadastrada no SisLiminar',
        ),
      ],
    );
    _items.insert(0, l);
    _syncStatuses();
    _notify();
    return id;
  }

  @override
  Future<void> excluirLiminar(String id) async {
    _items.removeWhere((e) => e.id == id);
    _alertas.removeWhere((a) => a.liminarId == id);
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> registrarCumprimento(RegistroCumprimentoDto dto) async {
    final l = getById(dto.liminarId);
    if (l == null) return;
    l.dataProtocoloCumprimento = dto.dataCumprimento;
    l.tipoCumprimento = dto.tipoCumprimento;
    l.numeroProtocolo = dto.numeroProtocolo;
    l.observacoesCumprimento = dto.observacoes;
    l.status = StatusLiminar.cumprida;
    l.andamento = 'Cumprida registrada em ${dto.dataCumprimento.day}/${dto.dataCumprimento.month}/${dto.dataCumprimento.year}';
    l.situacaoAtual = 'Cumprimento protocolado';
    l.historico.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${DateTime.now().millisecondsSinceEpoch}',
        quando: DateTime.now(),
        usuario: 'Sistema',
        campo: 'cumprimento',
        valorAnterior: '-',
        valorNovo: dto.numeroProtocolo,
      ),
    );
    _syncStatuses();
    _notify();
  }

  void _seedAlertas() {
    _alertas.clear();
    final agora = DateTime.now();
    var i = 0;
    for (final l in _items.take(4)) {
      _alertas.add(
        AlertaLiminar(
          id: 'al-${i++}',
          tipoBadge: l.status == StatusLiminar.atrasada ? 'Prazo vencido' : 'Prazo urgente',
          titulo: l.status == StatusLiminar.atrasada ? 'Prazo vencido' : 'Prazo urgente',
          mensagem: 'Liminar ${l.processoSigadoc} — ${l.nomePaciente}',
          criadoEm: agora.subtract(Duration(hours: i)),
          liminarId: l.id,
        ),
      );
    }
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
    final s = set.toList()..sort();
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

  @override
  Future<List<LiminarComarcaTjmt>> listarComarcasTjMt() async {
    _cacheComarcasTjmt ??= comarcasTjmtMock();
    return List.from(_cacheComarcasTjmt!);
  }

  @override
  Future<List<LiminarVaraTjmt>> listarVarasTjMtPorComarca(
    String comarcaId, {
    int? codigoTjmt,
  }) async {
    if (codigoTjmt != null) {
      final r = varasTjmtMockParaComarcaComId(comarcaId, codigoTjmt);
      if (r.isNotEmpty) return r;
    }
    return varasTjmtMockParaComarca(comarcaId);
  }

  @override
  Future<Map<String, bool>> mapaComarcasTjmtTemVarasCadastradas({
    List<LiminarComarcaTjmt>? comarcas,
  }) async {
    final list = comarcas ?? await listarComarcasTjMt();
    return {
      for (final c in list)
        c.id: varasTjmtMockParaComarca('tjmt-com-${c.codigo}').isNotEmpty,
    };
  }
}

List<Liminar> _seedLiminares() {
  final agora = DateTime.now();
  String id(int n) => 'lim-${n.toString().padLeft(4, '0')}';

  Liminar mk({
    required int n,
    required String sigadoc,
    required String paciente,
    required String comarca,
    required PrioridadeLiminar prio,
    PrioridadeDpEstadual prioDp = PrioridadeDpEstadual.p3,
    required StatusLiminar status,
    required DateTime receb,
    DateTime? prazo,
    bool urg = false,
    double? valor,
    String esp = 'Oncologia',
    String proc = 'Imatinibe 400mg',
    String assessor = 'usr-1',
    String assessorNome = 'Dra. Mariana Costa',
    String? setor,
  }) {
    final pf = prazo ?? calcularPrazoFinalPorPrioridade(receb, prio);
    final sexoPac = n % 2 == 0 ? 'F' : 'M';
    final docDigits = (10000000000 + n).toString();
    final cpfFmt = formatarDigitosCpfOuCns(docDigits);
    return Liminar(
      id: id(n),
      processoSigadoc: sigadoc,
      processoApenso: null,
      valorCausa: valor ?? 11200,
      nomePaciente: paciente,
      cpfCns: cpfFmt,
      sexoPaciente: sexoPac,
      pacienteId: 'pac-seed-$n',
      representante: null,
      componente: 'Medicamento',
      especialidade: esp,
      procedimento: proc,
      prioridade: prio,
      prioridadeDpEstadual: prioDp,
      faixaEtaria: FaixaEtariaLiminar.adulto.dbValue,
      processoJudicial: '0005789-01.2024.8.05.${n.toString().padLeft(4, '0')}',
      natureza: 'JUDICIAL',
      patrono: 'Dr. Tiago Guimarães - OAB/BA 23456',
      vara: '5ª Vara da Fazenda Pública',
      comarca: comarca,
      assessorJuridicoId: assessor,
      assessorJuridicoNome: assessorNome,
      tecnicoResponsavelId: 'tec-1',
      tecnicoResponsavelNome: 'Farmacêutico João Alves',
      setorCompetente: setor ?? 'DPMT',
      dataRecebimento: receb,
      meioRecebimento: 'SigaDoc',
      registradoEm: DateTime(receb.year, receb.month, receb.day, 9, 0, 0),
      registranteNome: 'Cadastro demonstração',
      registranteMatricula: '00000',
      dataRecebimentoAssessor: receb,
      prazoFinal: pf,
      documentoElaborado: n % 3 == 0 ? null : 'Parecer técnico',
      dataEncaminhamentoSetor: n % 4 == 0 ? receb.add(const Duration(days: 2)) : null,
      prazoDadoSetorDias: 5,
      dataRetornoSetor: null,
      manifestacaoSetor: null,
      status: status,
      andamento: status == StatusLiminar.atrasada ? 'Processo com atraso' : 'Em análise',
      situacaoAtual: status == StatusLiminar.atrasada ? 'Risco de sanção judicial' : 'Acompanhamento',
      urgencia: urg,
      atendimentoItens: const [],
      historico: [
        HistoricoAlteracaoLiminar(
          id: 'h0',
          quando: receb,
          usuario: 'Sistema',
          campo: 'criação',
          valorAnterior: '-',
          valorNovo: 'Registro importado',
        ),
      ],
    );
  }

  final out = <Liminar>[
    mk(
      n: 1,
      sigadoc: 'SIGADOC-2024/004700',
      paciente: 'Walter Barbosa Leal',
      comarca: 'Salvador',
      prio: PrioridadeLiminar.urgencia,
      prioDp: PrioridadeDpEstadual.p1,
      status: StatusLiminar.atrasada,
      receb: agora.subtract(const Duration(days: 10)),
      urg: true,
    ),
    mk(
      n: 2,
      sigadoc: 'SIGADOC-2024/001234',
      paciente: 'Ana Souza',
      comarca: 'Salvador',
      prio: PrioridadeLiminar.emergencia,
      prioDp: PrioridadeDpEstadual.p0,
      status: StatusLiminar.emCumprimento,
      receb: agora.subtract(const Duration(days: 2)),
    ),
    mk(
      n: 3,
      sigadoc: 'SIGADOC-2024/002100',
      paciente: 'Carlos Mendes',
      comarca: 'Feira de Santana',
      prio: PrioridadeLiminar.eletivo,
      prioDp: PrioridadeDpEstadual.p3,
      status: StatusLiminar.aCumprir,
      receb: agora.subtract(const Duration(days: 5)),
      assessorNome: 'Dr. Carlos Ferreira',
    ),
    mk(
      n: 4,
      sigadoc: 'SIGADOC-2024/003050',
      paciente: 'Maria Silva',
      comarca: 'Ilhéus',
      prio: PrioridadeLiminar.urgencia,
      prioDp: PrioridadeDpEstadual.p2,
      status: StatusLiminar.aguardandoManifestacao,
      receb: agora.subtract(const Duration(days: 8)),
      assessorNome: 'Dra. Juliana Mendes',
    ),
    mk(
      n: 5,
      sigadoc: 'SIGADOC-2024/000500',
      paciente: 'João Prado',
      comarca: 'Vitória da Conquista',
      prio: PrioridadeLiminar.eletivo,
      prioDp: PrioridadeDpEstadual.p3,
      status: StatusLiminar.cumprida,
      receb: agora.subtract(const Duration(days: 40)),
      prazo: agora.subtract(const Duration(days: 30)),
      assessorNome: 'Dr. Rafael Oliveira',
    ),
  ];

  // expand to ~15 rows with variation
  final comarcas = ['Salvador', 'Feira de Santana', 'Ilhéus', 'Vitória da Conquista', 'Barreiras', 'Juazeiro'];
  final nomes = ['Pedro A.', 'Lucia B.', 'Fernanda C.', 'Ricardo D.', 'Paula E.', 'Bruno F.', 'Carla G.', 'Eduardo H.', 'Juliana I.', 'Marcos J.'];
  final assessores = [
    ('usr-1', 'Dra. Mariana Costa'),
    ('usr-2', 'Dr. Carlos Ferreira'),
    ('usr-3', 'Dra. Juliana Mendes'),
    ('usr-4', 'Dr. Rafael Oliveira'),
    ('usr-5', 'Dra. Amanda Santos'),
  ];
  for (var i = 6; i <= 18; i++) {
    final st = [
      StatusLiminar.aCumprir,
      StatusLiminar.emCumprimento,
      StatusLiminar.atrasada,
      StatusLiminar.cumprida,
      StatusLiminar.aguardandoManifestacao,
    ][i % 5];
    final prio = PrioridadeLiminar.values[i % 3];
    final prioDp = PrioridadeDpEstadual.values[i % 4];
    out.add(
      mk(
        n: i,
        sigadoc: 'SIGADOC-2024/${(4700 + i).toString().padLeft(6, '0')}',
        paciente: nomes[(i - 6) % nomes.length],
        comarca: comarcas[(i - 6) % comarcas.length],
        prio: prio,
        prioDp: prioDp,
        status: st,
        receb: agora.subtract(Duration(days: i * 3)),
        assessor: assessores[i % assessores.length].$1,
        assessorNome: assessores[i % assessores.length].$2,
        valor: 5000.0 + i * 1200,
      ),
    );
  }

  for (final l in out) {
    if (l.dataProtocoloCumprimento == null && l.status == StatusLiminar.cumprida) {
      l.dataProtocoloCumprimento = l.prazoFinal?.subtract(const Duration(days: 1)) ?? l.dataRecebimento.add(const Duration(days: 12));
      l.numeroProtocolo = 'PROT-${l.id}';
    }
  }

  return out;
}
