import 'package:intl/intl.dart';

import '../../../utils/input_formatters.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_dashboard_metrics.dart';
import '../domain/liminar_filtro_lista.dart';
import '../domain/liminar_comarca_vara_tjmt.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_subpastas.dart';
import '../domain/liminar_pacientes_kpi.dart';
import '../domain/paciente_classificacao_etaria_vinculo_liminar.dart';
import '../domain/liminar_fluxo_dtos.dart';
import '../domain/liminar_historico_detalhes.dart';
import '../domain/liminar_alertas_visibilidade.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_chat_interno.dart';
import '../domain/liminar_fluxo_pasta.dart';
import '../domain/liminar_historico_retificacao.dart';
import 'sis_liminar_perfil_operador_prefs.dart';
import '../domain/sis_liminar_perfil_operador.dart';
import '../domain/liminar_insumo_padronizacao.dart';
import '../domain/liminar_marcador_fluxo.dart';
import '../domain/liminar_protocolo_registro.dart';
import '../domain/liminar_rules.dart';
import 'liminar_insumo_descricoes_prefs.dart';
import 'liminares_repository.dart';
import 'tjmt_comarcas_varas_seed.dart';
import '../utils/liminar_paciente_busca_nome.dart';

/// Repositório em memória (fallback local ou desenvolvimento sem tabela).
class LiminaresMockRepository implements LiminaresRepository {
  LiminaresMockRepository({this.onChanged});

  @override
  final void Function()? onChanged;

  @override
  bool get usaDadosDemonstracaoLocal => true;

  late List<Liminar> _items;
  final List<AlertaLiminar> _alertas = [];
  final List<LiminarPaciente> _pacientes = [];
  final List<LiminarRepresentante> _representantes = [];
  var _repIdSeq = 0;
  var _setorSeq = 0;
  List<LiminarSetor> _setores = [];
  List<LiminarComarcaTjmt>? _cacheComarcasTjmt;
  final Map<String, List<LiminarVaraTjmt>> _varasTjmtEditaveisPorComarca = {};

  void _notify() => onChanged?.call();

  @override
  Future<void> syncPendingOfflineOperations() async {}

  @override
  Future<void> recarregarDados() async {}

  @override
  Future<void> init() async {
    _setores = List<LiminarSetor>.from(_liminarSetoresMockSeed());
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
    for (final a in _alertas) {
      if (a.id == id) {
        a.lido = true;
        break;
      }
    }
    _notify();
  }

  @override
  Future<void> marcarTodosAlertasLidos({
    String? usuarioId,
    bool administradorVeTodasPastas = false,
    List<LiminarSetor> setores = const [],
    SisLiminarPerfilOperador? perfilOperador,
    Set<int>? pastasPermitidasOverride,
  }) async {
    for (final a in _alertas) {
      if (a.lido) continue;
      if (alertaLiminarVisivelParaUsuario(
        a,
        usuarioId,
        verTodosOsAlertas: administradorVeTodasPastas,
        setores: setores,
        perfilOperador: perfilOperador,
        pastasPermitidasOverride: pastasPermitidasOverride,
        liminarPorId: getById,
      )) {
        a.lido = true;
      }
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
  Future<void> refreshLiminarCache(String id) async {}

  @override
  void teardownRealtime() {}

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
      final ln = normalizarProcessoSesPro(l.processoSigadoc) ??
          stripPrefixHashProcessoSesProParaDigitacao(l.processoSigadoc).trim();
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
    final bruto = consulta.trim();
    if (bruto.isEmpty) return [];
    final digits = cpfApenasDigitos(consulta);
    final out = <LiminarPaciente>[];
    final nomeTokens = liminarPacienteNomeTokensAND(consulta);
    for (final p in _pacientes) {
      if (out.length >= limit) break;
      final okNome = liminarPacienteNomePassaTokensAND(p.nomeCompleto, nomeTokens);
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
  Future<List<LiminarPaciente>> listarPacientesLiminar({
    String? filtro,
    int limit = 120,
    int offset = 0,
    LiminarPacientesListagemOrdem ordem = LiminarPacientesListagemOrdem.atualizacaoRecente,
  }) async {
    final q = filtro?.trim() ?? '';
    List<LiminarPaciente> full;
    if (q.isNotEmpty) {
      const tetoBusca = 600;
      full = await buscarPacientesLiminar(q, limit: tetoBusca);
      ordenarLiminarPacientesInPlace(full, ordem);
    } else {
      full = List<LiminarPaciente>.from(_pacientes);
      ordenarLiminarPacientesInPlace(full, ordem);
    }
    if (offset >= full.length) return [];
    final end = offset + limit;
    if (end >= full.length) return full.sublist(offset);
    return full.sublist(offset, end);
  }

  @override
  Future<List<LiminarPaciente>> carregarUniversoPacientesLiminar(String? filtroTexto) async {
    final q = filtroTexto?.trim() ?? '';
    if (q.isNotEmpty) {
      return buscarPacientesLiminar(q, limit: 20000);
    }
    final full = List<LiminarPaciente>.from(_pacientes);
    return full;
  }

  @override
  Future<LiminarPacientesKpiResumo> carregarResumoKpiPacientesLiminar(
    String? filtroBusca,
  ) async {
    final u = await carregarUniversoPacientesLiminar(filtroBusca);
    return LiminarPacientesKpiResumo.calcular(u);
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
      atualizadoEm: DateTime.now().toUtc(),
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
    p = p.copyWith(atualizadoEm: DateTime.now().toUtc());
    _pacientes[i] = p;
    _notify();
    return p;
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
    final i = _pacientes.indexWhere((p) => p.id == pacienteId);
    if (i < 0) throw StateError('Paciente não encontrado');

    final nomeNorm = nomeTitleCase(nomeCompleto.trim());
    final cpfD = cpfApenasDigitos(cpf);
    final cnsD = cpfApenasDigitos(cns);
    if (cpfD.isNotEmpty && cpfD.length != 11) {
      throw ArgumentError('CPF deve ter exatamente 11 dígitos ou fique em branco.');
    }
    if (cnsD.isNotEmpty && cnsD.length != 15) {
      throw ArgumentError('CNS deve ter exatamente 15 dígitos ou fique em branco.');
    }

    for (final o in _pacientes) {
      if (o.id == pacienteId) continue;
      if (cpfD.length == 11 && o.cpfDigitos == cpfD) {
        throw LiminarPacienteDuplicadoException(o, campo: 'CPF');
      }
      if (cnsD.length == 15 && o.cnsDigitos == cnsD) {
        throw LiminarPacienteDuplicadoException(o, campo: 'CNS');
      }
    }

    var p = _pacientes[i];
    p = LiminarPaciente(
      id: p.id,
      nomeCompleto: nomeNorm,
      cpfDigitos: cpfD.isEmpty ? null : cpfD,
      cnsDigitos: cnsD.isEmpty ? null : cnsD,
      cpfCns: legendaCpfCnsPaciente(
        cpfDigitos: cpfD.isEmpty ? null : cpfD,
        cnsDigitos: cnsD.isEmpty ? null : cnsD,
      ),
      sexo: sexo,
      dataNascimento: p.dataNascimento,
      faixaEtariaCadastroSemDn: p.faixaEtariaCadastroSemDn,
      atualizadoEm: DateTime.now().toUtc(),
    );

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

    for (var j = 0; j < _items.length; j++) {
      if (_items[j].pacientesIdsEfetivos.contains(pacienteId)) {
        _items[j] = _liminarEspelhoPacienteMock(_items[j], p);
      }
    }
    _notify();
    return p;
  }

  @override
  Future<List<Liminar>> liminaresPorPaciente(String pacienteId) async {
    return _items
        .where((l) => l.pacientesIdsEfetivos.contains(pacienteId))
        .toList();
  }

  String _mockNomePacientesLista(List<String> ids) {
    if (ids.isEmpty) return '—';
    final nomes = <String>[];
    for (final id in ids) {
      LiminarPaciente? found;
      for (final p in _pacientes) {
        if (p.id == id) {
          found = p;
          break;
        }
      }
      if (found != null) nomes.add(found.nomeCompleto);
    }
    if (ids.length == 1 && nomes.length == 1) return nomes.first;
    if (nomes.isEmpty) return '—';
    return nomes.join(' · ');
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

    final pre = dto.categoriaRegistro == CategoriaRegistroLiminar.preliminar;
    final ids = dto.pacientesTodosIdsOrdenados;
    final nomeLista = _mockNomePacientesLista(ids);

    final prazo = pre
        ? null
        : calcularPrazoFinalPorClassificacao(
            dto.dataRecebimento,
            dto.prioridade,
            dto.prioridadeDpEstadual,
            prioridadeDpP0Horas: dto.prioridadeDpP0Horas,
          );
    final id = 'lim-${DateTime.now().millisecondsSinceEpoch}';
    final assessorId = dto.assessorJuridicoId?.trim();
    String? opt(String? s) {
      if (s == null) return null;
      final t = s.trim();
      return t.isEmpty ? null : t;
    }

    final resEsp = resumoEspecialidadesColuna(dto.atendimentoItens).trim();
    final resProc = resumoProcedimentosColuna(dto.atendimentoItens).trim();
    final agoraCad = DateTime.now();
    final protocoloReg = gerarProtocoloRegistroLiminar();
    final detCadInicial = historicoDetalhesSnapshotCadastroDto(
      dto,
      prazoFinal: prazo,
      nomePaciente: nomeLista,
    );
    final hist = <HistoricoAlteracaoLiminar>[
      HistoricoAlteracaoLiminar(
        id: 'h-${agoraCad.millisecondsSinceEpoch}',
        quando: agoraCad,
        usuario: operadorNome,
        campo: 'cadastro',
        valorAnterior: '',
        valorNovo: pre
            ? 'Cadastro Sobrestado (pré-liminar) no SisLiminar'
            : 'Liminar cadastrada no SisLiminar',
        detalhes: detCadInicial,
      ),
      if (dto.notificarAssessorParaInicioFluxo)
        HistoricoAlteracaoLiminar(
          id: 'h-${agoraCad.millisecondsSinceEpoch}-e',
          quando: agoraCad,
          usuario: operadorNome,
          campo: 'fluxo.envio_assessor',
          valorAnterior: '—',
          valorNovo:
              'Envio ao assessor jurídico registrado (início do fluxo até o setor competente)',
        ),
    ];

    final pastasCad = pastasAssessoramentoParaCadastroDto(dto);
    final trilhasIni = trilhasIniciaisParaPastas(pastasCad, dto.registradoEm);
    aplicarDirecionamentoAssessoresPastasCadastro(trilhasIni, dto);

    final l = Liminar(
      id: id,
      processoSigadoc: dto.processoSigadoc.trim(),
      processoApenso: opt(dto.processoApenso),
      processoInicial: opt(dto.processoInicial),
      valorCausa: dto.valorCausa,
      nomePaciente: nomeLista,
      cpfCns: legendaCpfCnsPaciente(
        cpfDigitos: pac.cpfDigitos,
        cnsDigitos: pac.cnsDigitos,
        legadoCpfCns: pac.cpfCns,
      ),
      sexoPaciente: pac.sexo,
      pacienteId: pac.id,
      categoriaRegistro: dto.categoriaRegistro,
      pacientesTodosIdsOrdenados: List<String>.from(ids),
      pacientesClassEtariaPorPacienteId:
          Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
              dto.pacientesClassEtariaPorPacienteId),
      representante: opt(dto.representante),
      componente: opt(dto.componente),
      especialidade: resEsp.isEmpty ? '—' : resEsp,
      procedimento: resProc.isEmpty ? '—' : resProc,
      atendimentoItens: List<LiminarAtendimentoItem>.from(dto.atendimentoItens),
      prioridade: dto.prioridade,
      prioridadeDpEstadual: dto.prioridadeDpEstadual,
      prioridadeDpP0Horas: dto.prioridadeDpP0Horas,
      faixaEtaria: dto.faixaEtaria.trim(),
      processoJudicial: dto.processoJudicial.trim(),
      numeroOficio: opt(dto.numeroOficio),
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
      setorCompetenteId: opt(dto.setorCompetenteId),
      classificacaoStatus: pre
          ? ClassificacaoStatusProcesso.sobrestado
          : ClassificacaoStatusProcesso.atendimentoInicialPrestado,
      classificacaoSituacao: dto.classificacaoSituacao,
      classificacaoSituacaoComplemento:
          opt(dto.classificacaoSituacaoComplemento),
      enviadaAssessorEm:
          dto.notificarAssessorParaInicioFluxo ? agoraCad : null,
      setorRecebeuEncaminhamentoEm: null,
      dataRecebimento: dto.dataRecebimento,
      meioRecebimento: dto.meioRecebimento.trim(),
      situacaoGeral: situacaoGeralAgregadaDasPastas(trilhasIni),
      registradoEm: dto.registradoEm,
      registranteNome: dto.registranteNome.trim(),
      registranteMatricula: dto.registranteMatricula.trim(),
      cadastranteUsuarioId:
          (operadorId != null && operadorId.trim().isNotEmpty)
              ? operadorId.trim()
              : null,
      dataRecebimentoAssessor: null,
      prazoFinal: prazo,
      documentoElaborado: null,
      dataEncaminhamentoSetor: null,
      prazoDadoSetorDias: null,
      dataRetornoSetor: null,
      manifestacaoSetor: null,
      status: StatusLiminar.aCumprir,
      andamento: pre ? 'Sobrestada (cadastro inicial)' : 'Cadastrada no sistema',
      situacaoAtual: pre
          ? 'Sobrestada — pendente complementação judicial (prazo/prioridades)'
          : 'Aguardando análise e distribuição',
      dataProtocoloCumprimento: null,
      tipoCumprimento: null,
      numeroProtocolo: null,
      observacoesCumprimento: null,
      dataManifestacaoAutos: null,
      protocoloRegistro: protocoloReg,
      urgencia: dto.urgencia,
      ligadaSecretarioSaudeMt: pre ? false : dto.ligadaSecretarioSaudeMt,
      historico: hist,
      fluxoPastas: trilhasIni,
      chatInterno: const [],
    );
    final refFluxo = dto.processoJudicial.trim().isNotEmpty
        ? dto.processoJudicial.trim()
        : nomeLista.trim();
    if (dto.notificarAssessorParaInicioFluxo) {
      _alertas.insert(
        0,
        AlertaLiminar(
          id: 'al-fluxo-$id',
          tipoBadge: 'Fluxo',
          titulo: 'Nova liminar — assessor jurídico',
          mensagem:
              '$refFluxo: use Liminares para abrir o processo e registrar o recebimento.',
          criadoEm: agoraCad,
          liminarId: id,
          destinatarioUsuarioId: dto.assessorJuridicoId?.trim().isNotEmpty == true
              ? dto.assessorJuridicoId!.trim()
              : null,
        ),
      );
    }
    if (!pre) {
      final setoresAlerta = await listarSetoresLiminar(apenasAtivos: true);
      final nomePacienteAlerta = nomeLista;
      var seq = 0;
      const fallbackCadastro = <String>{};
      for (final pasta in pastasCad) {
        final uids = destinatariosAlertaNovaLiminarNaPasta(
          pasta: pasta,
          assessorPastaDirecionadoUsuarioId: dto.assessorPastaDirecionadoUsuarioId,
          pastasDefinirAssessorDepois: dto.pastasDefinirAssessorDepois,
          usuarioIdsQuandoSemAssessorDirecionado: fallbackCadastro,
        );
        for (final uid in uids) {
          final t = uid.trim();
          if (t.isEmpty) continue;
          _alertas.insert(
            0,
            AlertaLiminar(
              id: 'al-${pasta.tipoBadge}-$id-${seq++}',
              tipoBadge: pasta.tipoBadge,
              titulo: pasta.tituloAlertaNovoCadastro(),
              mensagem: pasta.mensagemAlertaNovoCadastro(
                refIdentificacaoLiminar: refFluxo,
                nomePaciente: nomePacienteAlerta,
                setores: setoresAlerta,
                objetoNestaCompetencia:
                    resumoObjetosPedidosNaCadastroDto(dto, pasta),
              ),
              criadoEm: agoraCad,
              liminarId: id,
              destinatarioUsuarioId: t,
            ),
          );
        }
      }
    }
    _items.insert(0, l);
    _syncStatuses();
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
    final i = _items.indexWhere((e) => e.id == liminarId);
    if (i < 0) throw StateError('Liminar não encontrada.');
    final antiga = _items[i];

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

    final pre = dto.categoriaRegistro == CategoriaRegistroLiminar.preliminar;
    final nomeLista = _mockNomePacientesLista(dto.pacientesTodosIdsOrdenados);

    final prazo = pre
        ? null
        : calcularPrazoFinalPorClassificacao(
            dto.dataRecebimento,
            dto.prioridade,
            dto.prioridadeDpEstadual,
            prioridadeDpP0Horas: dto.prioridadeDpP0Horas,
          );

    final classificacaoResolvida = dto.categoriaRegistro ==
            CategoriaRegistroLiminar.preliminar
        ? ClassificacaoStatusProcesso.sobrestado
        : (antiga.isPreliminar
            ? ClassificacaoStatusProcesso.atendimentoInicialPrestado
            : (antiga.classificacaoStatus ??
                ClassificacaoStatusProcesso.atendimentoInicialPrestado));
    final pastas = pastasAssessoramentoParaCadastroDto(dto);
    final refTrilha = antiga.registradoEm ?? antiga.dataRecebimento;
    final merged = mergeTrilhasAposEdicaoCadastro(
      atuais: antiga.fluxoPastas,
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
    final novoHist = List<HistoricoAlteracaoLiminar>.from(antiga.historico);
    if (historicoAdicionalAntesDaEdicao != null && historicoAdicionalAntesDaEdicao.isNotEmpty) {
      novoHist.addAll(historicoAdicionalAntesDaEdicao);
    }
    novoHist.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agoraHist.millisecondsSinceEpoch}-edit',
        quando: agoraHist,
        usuario: editorNome.trim(),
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

    String? opt(String? s) {
      if (s == null) return null;
      final t = s.trim();
      return t.isEmpty ? null : t;
    }

    final assessorId = dto.assessorJuridicoId?.trim();
    final resEsp = resumoEspecialidadesColuna(dto.atendimentoItens).trim();
    final resProc = resumoProcedimentosColuna(dto.atendimentoItens).trim();

    final nova = Liminar(
      id: antiga.id,
      processoSigadoc: dto.processoSigadoc.trim(),
      processoApenso: opt(dto.processoApenso),
      processoInicial: opt(dto.processoInicial),
      valorCausa: dto.valorCausa,
      nomePaciente: nomeLista,
      cpfCns: legendaCpfCnsPaciente(
        cpfDigitos: pac.cpfDigitos,
        cnsDigitos: pac.cnsDigitos,
        legadoCpfCns: pac.cpfCns,
      ),
      sexoPaciente: pac.sexo,
      pacienteId: pac.id,
      categoriaRegistro: dto.categoriaRegistro,
      pacientesTodosIdsOrdenados: List<String>.from(dto.pacientesTodosIdsOrdenados),
      pacientesClassEtariaPorPacienteId:
          Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
              dto.pacientesClassEtariaPorPacienteId),
      representante: opt(dto.representante),
      componente: opt(dto.componente),
      especialidade: resEsp.isEmpty ? '—' : resEsp,
      procedimento: resProc.isEmpty ? '—' : resProc,
      atendimentoItens: List<LiminarAtendimentoItem>.from(dto.atendimentoItens),
      prioridade: dto.prioridade,
      prioridadeDpEstadual: dto.prioridadeDpEstadual,
      prioridadeDpP0Horas: dto.prioridadeDpP0Horas,
      faixaEtaria: dto.faixaEtaria.trim(),
      processoJudicial: dto.processoJudicial.trim(),
      numeroOficio: opt(dto.numeroOficio),
      natureza: dto.natureza.dbValue,
      patrono: opt(dto.patrono),
      vara: dto.vara.trim(),
      comarca: dto.comarca.trim(),
      assessorJuridicoId: (assessorId == null || assessorId.isEmpty) ? '' : assessorId,
      assessorJuridicoNome: dto.assessorJuridicoNome.trim().isEmpty
          ? '—'
          : dto.assessorJuridicoNome.trim(),
      tecnicoResponsavelId: antiga.tecnicoResponsavelId,
      tecnicoResponsavelNome: antiga.tecnicoResponsavelNome,
      setorCompetente: opt(dto.setorCompetente),
      setorCompetenteId: opt(dto.setorCompetenteId),
      classificacaoStatus: classificacaoResolvida,
      classificacaoSituacao: dto.classificacaoSituacao,
      classificacaoSituacaoComplemento: opt(dto.classificacaoSituacaoComplemento),
      enviadaAssessorEm: antiga.enviadaAssessorEm,
      setorRecebeuEncaminhamentoEm: antiga.setorRecebeuEncaminhamentoEm,
      dataRecebimento: dto.dataRecebimento,
      meioRecebimento: dto.meioRecebimento.trim(),
      situacaoGeral: situacaoGeralAgregadaDasPastas(merged),
      registradoEm: antiga.registradoEm,
      registranteNome: antiga.registranteNome,
      registranteMatricula: antiga.registranteMatricula,
      cadastranteUsuarioId: antiga.cadastranteUsuarioId,
      dataRecebimentoAssessor: antiga.dataRecebimentoAssessor,
      prazoFinal: prazo,
      documentoElaborado: antiga.documentoElaborado,
      dataEncaminhamentoSetor: antiga.dataEncaminhamentoSetor,
      prazoDadoSetorDias: antiga.prazoDadoSetorDias,
      dataRetornoSetor: antiga.dataRetornoSetor,
      manifestacaoSetor: antiga.manifestacaoSetor,
      status: antiga.status,
      andamento: antiga.andamento,
      situacaoAtual: antiga.situacaoAtual,
      dataProtocoloCumprimento: antiga.dataProtocoloCumprimento,
      tipoCumprimento: antiga.tipoCumprimento,
      numeroProtocolo: antiga.numeroProtocolo,
      observacoesCumprimento: antiga.observacoesCumprimento,
      dataManifestacaoAutos: antiga.dataManifestacaoAutos,
      protocoloRegistro: antiga.protocoloRegistro,
      urgencia: dto.urgencia,
      ligadaSecretarioSaudeMt: pre ? false : dto.ligadaSecretarioSaudeMt,
      anexos: List<AnexoLiminar>.from(antiga.anexos),
      historico: novoHist,
      fluxoPastas: merged,
      chatInterno: List<LiminarMensagemChatInterno>.from(antiga.chatInterno),
    );
    _items[i] = nova;
    _syncStatuses();
    _notify();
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
      final pend = l.titulosPastasPendentesCumprimento(await listarSetoresLiminar());

      l.historico.add(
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
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
      if (todas) {
        l.dataProtocoloCumprimento = dto.dataCumprimento;
        l.tipoCumprimento = dto.tipoCumprimento;
        l.numeroProtocolo = dto.numeroProtocolo;
        l.observacoesCumprimento = dto.observacoes;
        l.status = StatusLiminar.cumprida;
        l.andamento =
            'Cumprida em todas as pastas citadas (${dto.dataCumprimento.day}/${dto.dataCumprimento.month}/${dto.dataCumprimento.year})';
        l.situacaoAtual = 'Cumprimento protocolado (todas as pastas)';
      } else {
        l.status = StatusLiminar.emCumprimento;
        l.andamento = 'Cumprida parcialmente — pendente: ${pend.join(', ')}';
        l.situacaoAtual = 'Cumprida parcialmente — aguardando: ${pend.join(', ')}';
      }
      _syncStatuses();
      _notify();
      return;
    }

    l.dataProtocoloCumprimento = dto.dataCumprimento;
    l.tipoCumprimento = dto.tipoCumprimento;
    l.numeroProtocolo = dto.numeroProtocolo;
    l.observacoesCumprimento = dto.observacoes;
    l.status = StatusLiminar.cumprida;
    l.andamento = 'Cumprida registrada em ${dto.dataCumprimento.day}/${dto.dataCumprimento.month}/${dto.dataCumprimento.year}';
    l.situacaoAtual = 'Cumprimento protocolado';
    for (final t in l.fluxoPastas) {
      t.situacaoCumprimento = SituacaoGeralLiminar.cumprido;
    }
    l.situacaoGeral = l.fluxoPastas.isEmpty
        ? SituacaoGeralLiminar.cumprido
        : situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    l.historico.add(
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
    _cacheComarcasTjmt ??= List.from(comarcasTjmtMock());
    return List.from(_cacheComarcasTjmt!);
  }

  void _materializarVarasMockParaEdicao(String comarcaId, int codigo) {
    if (_varasTjmtEditaveisPorComarca.containsKey(comarcaId)) return;
    final seed = varasTjmtMockParaComarcaComId(comarcaId, codigo);
    _varasTjmtEditaveisPorComarca[comarcaId] =
        seed.isNotEmpty ? List.from(seed) : <LiminarVaraTjmt>[];
  }

  LiminarComarcaTjmt? _comarcaMockPorId(String id) {
    final list = _cacheComarcasTjmt;
    if (list == null) return null;
    try {
      return list.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<LiminarVaraTjmt>> listarVarasTjMtPorComarca(
    String comarcaId, {
    int? codigoTjmt,
  }) async {
    if (_varasTjmtEditaveisPorComarca.containsKey(comarcaId)) {
      final copy = List<LiminarVaraTjmt>.from(_varasTjmtEditaveisPorComarca[comarcaId]!);
      copy.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return copy;
    }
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
        c.id: (_varasTjmtEditaveisPorComarca[c.id]?.isNotEmpty ?? false) ||
            (!_varasTjmtEditaveisPorComarca.containsKey(c.id) &&
                varasTjmtMockParaComarca('tjmt-com-${c.codigo}').isNotEmpty),
    };
  }

  @override
  Future<LiminarComarcaTjmt> inserirComarcaTjmt({
    required int codigo,
    required String nome,
    required String categoria,
    int? sortOrder,
  }) async {
    await listarComarcasTjMt();
    final so = sortOrder ?? codigo;
    if (so < 1 || so > 999) {
      throw ArgumentError('sort_order inválido para mock ($so).');
    }
    if (_cacheComarcasTjmt!.any((c) => c.codigo == codigo)) {
      throw StateError('Já existe comarca com código $codigo (mock).');
    }
    final id = 'tjmt-mock-${DateTime.now().microsecondsSinceEpoch}';
    final c = LiminarComarcaTjmt(
      id: id,
      codigo: codigo,
      nome: nome.trim(),
      categoria: categoria,
    );
    _cacheComarcasTjmt!.add(c);
    _cacheComarcasTjmt!.sort((a, b) => a.codigo.compareTo(b.codigo));
    return c;
  }

  @override
  Future<LiminarComarcaTjmt> atualizarComarcaTjmt({
    required String id,
    required int codigo,
    required String nome,
    required String categoria,
    required int sortOrder,
  }) async {
    await listarComarcasTjMt();
    if (sortOrder < 1 || sortOrder > 999) {
      throw ArgumentError('sort_order inválido para mock ($sortOrder).');
    }
    final i = _cacheComarcasTjmt!.indexWhere((c) => c.id == id);
    if (i < 0) throw StateError('Comarca não encontrada (mock).');
    if (_cacheComarcasTjmt!.any((c) => c.codigo == codigo && c.id != id)) {
      throw StateError('Código $codigo já usado por outra comarca (mock).');
    }
    final prev = _cacheComarcasTjmt![i];
    final atualizado = LiminarComarcaTjmt(
      id: id,
      codigo: codigo,
      nome: nome.trim(),
      categoria: categoria,
      latitude: prev.latitude,
      longitude: prev.longitude,
    );
    _cacheComarcasTjmt![i] = atualizado;
    _cacheComarcasTjmt!.sort((a, b) => a.codigo.compareTo(b.codigo));
    return atualizado;
  }

  @override
  Future<LiminarComarcaTjmt> atualizarCoordenadasComarcaTjmt({
    required String id,
    double? latitude,
    double? longitude,
  }) async {
    await listarComarcasTjMt();
    final i = _cacheComarcasTjmt!.indexWhere((c) => c.id == id);
    if (i < 0) throw StateError('Comarca não encontrada (mock).');
    final prev = _cacheComarcasTjmt![i];
    final atualizado = LiminarComarcaTjmt(
      id: prev.id,
      codigo: prev.codigo,
      nome: prev.nome,
      categoria: prev.categoria,
      latitude: latitude,
      longitude: longitude,
    );
    _cacheComarcasTjmt![i] = atualizado;
    return atualizado;
  }

  @override
  Future<void> excluirComarcaTjmt(String id) async {
    await listarComarcasTjMt();
    _cacheComarcasTjmt!.removeWhere((c) => c.id == id);
    _varasTjmtEditaveisPorComarca.remove(id);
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
    final com = _comarcaMockPorId(comarcaId);
    if (com == null) {
      throw StateError('Comarca não encontrada (mock).');
    }
    _materializarVarasMockParaEdicao(comarcaId, com.codigo);
    final lista = _varasTjmtEditaveisPorComarca[comarcaId]!;
    if (lista.any((v) => v.sortOrder == sortOrder)) {
      throw StateError('Já existe vara com ordem $sortOrder nesta comarca (mock).');
    }
    final id = '$comarcaId-vara-mock-${DateTime.now().microsecondsSinceEpoch}';
    final v = LiminarVaraTjmt(
      id: id,
      comarcaId: comarcaId,
      nome: nome.trim(),
      sortOrder: sortOrder,
      endereco: _nullIfEmpty(endereco),
      cidadeUfCep: _nullIfEmpty(cidadeUfCep),
      telefones: _nullIfEmpty(telefones),
      email: _nullIfEmpty(email),
      horarioFuncionamento: _nullIfEmpty(horarioFuncionamento),
      ehPlantao: ehPlantao,
      latitude: latitude,
      longitude: longitude,
    );
    lista.add(v);
    lista.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return v;
  }

  String? _nullIfEmpty(String? s) {
    final t = s?.trim();
    if (t == null || t.isEmpty) return null;
    return t;
  }

  @override
  Future<LiminarVaraTjmt> atualizarVaraTjmt(LiminarVaraTjmt vara) async {
    final com = _comarcaMockPorId(vara.comarcaId);
    if (com == null) throw StateError('Comarca não encontrada (mock).');
    _materializarVarasMockParaEdicao(vara.comarcaId, com.codigo);
    final lista = _varasTjmtEditaveisPorComarca[vara.comarcaId]!;
    final i = lista.indexWhere((v) => v.id == vara.id);
    if (i < 0) throw StateError('Vara não encontrada (mock).');
    if (lista.any((v) => v.sortOrder == vara.sortOrder && v.id != vara.id)) {
      throw StateError('Ordem ${vara.sortOrder} já usada (mock).');
    }
    lista[i] = vara;
    lista.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return vara;
  }

  @override
  Future<void> excluirVaraTjmt({
    required String comarcaId,
    required String varaId,
  }) async {
    final com = _comarcaMockPorId(comarcaId);
    if (com == null) return;
    _materializarVarasMockParaEdicao(comarcaId, com.codigo);
    _varasTjmtEditaveisPorComarca[comarcaId]
        ?.removeWhere((v) => v.id == varaId);
  }

  @override
  int contarLiminaresComComarcaVaraTexto({
    required String comarcaRotulo,
    required String varaNome,
  }) {
    var n = 0;
    for (final l in _items) {
      if (l.comarca.trim() == comarcaRotulo.trim() &&
          l.vara.trim() == varaNome.trim()) {
        n++;
      }
    }
    return n;
  }

  @override
  List<LiminarContagemPorComarcaVara> contagemLiminaresAgrupadaComarcaVara() {
    final map = <String, int>{};
    for (final l in _items) {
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
    var n = 0;
    for (var i = 0; i < _items.length; i++) {
      final l = _items[i];
      if (l.comarca.trim() != a) continue;
      n++;
      _items[i] = l.comComarcaVara(comarca: b, vara: l.vara);
    }
    onChanged?.call();
    return n;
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
    var n = 0;
    for (var i = 0; i < _items.length; i++) {
      final l = _items[i];
      if (l.comarca.trim() != c || l.vara.trim() != va) continue;
      n++;
      _items[i] = l.comComarcaVara(comarca: l.comarca, vara: vn);
    }
    onChanged?.call();
    return n;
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
    final i = _items.indexWhere((e) => e.id == liminarId);
    if (i < 0) throw StateError('Liminar não encontrada.');
    final l = _items[i];
    final anteriorId = l.assessorJuridicoId.trim();
    if (nid == anteriorId) {
      throw StateError('O assessor selecionado já está vinculado a esta liminar.');
    }
    final anteriorNome = l.assessorJuridicoNome.trim();
    final agora = DateTime.now();
    final obs = observacao?.trim();
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico);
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
    _items[i] = l.comAssessorJuridicoEHistorico(
      assessorJuridicoId: nid,
      assessorJuridicoNome: nnome,
      historico: novos,
    );
    onChanged?.call();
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
    final i = _items.indexWhere((e) => e.id == liminarId);
    if (i < 0) throw StateError('Liminar não encontrada.');
    final l = _items[i];
    final anteriorId = (l.tecnicoResponsavelId ?? '').trim();
    if (nid == anteriorId) {
      throw StateError('O técnico selecionado já está vinculado a esta liminar.');
    }
    final anteriorNome = (l.tecnicoResponsavelNome ?? '').trim();
    final agora = DateTime.now();
    final obs = observacao?.trim();
    final novos = List<HistoricoAlteracaoLiminar>.from(l.historico);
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
    _items[i] = l.comTecnicoResponsavelSetorEHistorico(
      tecnicoResponsavelId: nid,
      tecnicoResponsavelNome: nnome,
      historico: novos,
    );
    onChanged?.call();
  }

  @override
  Future<List<LiminarRepresentante>> listarRepresentantesLiminar({
    String? filtro,
    int limit = 300,
  }) async {
    var out = List<LiminarRepresentante>.from(_representantes)
      ..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    final f = filtro?.trim().toLowerCase();
    if (f != null && f.isNotEmpty) {
      out = out.where((r) => r.nome.toLowerCase().contains(f)).toList();
    }
    if (out.length > limit) {
      out = out.sublist(0, limit);
    }
    return out;
  }

  @override
  Future<String> obterOuCadastrarRepresentanteLiminar(String nomeBruto) async {
    final norm = nomeTitleCase(nomeBruto.trim());
    if (norm.isEmpty) {
      throw ArgumentError('Nome do representante vazio.');
    }
    final key = norm.toLowerCase().trim();
    for (final r in _representantes) {
      if (r.nome.toLowerCase().trim() == key) return r.nome;
    }
    _repIdSeq += 1;
    _representantes.add(
      LiminarRepresentante(id: 'rep-mock-$_repIdSeq', nome: norm),
    );
    return norm;
  }

  @override
  Future<List<LiminarSetor>> listarSetoresLiminar({bool apenasAtivos = true}) async {
    var list = List<LiminarSetor>.from(_setores);
    if (apenasAtivos) {
      list = list.where((s) => s.ativo).toList();
    }
    list.sort((a, b) {
      final c = a.sortOrder.compareTo(b.sortOrder);
      if (c != 0) return c;
      return a.sigla.toUpperCase().compareTo(b.sigla.toUpperCase());
    });
    return list;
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
    _setorSeq += 1;
    final cat = categoria?.trim();
    final ap = assessoramentoPasta;
    final pastaOk = ap != null && ap >= 1 && ap <= 5 ? ap : null;
    final ass = (assessoresPastaUsuarioIds ?? const <String>[])
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final resp = (responsaveisSetorUsuarioIds ?? const <String>[])
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final arn = assessorPastaContatoNome?.trim();
    final are = assessorPastaContatoEmail?.trim();
    final s = LiminarSetor(
      id: 'setor-mock-$_setorSeq',
      sigla: sigla.trim(),
      descricao: descricao.trim(),
      competencias: competencias.trim(),
      categoria: (cat == null || cat.isEmpty) ? null : cat,
      ativo: ativo,
      sortOrder: sortOrder,
      assessoramentoPasta: pastaOk,
      assessoresPastaUsuarioIds: ass,
      responsaveisSetorUsuarioIds: resp,
      assessorPastaContatoNome: (arn == null || arn.isEmpty) ? null : arn,
      assessorPastaContatoEmail: (are == null || are.isEmpty) ? null : are,
      subpastasAssessoramento:
          List<LiminarSubpastaNivel1>.from(subpastasAssessoramento),
      subpastasSetor: List<LiminarSubpastaNivel1>.from(subpastasSetor),
    );
    _setores.add(s);
    _notify();
  }

  @override
  Future<void> atualizarLiminarSetor(LiminarSetor setor) async {
    final i = _setores.indexWhere((e) => e.id == setor.id);
    if (i < 0) return;
    _setores[i] = setor;
    _notify();
  }

  @override
  Future<void> toggleAtivoLiminarSetor(String setorId, {required bool ativo}) async {
    final i = _setores.indexWhere((e) => e.id == setorId);
    if (i < 0) return;
    _setores[i] = _setores[i].copyWith(ativo: ativo);
    _notify();
  }

  @override
  Future<void> excluirLiminarSetor(String setorId) async {
    final setor = _setores.where((s) => s.id == setorId).firstOrNull;
    if (setor?.assessoramentoPasta != null) {
      throw Exception(
        'Setores vinculados a uma pasta de assessoramento não podem ser excluídos.',
      );
    }
    final vinculadas = contarLiminaresComSetorId(setorId);
    if (vinculadas > 0) {
      throw Exception(
        'Não é possível excluir: $vinculadas liminar(es) vinculada(s) a este setor.',
      );
    }
    _setores.removeWhere((e) => e.id == setorId);
    _notify();
  }

  @override
  int contarLiminaresComSetorId(String setorId) {
    final sid = setorId.trim();
    if (sid.isEmpty) return 0;
    return _items.where((l) => l.setorCompetenteId?.trim() == sid).length;
  }

  @override
  Future<void> registrarAberturaFluxoSeAplicavel(
    String liminarId, {
    String? usuarioId,
    required String usuarioNome,
    String? setorOperadorCompetenteId,
    SisLiminarPerfilOperador? perfilOperadorLiminar,
  }) async {
    final l = getById(liminarId);
    if (l == null) return;
    final agora = DateTime.now();
    final uid = usuarioId?.trim();
    final aid = l.assessorJuridicoId.trim();
    if (uid != null &&
        uid.isNotEmpty &&
        uid == aid &&
        l.enviadaAssessorEm != null &&
        l.dataRecebimentoAssessor == null) {
      l.dataRecebimentoAssessor = agora;
      l.historico.add(
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-ass',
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
      l.setorRecebeuEncaminhamentoEm = agora;
      l.historico.add(
        HistoricoAlteracaoLiminar(
          id: 'h-${agora.millisecondsSinceEpoch}-set',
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
    final setoresLista = List<LiminarSetor>.from(_setores);

    if (uid != null && uid.isNotEmpty) {
      final leituras = registrarLeituraAssessorDaPastaPorUsuario(
        fluxoPastas: l.fluxoPastas,
        setores: setoresLista,
        usuarioId: uid,
        agora: agora,
      );
      for (final n in leituras) {
        var titulo = 'Pasta $n';
        for (final p in PastaAssessoramento.values) {
          if (p.numero == n) {
            titulo = p.tituloAmigavel;
            break;
          }
        }
        l.historico.add(
          HistoricoAlteracaoLiminar(
            id: 'h-${agora.millisecondsSinceEpoch}-assp$n',
            quando: agora,
            usuario: usuarioNome,
            campo: 'fluxo_pasta.$n.assessor_leu',
            valorAnterior: '—',
            valorNovo: 'Assessor da pasta registrou leitura ($titulo)',
          ),
        );
      }
    }

    if ((perfil == SisLiminarPerfilOperador.responsavelSetor &&
            sop != null &&
            sop.isNotEmpty) ||
        (uid != null && uid.isNotEmpty)) {
      final sopEff =
          perfil == SisLiminarPerfilOperador.responsavelSetor ? sop : null;
      final registros = registrarRecebimentoPastasPorResponsavelDoSetor(
        fluxoPastas: l.fluxoPastas,
        setores: setoresLista,
        usuarioId: uid,
        setorOperadorCompetenteId: sopEff,
        agora: agora,
      );
      for (final r in registros) {
        final n = r.pastaNumero;
        l.historico.add(
          HistoricoAlteracaoLiminar(
            id: 'h-${agora.millisecondsSinceEpoch}-sr$n',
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

    if (l.fluxoPastas.isNotEmpty) {
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    }

    _syncStatuses();
    _notify();
  }

  @override
  Future<void> assessorEncaminharAoSetorCompetente(AssessorEncaminharSetorDto dto) async {
    final l = getById(dto.liminarId);
    if (l == null) return;
    final agora = DateTime.now();
    l.documentoElaborado = dto.documentoElaborado.trim();
    l.dataEncaminhamentoSetor = agora;
    l.prazoDadoSetorDias = dto.prazoDadoSetorDias;
    l.andamento = 'Encaminhado ao setor competente';
    l.situacaoAtual = 'Aguardando retorno do setor';
    l.historico.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agora.millisecondsSinceEpoch}-enc',
        quando: agora,
        usuario: dto.usuarioNome,
        campo: 'fluxo.encaminhamento_setor',
        valorAnterior: '—',
        valorNovo:
            'Documento encaminhado ao setor · prazo ${dto.prazoDadoSetorDias} dia(s)',
      ),
    );
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> setorAtualizarFluxoMarcacao(SetorAtualizacaoFluxoDto dto) async {
    final l = getById(dto.liminarId);
    if (l == null) return;
    final agora = DateTime.now();
    final par = classificacaoAposMarcador(l, dto.marcador);
    l.classificacaoStatus = par.$1;
    l.classificacaoSituacao = par.$2;
    if (dto.classificacaoSituacaoComplemento != null) {
      l.classificacaoSituacaoComplemento =
          dto.classificacaoSituacaoComplemento!.trim().isEmpty
              ? null
              : dto.classificacaoSituacaoComplemento!.trim();
    }
    if (dto.situacaoCumprimentoPorPasta.isNotEmpty) {
      for (final e in dto.situacaoCumprimentoPorPasta.entries) {
        for (final t in l.fluxoPastas) {
          if (t.pasta.numero == e.key) {
            t.situacaoCumprimento = e.value;
            break;
          }
        }
      }
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    } else if (dto.situacaoGeralQuandoSemPastas != null) {
      l.situacaoGeral = dto.situacaoGeralQuandoSemPastas!;
    }
    l.historico.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agora.millisecondsSinceEpoch}-marc',
        quando: agora,
        usuario: dto.usuarioNome,
        campo: 'fluxo.marcacao_setor',
        valorAnterior: '—',
        valorNovo: dto.marcador.labelPt,
      ),
    );
    l.situacaoAtual = 'Atualizado pelo setor · ${dto.marcador.labelPt}';
    if (dto.numeroProtocolo != null && dto.numeroProtocolo!.trim().isNotEmpty) {
      l.numeroProtocolo = dto.numeroProtocolo!.trim();
    }
    if (dto.dataProtocoloCumprimento != null) {
      l.dataProtocoloCumprimento = dto.dataProtocoloCumprimento;
      l.status = StatusLiminar.cumprida;
      l.andamento = 'Cumprimento protocolado (setor)';
    }
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> registrarAcaoOperacionalTrilhaPasta(RegistroAcaoOperacionalTrilhaDto dto) async {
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
    final agora = DateTime.now();
    aplicarAcaoOperacionalTrilhaPasta(
      trilha,
      dto.acao,
      agora.toUtc(),
      textoManifestacaoCumprimentoParcial: dto.textoManifestacaoCumprimentoParcial,
    );
    if (l.fluxoPastas.isNotEmpty) {
      l.situacaoGeral = situacaoGeralAgregadaDasPastas(l.fluxoPastas);
    }
    l.historico.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agora.millisecondsSinceEpoch}-op',
        quando: agora,
        usuario: dto.usuarioNome,
        campo: 'fluxo.operacional_pasta_${dto.pastaNumero}',
        valorAnterior: '—',
        valorNovo: labelAcaoOperacional(dto.acao),
      ),
    );
    if (dto.acao == AcaoOperacionalTrilhaPasta.vagaInformarAssessorDesfecho) {
      const fallbackInf = <String>{};
      final destInf = destinatariosAlertaAssessorNaTrilhaOuFallback(
        trilha: trilha,
        usuarioIdsQuandoSemAssessorDirecionado: fallbackInf,
      );
      if (destInf.isEmpty) {
        // Sem assessor direcionado e sem fallback mock — não gera alerta «broadcast».
      } else {
        for (final uid in destInf) {
          final t = uid.trim();
          if (t.isEmpty) continue;
          _alertas.insert(
            0,
            liminarAlertaInformouAssessorPastaInMemory(
              liminarId: l.id,
              trilha: trilha,
              processoSigadoc: l.processoSigadoc,
              nomePaciente: l.nomePaciente,
              criadoEm: agora,
              destinatarioUsuarioId: t,
            ),
          );
        }
      }
    }
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> registrarComunicacaoTrilhaPasta(RegistroComunicacaoTrilhaDto dto) async {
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
    final p = dto.papel.trim().toLowerCase() == 'setor' ? 'setor' : 'assessor';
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
    l.situacaoAtual = 'Comunicação · Pasta ${dto.pastaNumero}';
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> enviarMensagemChatInternoLiminar(EnviarMensagemChatInternoLiminarDto dto) async {
    final l = getById(dto.liminarId);
    if (l == null) return;
    final tx = dto.texto.trim();
    if (tx.isEmpty) return;
    final agora = DateTime.now();
    l.chatInterno.add(
      LiminarMensagemChatInterno(
        id: 'chat-${agora.millisecondsSinceEpoch}',
        texto: tx,
        usuarioNome: dto.usuarioNome.trim(),
        usuarioMatricula: dto.usuarioMatricula.trim(),
        quando: agora.toUtc(),
        pastaNumero: dto.pastaNumero,
        papel: dto.papel,
      ),
    );
    l.historico.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agora.millisecondsSinceEpoch}-chat',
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
    l.situacaoAtual = 'Nova mensagem no chat interno';
    _syncStatuses();
    _notify();
  }

  LiminarTrilhaPasta? _mockTrilhaPorNumero(Liminar l, int pastaNumero) {
    for (final t in l.fluxoPastas) {
      if (t.pasta.numero == pastaNumero) return t;
    }
    return null;
  }

  @override
  Future<void> tramitarNotificarAssessorPasta(TramiteNotificarAssessorPastaDto dto) async {
    final l = getById(dto.liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _mockTrilhaPorNumero(l, dto.pastaNumero);
    if (trilha == null) throw StateError('Pasta não citada nesta liminar.');
    if (trilha.tramiteSolicitacaoAoAssessorEm != null) {
      throw StateError('Esta pasta já foi encaminhada ao assessor. Use o trâmite atual.');
    }
    final agora = DateTime.now().toUtc();
    trilha.tramiteSolicitacaoAoAssessorEm = agora;
    trilha.tramitePendencia = 'assessor';
    l.historico.add(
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
    l.situacaoAtual = 'Trâmite · Pasta ${dto.pastaNumero} · aguardando assessor';
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> tramitarAssessorEnviarAoSetor(TramiteAssessorEnviarSetorDto dto) async {
    final l = getById(dto.liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _mockTrilhaPorNumero(l, dto.pastaNumero);
    if (trilha == null) throw StateError('Pasta não citada nesta liminar.');
    final agora = DateTime.now().toUtc();
    if (trilha.tramiteSolicitacaoAoAssessorEm == null) {
      trilha.tramiteSolicitacaoAoAssessorEm = agora;
      trilha.tramitePendencia = 'assessor';
      l.historico.add(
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
    final agoraFim = DateTime.now().toUtc();
    l.historico.add(
      HistoricoAlteracaoLiminar(
        id: 'h-${agoraFim.millisecondsSinceEpoch}-tas',
        quando: agoraFim,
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
    l.situacaoAtual = 'Trâmite · Pasta ${dto.pastaNumero} · aguardando setor';
    var destinatarios = destinatariosAlertaEnvioAssessorAoSetor(
      visivelTodoSetor: destino.visivelTodos,
      destinatariosExplicitosIds: destino.destinatarioIds,
      responsaveisSetorIds: setorPasta?.responsaveisSetorUsuarioIds ?? const [],
      assessoresPastaIds: setorPasta?.assessoresPastaUsuarioIds ?? const [],
    );
    final refLimEnvio = l.processoJudicial.trim().isNotEmpty
        ? l.processoJudicial.trim()
        : l.nomePaciente.trim();
    final siglaSetor = setorPasta?.sigla.trim().isNotEmpty == true
        ? setorPasta!.sigla.trim()
        : trilha.pasta.setorEncaminhamentoResolvido(setores);
    final natureza = NaturezaLiminar.fromDb(l.natureza);
    final extrajudicial = natureza == NaturezaLiminar.extrajudicial;
    final prefixoTitulo = extrajudicial ? '[EXTRAJUDICIAL] ' : '';
    final prefixoMsg = extrajudicial
        ? 'IMPORTANTE — Liminar EXTRAJUDICIAL (sem processo judicial CNJ). '
        : '';
    final tituloAl =
        '$prefixoTitulo${trilha.pasta.tipoBadge}: encaminhamento ao setor ($siglaSetor)';
    final msgAl = '$prefixoMsg'
        'O assessor da pasta (${trilha.pasta.tituloAmigavel}) enviou dados ao setor $siglaSetor. '
        'Referência: $refLimEnvio · Paciente: ${l.nomePaciente.trim()}. '
        'Abra a liminar na aba «Fluxo e trâmites das pastas».';
    var seqAl = 0;
    for (final raw in destinatarios) {
      final uDest = raw.trim();
      if (uDest.isEmpty) continue;
      _alertas.insert(
        0,
        AlertaLiminar(
          id: 'al-envset-${l.id}-${dto.pastaNumero}-${seqAl++}-${agoraFim.millisecondsSinceEpoch}',
          tipoBadge: trilha.pasta.tipoBadge,
          titulo: tituloAl,
          mensagem: msgAl,
          criadoEm: agoraFim,
          liminarId: l.id,
          destinatarioUsuarioId: uDest,
        ),
      );
    }
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> tramitarSetorEnviarAoAssessor(TramiteSetorEnviarAssessorDto dto) async {
    final l = getById(dto.liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _mockTrilhaPorNumero(l, dto.pastaNumero);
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
    l.historico.add(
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
    l.situacaoAtual = 'Trâmite · Pasta ${dto.pastaNumero} · aguardando assessor';
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> retificarHistoricoTramiteDetalhe(
      RetificarHistoricoTramiteDetalheDto dto) async {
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
    l.historico[idxEvento] = novoEv;

    final m = RegExp(
      r'^tramite\.pasta\.(\d+)\.(assessor_para_setor|setor_para_assessor)$',
    ).firstMatch(ev.campo);
    if (m != null && syncFluxo) {
      final n = int.parse(m.group(1)!);
      final tipo = m.group(2)!;
      final trilha = _mockTrilhaPorNumero(l, n);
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
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> tramitarSetorInicioSemEnvioAssessor(
      TramiteSetorInicioSemEnvioAssessorDto dto) async {
    final l = getById(dto.liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _mockTrilhaPorNumero(l, dto.pastaNumero);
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
    l.historico.add(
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
    l.situacaoAtual =
        'Trâmite · Pasta ${dto.pastaNumero} · setor iniciou sem envio do assessor';
    _syncStatuses();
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
    final liIdx = _items.indexWhere((e) => e.id == liminarId);
    if (liIdx < 0) throw StateError('Liminar não encontrada.');
    final l = _items[liIdx];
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
    final novos = List<LiminarAtendimentoItem>.from(l.atendimentoItens);
    novos[idx] = item.copyMarcandoCompetenciaInativa();
    novos.add(novoItem);
    final pastas =
        pastasAssessoramentoParaItensEComponente(novos, l.componente);
    final refTrilha = l.registradoEm ?? l.dataRecebimento;
    final merged = mergeTrilhasAposEdicaoCadastro(
      atuais: l.fluxoPastas,
      pastasDesejadas: pastas,
      referenciaNovaPasta: refTrilha,
    );
    final l2 = l.comListaAtendimentoRecalculada(novos);
    l2.fluxoPastas
      ..clear()
      ..addAll(merged);
    final agora = DateTime.now().toUtc();
    l2.historico.add(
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
    l2.situacaoGeral = situacaoGeralAgregadaDasPastas(l2.fluxoPastas);
    LiminarTrilhaPasta? trilhaDest;
    for (final t in l2.fluxoPastas) {
      if (t.pasta.numero == destRef.numero) {
        trilhaDest = t;
        break;
      }
    }
    var definirDepoisTx = false;
    String? aidTx;
    if (trilhaDest != null) {
      definirDepoisTx = trilhaDest.definirAssessorPastaDepois;
      aidTx = trilhaDest.assessorDirecionadoUsuarioId?.trim();
    }
    const fallbackTx = <String>{};
    final uidsTx = <String>{};
    if (!definirDepoisTx && aidTx != null && aidTx.isNotEmpty) {
      uidsTx.add(aidTx);
    }
    if (uidsTx.isEmpty) uidsTx.addAll(fallbackTx);
    final refLim = l2.processoJudicial.trim().isNotEmpty
        ? l2.processoJudicial.trim()
        : l2.nomePaciente.trim();
    void insTx({String? dest}) {
      _alertas.insert(
        0,
        AlertaLiminar(
          id:
              'al-tx-${l2.id}-${dest ?? 'all'}-${agora.millisecondsSinceEpoch}',
          tipoBadge: destRef.tipoBadge,
          titulo: 'Competência transferida · ${destRef.tipoBadge}',
          mensagem:
              '$refLim — ${l2.nomePaciente}: o item «${novoItem.displayLabel}» passou a esta pasta '
              '(transferência registrada por ${usuarioNome.trim()}).',
          criadoEm: agora,
          liminarId: l2.id,
          destinatarioUsuarioId: dest,
        ),
      );
    }

    if (uidsTx.isEmpty) {
      // Sem destinatário específico no mock.
    } else {
      for (final uid in uidsTx) {
        insTx(dest: uid);
      }
    }
    _items[liIdx] = l2;
    _syncStatuses();
    _notify();
  }

  @override
  Future<void> informarEmCumprimentoPasta({
    required String liminarId,
    required int pastaNumero,
    required String usuarioNome,
    String? usuarioMatricula,
  }) async {
    final l = getById(liminarId);
    if (l == null) throw StateError('Liminar não encontrada.');
    final trilha = _mockTrilhaPorNumero(l, pastaNumero);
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
    l.historico.add(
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
    _syncStatuses();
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
    for (var i = 0; i < _items.length; i++) {
      final l = _items[i];
      final pr = previewPadronizacaoDescricaoInsumo([l], a);
      if (pr.ocorrenciasItens == 0) continue;
      final novos = aplicarPadronizacaoDescricaoInsumo(l.atendimentoItens, a, n);
      _items[i] = l.comListaAtendimentoRecalculada(novos);
      limAtualizadas++;
      itensAlterados += pr.ocorrenciasItens;
    }
    await LiminarInsumoDescricoesPrefs.substituirTextoNaListaLocal(a, n);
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
    final l = getById(liminarId);
    if (l == null) return;
    final v = subpastaFolhaId?.trim();
    final novo = (v == null || v.isEmpty) ? null : v;
    for (final t in l.fluxoPastas) {
      if (t.pasta.numero == pastaNumero) {
        t.subpastaFolhaId = novo;
        break;
      }
    }
    _syncStatuses();
    _notify();
  }
}

/// Espelha dados do cadastro de [p] em [l] (listagens de liminares).
Liminar _liminarEspelhoPacienteMock(Liminar l, LiminarPaciente p) {
  return Liminar(
    id: l.id,
    processoSigadoc: l.processoSigadoc,
    processoApenso: l.processoApenso,
    processoInicial: l.processoInicial,
    valorCausa: l.valorCausa,
    nomePaciente: p.nomeCompleto,
    cpfCns: legendaCpfCnsPaciente(
      cpfDigitos: p.cpfDigitos,
      cnsDigitos: p.cnsDigitos,
      legadoCpfCns: p.cpfCns,
    ),
    sexoPaciente: p.sexo,
    pacienteId: p.id,
    categoriaRegistro: l.categoriaRegistro,
    pacientesTodosIdsOrdenados: List<String>.from(l.pacientesTodosIdsOrdenados),
    pacientesClassEtariaPorPacienteId:
        Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
            l.pacientesClassEtariaPorPacienteId),
    cadastranteUsuarioId: l.cadastranteUsuarioId,
    representante: l.representante,
    componente: l.componente,
    especialidade: l.especialidade,
    procedimento: l.procedimento,
    prioridade: l.prioridade,
    prioridadeDpEstadual: l.prioridadeDpEstadual,
    faixaEtaria: l.faixaEtaria,
    processoJudicial: l.processoJudicial,
    numeroOficio: l.numeroOficio,
    natureza: l.natureza,
    patrono: l.patrono,
    vara: l.vara,
    comarca: l.comarca,
    assessorJuridicoId: l.assessorJuridicoId,
    assessorJuridicoNome: l.assessorJuridicoNome,
    tecnicoResponsavelId: l.tecnicoResponsavelId,
    tecnicoResponsavelNome: l.tecnicoResponsavelNome,
    setorCompetente: l.setorCompetente,
    setorCompetenteId: l.setorCompetenteId,
    classificacaoStatus: l.classificacaoStatus,
    classificacaoSituacao: l.classificacaoSituacao,
    classificacaoSituacaoComplemento: l.classificacaoSituacaoComplemento,
    enviadaAssessorEm: l.enviadaAssessorEm,
    setorRecebeuEncaminhamentoEm: l.setorRecebeuEncaminhamentoEm,
    dataRecebimento: l.dataRecebimento,
    meioRecebimento: l.meioRecebimento,
    situacaoGeral: l.situacaoGeral,
    registradoEm: l.registradoEm,
    registranteNome: l.registranteNome,
    registranteMatricula: l.registranteMatricula,
    dataRecebimentoAssessor: l.dataRecebimentoAssessor,
    prazoFinal: l.prazoFinal,
    documentoElaborado: l.documentoElaborado,
    dataEncaminhamentoSetor: l.dataEncaminhamentoSetor,
    prazoDadoSetorDias: l.prazoDadoSetorDias,
    dataRetornoSetor: l.dataRetornoSetor,
    manifestacaoSetor: l.manifestacaoSetor,
    status: l.status,
    andamento: l.andamento,
    situacaoAtual: l.situacaoAtual,
    dataProtocoloCumprimento: l.dataProtocoloCumprimento,
    tipoCumprimento: l.tipoCumprimento,
    numeroProtocolo: l.numeroProtocolo,
    observacoesCumprimento: l.observacoesCumprimento,
    dataManifestacaoAutos: l.dataManifestacaoAutos,
    protocoloRegistro: l.protocoloRegistro,
    urgencia: l.urgencia,
    ligadaSecretarioSaudeMt: l.ligadaSecretarioSaudeMt,
    atendimentoItens: List<LiminarAtendimentoItem>.from(l.atendimentoItens),
    anexos: List<AnexoLiminar>.from(l.anexos),
    historico: List<HistoricoAlteracaoLiminar>.from(l.historico),
    fluxoPastas: List<LiminarTrilhaPasta>.from(l.fluxoPastas),
    chatInterno: List<LiminarMensagemChatInterno>.from(l.chatInterno),
  );
}

List<LiminarSetor> _liminarSetoresMockSeed() {
  LiminarSetor s(
    String id,
    String sigla,
    String desc,
    String comp,
    String cat,
    int ord,
    int assessoramentoPasta, {
    required List<String> assessoresPastaUsuarioIds,
    required List<String> responsaveisSetorUsuarioIds,
    String? assessorPastaContatoNome,
    String? assessorPastaContatoEmail,
    List<LiminarSubpastaNivel1> subpastasAssessoramento = const [],
    List<LiminarSubpastaNivel1> subpastasSetor = const [],
  }) =>
      LiminarSetor(
        id: id,
        sigla: sigla,
        descricao: desc,
        competencias: comp,
        categoria: cat,
        ativo: true,
        sortOrder: ord,
        assessoramentoPasta: assessoramentoPasta,
        assessoresPastaUsuarioIds: assessoresPastaUsuarioIds,
        responsaveisSetorUsuarioIds: responsaveisSetorUsuarioIds,
        assessorPastaContatoNome: assessorPastaContatoNome,
        assessorPastaContatoEmail: assessorPastaContatoEmail,
        subpastasAssessoramento: subpastasAssessoramento,
        subpastasSetor: subpastasSetor,
      );
  return [
    s(
      'set-mock-saf',
      'SAF',
      'Secretaria Adjunta de Fazenda / apoio financeiro',
      'Pasta 1 — medicamentos e insumos: andamento financeiro e execução.',
      'administrativo',
      1,
      1,
      assessoresPastaUsuarioIds: const ['usr-1'],
      responsaveisSetorUsuarioIds: const ['usr-2'],
      assessorPastaContatoNome: 'Assessor pasta (demo)',
      assessorPastaContatoEmail: 'saf.pasta1@exemplo.mt.gov.br',
      subpastasAssessoramento: const [
        LiminarSubpastaNivel1(
          id: 'mock-sp-a1',
          titulo: 'Padronização e insumos',
          filhos: [
            LiminarSubpastaFolha(
              id: 'mock-sp-a1-f1',
              titulo: 'Alto custo / componente especial',
              assessoresPastaUsuarioIds: ['usr-1'],
            ),
            LiminarSubpastaFolha(
              id: 'mock-sp-a1-f2',
              titulo: 'Demais medicamentos',
              assessoresPastaUsuarioIds: [],
            ),
          ],
        ),
      ],
      subpastasSetor: const [
        LiminarSubpastaNivel1(
          id: 'mock-sp-s1',
          titulo: 'Execução orçamentária',
          filhos: [
            LiminarSubpastaFolha(
              id: 'mock-sp-s1-f1',
              titulo: 'Equipe financeira A',
              responsaveisSetorUsuarioIds: ['usr-2'],
            ),
          ],
        ),
      ],
    ),
    s(
      'set-mock-atcrue',
      'ATCRUE',
      'Controle e regulação (ATCRUE)',
      'Pasta 2 — procedimentos: tramitação e acompanhamento técnico.',
      'interno',
      2,
      2,
      assessoresPastaUsuarioIds: const ['usr-3'],
      responsaveisSetorUsuarioIds: const ['usr-4'],
      assessorPastaContatoNome: 'Assessor pasta (demo)',
      assessorPastaContatoEmail: 'atcrue.pasta2@exemplo.mt.gov.br',
    ),
    s(
      'set-mock-home-care',
      'HOME CARE',
      'Home Care — continuidade assistencial domiciliar',
      'Pasta 3 — home care: acompanhamento da trilha e encaminhamentos.',
      'saude_mt',
      3,
      3,
      assessoresPastaUsuarioIds: const ['usr-5'],
      responsaveisSetorUsuarioIds: const ['tec-1'],
      assessorPastaContatoNome: 'Assessor pasta (demo)',
      assessorPastaContatoEmail: 'homecare.pasta3@exemplo.mt.gov.br',
    ),
    s(
      'set-mock-cridac',
      'CRIDAC',
      'Centro de Reabilitação Integral Dom Aquino Corrêa',
      'Pasta 4 — acolhimento / CRIDAC: continuidade de cuidados.',
      'saude_mt',
      4,
      4,
      assessoresPastaUsuarioIds: const ['usr-2'],
      responsaveisSetorUsuarioIds: const ['usr-1'],
      assessorPastaContatoNome: 'Assessor pasta (demo)',
      assessorPastaContatoEmail: 'cridac.pasta4@exemplo.mt.gov.br',
    ),
    s(
      'set-mock-naj',
      'NAJ',
      'Núcleo de Assessoramento Jurídico',
      'Pasta 5 — especialidade médica: assessoramento e andamento jurídico da pasta.',
      'juridico',
      5,
      5,
      assessoresPastaUsuarioIds: const ['usr-4'],
      responsaveisSetorUsuarioIds: const ['usr-3'],
      assessorPastaContatoNome: 'Assessor pasta (demo)',
      assessorPastaContatoEmail: 'naj.pasta5@exemplo.mt.gov.br',
    ),
  ];
}

List<Liminar> _seedLiminares() {
  final agora = DateTime.now();
  String id(int n) => 'lim-${n.toString().padLeft(4, '0')}';

  SituacaoGeralLiminar situacaoGeralDeStatus(StatusLiminar st) {
    if (st == StatusLiminar.cumprida) return SituacaoGeralLiminar.cumprido;
    if (st == StatusLiminar.emCumprimento ||
        st == StatusLiminar.emCumprimentoParcial) {
      return SituacaoGeralLiminar.emCumprimento;
    }
    return SituacaoGeralLiminar.naoCumprido;
  }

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
    String? setorCompetenteId,
    ClassificacaoSituacaoTipo? classificacaoSituacao,
    String? classificacaoSituacaoComplemento,
  }) {
    final pf = prazo ?? calcularPrazoFinalPorClassificacao(receb, prio, prioDp);
    final sexoPac = n % 2 == 0 ? 'F' : 'M';
    final docDigits = (10000000000 + n).toString();
    final cpfFmt = formatarDigitosCpfOuCns(docDigits);
    return Liminar(
      id: id(n),
      processoSigadoc: sigadoc,
      processoApenso: null,
      processoInicial: null,
      valorCausa: valor ?? 11200,
      nomePaciente: paciente,
      cpfCns: cpfFmt,
      sexoPaciente: sexoPac,
      pacienteId: 'pac-seed-$n',
      categoriaRegistro: CategoriaRegistroLiminar.liminar,
      pacientesTodosIdsOrdenados: ['pac-seed-$n'],
      representante: null,
      componente: 'Medicamento',
      especialidade: esp,
      procedimento: proc,
      prioridade: prio,
      prioridadeDpEstadual: prioDp,
      faixaEtaria: FaixaEtariaLiminar.adulto.dbValue,
      processoJudicial: '0005789-01.2024.8.05.${n.toString().padLeft(4, '0')}',
      numeroOficio: 'OFÍCIO Nº $n/2026/DGP/SETOR',
      natureza: 'JUDICIAL',
      patrono: 'Dr. Tiago Guimarães - OAB/BA 23456',
      vara: '5ª Vara da Fazenda Pública',
      comarca: comarca,
      assessorJuridicoId: assessor,
      assessorJuridicoNome: assessorNome,
      tecnicoResponsavelId: 'tec-1',
      tecnicoResponsavelNome: 'Farmacêutico João Alves',
      setorCompetente: setor ?? 'SAF',
      setorCompetenteId: setorCompetenteId ?? 'set-mock-saf',
      classificacaoStatus: ClassificacaoStatusProcesso.atendimentoInicialPrestado,
      classificacaoSituacao: classificacaoSituacao,
      classificacaoSituacaoComplemento: classificacaoSituacaoComplemento,
      enviadaAssessorEm: null,
      setorRecebeuEncaminhamentoEm: null,
      dataRecebimento: receb,
      meioRecebimento: 'SigaDoc',
      situacaoGeral: situacaoGeralDeStatus(status),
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
      protocoloRegistro: 'REG-SES-SEED-${n.toString().padLeft(6, '0')}',
      urgencia: urg,
      ligadaSecretarioSaudeMt: false,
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
      fluxoPastas: [
        LiminarTrilhaPasta(
          pasta: PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta1),
          alertaGeradoEm: receb,
          assessorVisualizouEm: receb.add(const Duration(hours: 1)),
          situacaoCumprimento: situacaoGeralDeStatus(status),
        ),
      ],
      chatInterno: const [],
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
      setorCompetenteId: 'set-mock-saf',
      classificacaoSituacao: ClassificacaoSituacaoTipo.sus,
      classificacaoSituacaoComplemento: 'Medicamento de alto custo — componente especializado',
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
