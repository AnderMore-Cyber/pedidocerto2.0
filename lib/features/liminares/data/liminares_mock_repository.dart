import '../domain/liminar_dashboard_metrics.dart';
import '../domain/liminar_filtro_lista.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_rules.dart';
import 'liminares_repository.dart';

/// Repositório em memória (fallback local ou desenvolvimento sem tabela).
class LiminaresMockRepository implements LiminaresRepository {
  LiminaresMockRepository({this.onChanged});

  @override
  final void Function()? onChanged;
  late List<Liminar> _items;
  final List<AlertaLiminar> _alertas = [];

  void _notify() => onChanged?.call();

  @override
  Future<void> init() async {
    _items = _seedLiminares();
    _seedAlertas();
    _syncStatuses();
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
  Future<String> criarLiminar(
    LiminarCadastroDto dto, {
    String operadorNome = 'Usuário',
    String? operadorId,
  }) async {
    final prazo =
        calcularPrazoFinalPorPrioridade(dto.dataRecebimento, dto.prioridade);
    final id = 'lim-${DateTime.now().millisecondsSinceEpoch}';
    final assessorId = dto.assessorJuridicoId?.trim();
    String? opt(String? s) {
      if (s == null) return null;
      final t = s.trim();
      return t.isEmpty ? null : t;
    }

    final l = Liminar(
      id: id,
      processoSigadoc: dto.processoSigadoc.trim(),
      processoApenso: opt(dto.processoApenso),
      valorCausa: dto.valorCausa,
      nomePaciente: dto.nomePaciente.trim(),
      cpfCns: opt(dto.cpfCns),
      representante: opt(dto.representante),
      componente: opt(dto.componente),
      especialidade: dto.especialidade.trim(),
      procedimento: dto.procedimento.trim(),
      prioridade: dto.prioridade,
      faixaEtaria: opt(dto.faixaEtaria),
      processoJudicial: dto.processoJudicial.trim(),
      natureza: dto.natureza.trim(),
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

List<Liminar> _seedLiminares() {
  final agora = DateTime.now();
  String id(int n) => 'lim-${n.toString().padLeft(4, '0')}';

  Liminar mk({
    required int n,
    required String sigadoc,
    required String paciente,
    required String comarca,
    required PrioridadeLiminar prio,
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
    return Liminar(
      id: id(n),
      processoSigadoc: sigadoc,
      processoApenso: null,
      valorCausa: valor ?? 11200,
      nomePaciente: paciente,
      cpfCns: '003.147.258-00',
      representante: null,
      componente: 'Medicamento',
      especialidade: esp,
      procedimento: proc,
      prioridade: prio,
      faixaEtaria: '40-49 anos',
      processoJudicial: '0005789-01.2024.8.05.0001',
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
      meioRecebimento: 'SIGADOC',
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
      status: StatusLiminar.atrasada,
      receb: agora.subtract(const Duration(days: 10)),
      urg: true,
    ),
    mk(n: 2, sigadoc: 'SIGADOC-2024/001234', paciente: 'Ana Souza', comarca: 'Salvador', prio: PrioridadeLiminar.emergencia, status: StatusLiminar.emCumprimento, receb: agora.subtract(const Duration(days: 2))),
    mk(n: 3, sigadoc: 'SIGADOC-2024/002100', paciente: 'Carlos Mendes', comarca: 'Feira de Santana', prio: PrioridadeLiminar.eletivo, status: StatusLiminar.aCumprir, receb: agora.subtract(const Duration(days: 5)), assessorNome: 'Dr. Carlos Ferreira'),
    mk(n: 4, sigadoc: 'SIGADOC-2024/003050', paciente: 'Maria Silva', comarca: 'Ilhéus', prio: PrioridadeLiminar.urgencia, status: StatusLiminar.aguardandoManifestacao, receb: agora.subtract(const Duration(days: 8)), assessorNome: 'Dra. Juliana Mendes'),
    mk(n: 5, sigadoc: 'SIGADOC-2024/000500', paciente: 'João Prado', comarca: 'Vitória da Conquista', prio: PrioridadeLiminar.eletivo, status: StatusLiminar.cumprida, receb: agora.subtract(const Duration(days: 40)), prazo: agora.subtract(const Duration(days: 30)), assessorNome: 'Dr. Rafael Oliveira'),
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
    out.add(
      mk(
        n: i,
        sigadoc: 'SIGADOC-2024/${(4700 + i).toString().padLeft(6, '0')}',
        paciente: nomes[(i - 6) % nomes.length],
        comarca: comarcas[(i - 6) % comarcas.length],
        prio: prio,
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
