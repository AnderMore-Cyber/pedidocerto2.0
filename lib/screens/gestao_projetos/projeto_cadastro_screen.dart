import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../modules/gestao_projetos/services/projetos_date_bounds_service.dart';
import '../../modules/gestao_projetos/services/projeto_visibilidade_ses.dart';
import '../../modules/gestao_projetos/services/tap_hierarquia_codigo.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/expandable_multiline_field.dart';
import 'projetos_form_dialogs.dart';
import 'tap_pdf_preview_screen.dart';

String _fmtData(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String? _fmtDataHora(DateTime? d) {
  if (d == null) return null;
  return DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(d.toLocal());
}

/// Largura máxima do editor de plano no desktop (telas largas aproveitam melhor o espaço).
const double _kPlanoListaLarguraMax = 1280;

/// Cadastro / edição do Termo de Abertura + plano (etapas → entregas → tarefas) + pessoas no plano.
class ProjetoCadastroScreen extends StatefulWidget {
  const ProjetoCadastroScreen({
    super.key,
    this.projetoExistente,
    this.createdBy,
    this.embedded = false,
    this.usuarioLogado,
    this.permitirEdicaoPlanoForaRascunho = false,
  });

  final ProjectModel? projetoExistente;
  final String? createdBy;

  /// Quando true, omitir AppBar (uso dentro do [SesProjetosShell]).
  final bool embedded;

  /// Usuário da sessão: registro do TAP (nome, cargo, matrícula, unidade) e trilha de aprovação.
  final UsuarioModel? usuarioLogado;

  /// Legado: a aba Plano usa as mesmas regras do workspace (equipe RACI, gestor, etc.);
  /// este flag não altera mais essa permissão (mantido por compatibilidade de chamadas).
  final bool permitirEdicaoPlanoForaRascunho;

  @override
  State<ProjetoCadastroScreen> createState() => _ProjetoCadastroScreenState();
}

class _ProjetoCadastroScreenState extends State<ProjetoCadastroScreen>
    with SingleTickerProviderStateMixin {
  final _repo = GestaoProjetosRepository();
  final _usuarioRepo = UsuarioRepository();

  late TabController _tabs;

  /// Última versão persistida (inclui snapshot do TAP e trilha).
  ProjectModel? _projetoSalvo;

  late TextEditingController _nome;
  late TextEditingController _descricao;
  late TextEditingController _orgao;
  late TextEditingController _justificativa;
  late TextEditingController _objetivos;
  late TextEditingController _escopoInclui;
  late TextEditingController _escopoExclui;
  late TextEditingController _orcamento;
  late TextEditingController _alinhamento;
  late TextEditingController _sei;
  late TextEditingController _pncp;

  TipoProjetoPublico? _tipo;
  StatusProjetoPublico _status = StatusProjetoPublico.rascunho;
  DateTime _ini = DateTime.now();
  DateTime _fim = DateTime.now().add(const Duration(days: 90));

  String? _patrocinadorId;
  String? _gerenteId;
  String? _patrocinadorNomeManual;
  String? _gerenteNomeManual;
  String? _patrocinadorLabel;
  String? _gerenteLabel;

  String _projetoId = '';
  final List<ProjetoRiscoInicial> _riscos = [];
  String? _erroForm;

  List<TeamModel> _times = [];
  ProjectTree? _planoArvore;
  bool _planoCarregando = false;

  /// Mantém etapas/entregas expandidas após salvar ou recarregar o plano (`_carregarPlano`).
  final PageStorageBucket _planoListaPageStorageBucket = PageStorageBucket();

  /// Cadastro de usuários para responsáveis do plano (cargo, matrícula).
  Map<String, UsuarioModel> _usuariosResponsaveisPlano = {};
  bool _carregandoDadosRespPlano = false;

  /// Usuários em `team_members` — único universo para patrocinador, gestor e responsáveis do plano.
  Set<String> _membrosTimesIds = {};

  bool _projetoEstrategico = false;
  bool _planoSimples = false;
  int? _gutGravidade;
  int? _gutUrgencia;
  int? _gutTendencia;

  /// Membro do time **Alta Gestão** (homologação do TAP no painel dedicado).
  bool _membroAltaGestao = false;

  /// Equipe formal do projeto (aba Equipe no workspace / `project_team_members`).
  List<ProjectTeamMemberModel> _equipeProjeto = [];

  /// Termo de abertura, envio do TAP e botões **Salvar** / rascunho: criador ou Alta Gestão.
  bool get _usuarioPodeEditarTermoTapCompleto {
    if (_projetoId.isEmpty) return true;
    final u = widget.usuarioLogado?.id;
    if (u == null || u.isEmpty) return false;
    final criador =
        _projetoSalvo?.createdBy ?? widget.projetoExistente?.createdBy;
    if (criador != null && criador.isNotEmpty && criador == u) return true;
    return _membroAltaGestao;
  }

  /// Etapas, entregas e tarefas: mesmo critério do workspace (equipe RACI, gestor, patrocinador, etc.).
  bool get _usuarioPodeOperarNoPlanoProjeto {
    final u = widget.usuarioLogado?.id;
    if (u == null || u.isEmpty) return false;
    if (_membroAltaGestao) return true;
    final p = _projetoSalvo ?? widget.projetoExistente;
    if (p == null) return true;
    if (p.createdBy != null && p.createdBy == u) return true;
    if (p.gerenteProjetoId == u) return true;
    if (p.patrocinadorId == u) return true;
    if (_equipeProjeto.any((m) => m.usuarioId == u)) return true;
    final tree = _planoArvore;
    if (tree != null && usuarioEhResponsavelEmAlgumaTarefa(tree, u)) {
      return true;
    }
    return false;
  }

  bool get _termoSomenteLeitura =>
      _projetoId.isNotEmpty && !_usuarioPodeEditarTermoTapCompleto;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    final p = widget.projetoExistente;
    _projetoSalvo = p;
    _nome = TextEditingController(text: p?.nome ?? '');
    _descricao = TextEditingController(text: p?.descricao ?? '');
    _orgao = TextEditingController(text: p?.orgaoUnidade ?? '');
    _justificativa = TextEditingController(text: p?.justificativa ?? '');
    _objetivos = TextEditingController(text: p?.objetivos ?? '');
    final legEsc = (p?.escopo ?? '').trim();
    final inc = (p?.escopoInclui ?? '').trim();
    final exc = (p?.escopoExclui ?? '').trim();
    _escopoInclui = TextEditingController(
      text: inc.isNotEmpty ? p!.escopoInclui! : legEsc,
    );
    _escopoExclui = TextEditingController(
      text: exc.isNotEmpty ? p!.escopoExclui! : '',
    );
    _orcamento = TextEditingController(
      text: p?.orcamentoEstimado != null ? p!.orcamentoEstimado!.toStringAsFixed(2) : '',
    );
    _alinhamento = TextEditingController(text: p?.alinhamentoEstrategico ?? '');
    _sei = TextEditingController(text: p?.seiNumeroProcesso ?? '');
    _pncp = TextEditingController(text: p?.pncpIdentificador ?? '');
    if (p != null) {
      _projetoId = p.id;
      _tipo = TipoProjetoPublico.fromDb(p.tipoProjeto);
      _status = p.status;
      _ini = p.dataInicio;
      _fim = p.dataFim;
      _patrocinadorId = p.patrocinadorId;
      _gerenteId = p.gerenteProjetoId;
      _patrocinadorNomeManual =
          p.patrocinadorId != null ? null : p.patrocinadorNomeManual;
      _gerenteNomeManual =
          p.gerenteProjetoId != null ? null : p.gerenteProjetoNomeManual;
      _riscos.addAll(p.riscosIniciais);
      _carregarNomesResponsaveis();
      _carregarPlano();
      _projetoEstrategico = p.projetoEstrategico;
      _planoSimples = p.planoSimples;
      _gutGravidade = p.gutGravidade;
      _gutUrgencia = p.gutUrgencia;
      _gutTendencia = p.gutTendencia;
    }
    _carregarMembrosTimesIds();
    _carregarMembroAltaGestao();
  }

  Future<void> _carregarMembroAltaGestao() async {
    final id = widget.usuarioLogado?.id;
    if (id == null || id.isEmpty) return;
    try {
      final ok = await _repo.usuarioMembroAltaGestao(id);
      if (mounted) setState(() => _membroAltaGestao = ok);
    } catch (_) {
      if (mounted) setState(() => _membroAltaGestao = false);
    }
  }

  Future<void> _carregarMembrosTimesIds() async {
    try {
      final s = await _repo.listarUsuarioIdsMembrosDeAlgumTime();
      if (mounted) setState(() => _membrosTimesIds = s);
    } catch (_) {
      if (mounted) setState(() => _membrosTimesIds = {});
    }
  }

  /// Responsáveis já usados no plano (etapa/entrega/tarefa), restritos a membros de times.
  Map<String, String> _responsaveisRapidosPlanoTarefa() =>
      responsaveisPlanoVisiveisParaTarefa(responsaveisUnicosDoPlano(_planoArvore), _membrosTimesIds);

  bool get _podeEditarPlanoNoTap {
    if (_projetoId.isEmpty) return true;
    if (_status == StatusProjetoPublico.encerrado ||
        _status == StatusProjetoPublico.cancelado) {
      return false;
    }
    return _usuarioPodeOperarNoPlanoProjeto;
  }

  Future<void> _carregarPlano() async {
    if (_projetoId.isEmpty) {
      setState(() => _planoCarregando = true);
      try {
        final results = await Future.wait([
          _repo.listarTimes(),
          _repo.listarUsuarioIdsMembrosDeAlgumTime(),
        ]);
        if (!mounted) return;
        setState(() {
          _times = results[0] as List<TeamModel>;
          _membrosTimesIds = results[1] as Set<String>;
          _planoArvore = null;
          _equipeProjeto = [];
          _planoCarregando = false;
        });
      } catch (_) {
        if (mounted) setState(() => _planoCarregando = false);
      }
      return;
    }
    // Não trocar a aba Plano por um spinner só para atualizar a árvore: isso
    // removia os [ExpansionTile] e fechava todas as etapas/entregas ao salvar.
    final refreshSilencioso = _planoArvore != null;
    if (!refreshSilencioso) {
      setState(() => _planoCarregando = true);
    }
    try {
      var equipe = <ProjectTeamMemberModel>[];
      try {
        equipe = await _repo.listarEquipeProjeto(_projetoId);
      } catch (_) {}
      final results = await Future.wait([
        _repo.listarTimes(),
        _repo.carregarArvoreProjeto(_projetoId),
        _repo.listarUsuarioIdsMembrosDeAlgumTime(),
      ]);
      if (!mounted) return;
      final tree = results[1] as ProjectTree?;
      setState(() {
        _times = results[0] as List<TeamModel>;
        _planoArvore = tree;
        _membrosTimesIds = results[2] as Set<String>;
        _equipeProjeto = equipe;
        _planoCarregando = false;
      });
      await _carregarDadosUsuariosDoPlano(tree);
    } catch (_) {
      if (mounted) setState(() => _planoCarregando = false);
    }
  }

  Set<String> _idsResponsaveisPlano(ProjectTree? tree) {
    final ids = <String>{};
    if (tree == null) return ids;
    for (final at in tree.areas) {
      final id = at.area.responsavelId?.trim();
      if (id != null && id.isNotEmpty) ids.add(id);
      for (final dt in at.demands) {
        final id2 = dt.demand.responsavelId?.trim();
        if (id2 != null && id2.isNotEmpty) ids.add(id2);
        for (final tk in dt.tasks) {
          final id3 = tk.responsavelId?.trim();
          if (id3 != null && id3.isNotEmpty) ids.add(id3);
        }
      }
    }
    return ids;
  }

  Future<void> _carregarDadosUsuariosDoPlano(ProjectTree? tree) async {
    final ids = _idsResponsaveisPlano(tree);
    if (ids.isEmpty) {
      if (mounted) {
        setState(() {
          _usuariosResponsaveisPlano = {};
          _carregandoDadosRespPlano = false;
        });
      }
      return;
    }
    if (mounted) setState(() => _carregandoDadosRespPlano = true);
    try {
      final list = await _usuarioRepo.listarUsuariosPorIds(ids);
      if (!mounted) return;
      setState(() {
        _usuariosResponsaveisPlano = {
          for (final u in list)
            if (u.id != null) u.id!: u,
        };
        _carregandoDadosRespPlano = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _usuariosResponsaveisPlano = {};
          _carregandoDadosRespPlano = false;
        });
      }
    }
  }

  List<_AggRespPlano> _agregadosResponsaveisDoPlano() {
    final tree = _planoArvore;
    final byKey = <String, _AggRespPlano>{};
    if (tree == null) return [];

    void add(String? uid, String? nome, String? team) {
      final t = team?.trim();
      final tid = uid?.trim();
      final n = nome?.trim();
      if ((tid == null || tid.isEmpty) && (n == null || n.isEmpty)) return;
      final key = (tid != null && tid.isNotEmpty) ? tid : '__nome__${n!}';
      byKey.putIfAbsent(
        key,
        () => _AggRespPlano(
          chave: key,
          usuarioId: tid != null && tid.isNotEmpty ? tid : null,
          nomeFallback: n ?? '—',
        ),
      );
      final row = byKey[key]!;
      if (t != null && t.isNotEmpty) row.times.add(t);
    }

    for (final at in tree.areas) {
      final team = at.area.teamNome;
      add(at.area.responsavelId, at.area.responsavelNome, team);
      for (final dt in at.demands) {
        add(dt.demand.responsavelId, dt.demand.responsavelNome, team);
        for (final tk in dt.tasks) {
          add(tk.responsavelId, tk.responsavelNome, team);
        }
      }
    }

    final list = byKey.values.toList();
    list.sort((a, b) {
      final ua = a.usuarioId != null ? _usuariosResponsaveisPlano[a.usuarioId]?.nome : null;
      final ub = b.usuarioId != null ? _usuariosResponsaveisPlano[b.usuarioId]?.nome : null;
      final na = (ua ?? a.nomeFallback).toLowerCase();
      final nb = (ub ?? b.nomeFallback).toLowerCase();
      return na.compareTo(nb);
    });
    return list;
  }

  Widget _chipInclusaoAltaGestao() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.deepOrange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.deepOrange.shade200),
      ),
      child: Text(
        'Incl. pela Alta Gestão',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.deepOrange.shade900,
        ),
      ),
    );
  }

  /// Rótulo "n.m Nome" da entrega pré-requisito no plano atual.
  String? _legendaEntregaPredecessoraNoPlano(String? depDemandId) {
    final tree = _planoArvore;
    if (depDemandId == null || depDemandId.isEmpty || tree == null) return null;
    for (var ai = 0; ai < tree.areas.length; ai++) {
      final at = tree.areas[ai];
      for (var di = 0; di < at.demands.length; di++) {
        if (at.demands[di].demand.id == depDemandId) {
          final cod = TapHierarquiaCodigo.entrega(ai + 1, di + 1);
          return '$cod ${at.demands[di].demand.nome}';
        }
      }
    }
    return null;
  }

  Future<void> _recarregarProjetoDoServidor() async {
    if (_projetoId.isEmpty) return;
    final novo = await _repo.getProjetoPorId(_projetoId);
    if (!mounted || novo == null) return;
    setState(() {
      _projetoSalvo = novo;
      _status = novo.status;
      _patrocinadorId = novo.patrocinadorId;
      _gerenteId = novo.gerenteProjetoId;
      _patrocinadorNomeManual =
          novo.patrocinadorId != null ? null : novo.patrocinadorNomeManual;
      _gerenteNomeManual =
          novo.gerenteProjetoId != null ? null : novo.gerenteProjetoNomeManual;
      _projetoEstrategico = novo.projetoEstrategico;
      _planoSimples = novo.planoSimples;
      _gutGravidade = novo.gutGravidade;
      _gutUrgencia = novo.gutUrgencia;
      _gutTendencia = novo.gutTendencia;
      final nInc = (novo.escopoInclui ?? '').trim();
      final nLeg = (novo.escopo ?? '').trim();
      _escopoInclui.text = nInc.isNotEmpty ? novo.escopoInclui! : nLeg;
      _escopoExclui.text = (novo.escopoExclui ?? '').trim();
    });
    await _carregarNomesResponsaveis();
    await _carregarPlano();
  }

  Future<void> _carregarNomesResponsaveis() async {
    if (_patrocinadorId != null) {
      final u = await _usuarioRepo.getUsuarioById(_patrocinadorId!);
      if (mounted) {
        setState(() => _patrocinadorLabel = u?.nome);
      }
    } else {
      final m = _patrocinadorNomeManual?.trim();
      if (mounted) {
        setState(() => _patrocinadorLabel =
            (m != null && m.isNotEmpty) ? m : null);
      }
    }
    if (_gerenteId != null) {
      final u = await _usuarioRepo.getUsuarioById(_gerenteId!);
      if (mounted) {
        setState(() => _gerenteLabel = u?.nome);
      }
    } else {
      final m = _gerenteNomeManual?.trim();
      if (mounted) {
        setState(
            () => _gerenteLabel = (m != null && m.isNotEmpty) ? m : null);
      }
    }
  }

  String? _trimOuNull(String? s) {
    final t = s?.trim();
    if (t == null || t.isEmpty) return null;
    return t;
  }

  bool get _patrocinadorDefinido =>
      (_patrocinadorId != null && _patrocinadorId!.isNotEmpty) ||
      (_patrocinadorNomeManual != null &&
          _patrocinadorNomeManual!.trim().isNotEmpty);

  bool get _gerenteDefinido =>
      (_gerenteId != null && _gerenteId!.isNotEmpty) ||
      (_gerenteNomeManual != null && _gerenteNomeManual!.trim().isNotEmpty);

  @override
  void dispose() {
    _tabs.dispose();
    _nome.dispose();
    _descricao.dispose();
    _orgao.dispose();
    _justificativa.dispose();
    _objetivos.dispose();
    _escopoInclui.dispose();
    _escopoExclui.dispose();
    _orcamento.dispose();
    _alinhamento.dispose();
    _sei.dispose();
    _pncp.dispose();
    super.dispose();
  }

  ProjectModel _montarModelo() {
    double? orc;
    final o = _orcamento.text.trim().replaceAll(',', '.');
    if (o.isNotEmpty) orc = double.tryParse(o);

    final prev = _projetoSalvo ?? widget.projetoExistente;
    final u = widget.usuarioLogado;

    String? tapNome = prev?.tapRegistroNome;
    String? tapCargo = prev?.tapRegistroCargo;
    String? tapMat = prev?.tapRegistroMatricula;
    String? tapUni = prev?.tapRegistroUnidade;
    DateTime? tapEm = prev?.tapRegistroEm;
    final tapEnv = prev?.tapEnviadoEm;
    final tapApv = prev?.tapAprovadoEm;
    final tapApvPor = prev?.tapAprovadoPor;

    if (tapNome == null && u != null) {
      tapNome = u.nome;
      tapCargo = u.cargo;
      tapMat = u.matricula;
      tapUni = u.unidadeLotacao;
      tapEm = DateTime.now().toUtc();
    }

    return ProjectModel(
      id: _projetoId,
      nome: _nome.text.trim(),
      descricao: _descricao.text.trim().isEmpty ? null : _descricao.text.trim(),
      tipoProjeto: _tipo?.dbValue,
      dataInicio: _ini,
      dataFim: _fim,
      createdBy: widget.projetoExistente?.createdBy ?? widget.createdBy ?? prev?.createdBy,
      orgaoUnidade: _orgao.text.trim().isEmpty ? null : _orgao.text.trim(),
      justificativa: _justificativa.text.trim().isEmpty ? null : _justificativa.text.trim(),
      objetivos: _objetivos.text.trim().isEmpty ? null : _objetivos.text.trim(),
      escopo: _escopoInclui.text.trim().isEmpty ? null : _escopoInclui.text.trim(),
      escopoInclui: _escopoInclui.text.trim().isEmpty ? null : _escopoInclui.text.trim(),
      escopoExclui: _escopoExclui.text.trim().isEmpty ? null : _escopoExclui.text.trim(),
      tapSolicitacoesAltaGestao:
          prev?.tapSolicitacoesAltaGestao ?? const [],
      orcamentoEstimado: orc,
      patrocinadorId: _patrocinadorId,
      gerenteProjetoId: _gerenteId,
      patrocinadorNomeManual:
          _patrocinadorId != null ? null : _trimOuNull(_patrocinadorNomeManual),
      gerenteProjetoNomeManual:
          _gerenteId != null ? null : _trimOuNull(_gerenteNomeManual),
      alinhamentoEstrategico: _alinhamento.text.trim().isEmpty ? null : _alinhamento.text.trim(),
      riscosIniciais: List<ProjetoRiscoInicial>.from(_riscos),
      status: _status,
      seiNumeroProcesso: _sei.text.trim().isEmpty ? null : _sei.text.trim(),
      pncpIdentificador: _pncp.text.trim().isEmpty ? null : _pncp.text.trim(),
      tapRegistroNome: tapNome,
      tapRegistroCargo: tapCargo,
      tapRegistroMatricula: tapMat,
      tapRegistroUnidade: tapUni,
      tapRegistroEm: tapEm,
      tapEnviadoEm: tapEnv,
      tapAprovadoEm: tapApv,
      tapAprovadoPor: tapApvPor,
      projetoEstrategico: _projetoEstrategico,
      planoSimples: _planoSimples,
      gutGravidade: _gutGravidade,
      gutUrgencia: _gutUrgencia,
      gutTendencia: _gutTendencia,
    );
  }

  bool get _podeEscolherModoPlano => _projetoId.isEmpty;

  /// Plano mínimo para enviar o TAP à análise: ≥1 etapa e ≥1 entrega.
  bool _planoMinimoParaEnvio(ProjectTree? t) {
    if (t == null || t.areas.isEmpty) return false;
    for (final a in t.areas) {
      if (a.demands.isNotEmpty) return true;
    }
    return false;
  }

  /// Mantém o TAP como rascunho e salva (continuar depois em Meus rascunhos).
  Future<void> _salvarComoRascunho() async {
    setState(() => _status = StatusProjetoPublico.rascunho);
    await _salvarProjeto(salvarComoRascunho: true);
  }

  /// Atualiza a ficha do projeto no banco com os campos atuais do Termo (sem snackbars).
  /// Mantém TAP e plano alinhados para o workspace/Kanban após criar etapa/entrega/tarefa.
  Future<void> _atualizarProjetoComFormularioQuiet() async {
    if (_projetoId.isEmpty) return;
    if (!_usuarioPodeEditarTermoTapCompleto) return;
    final nome = _nome.text.trim();
    if (nome.isEmpty) return;
    final val = ProjetosDateBoundsService.validarIntervalo(
      inicio: _ini,
      fim: _fim,
      paiInicio: DateTime(2000),
      paiFim: DateTime(2100),
      entidade: 'Projeto',
    );
    if (val != null) return;
    try {
      await _repo
          .atualizarProjeto(_montarModelo().copyWith(id: _projetoId));
    } catch (_) {}
  }

  /// Garante [project_id] antes de gravar etapas/entregas/tarefas no plano.
  Future<bool> _garantirProjetoSalvoAntesDoPlano() async {
    if (_projetoId.isNotEmpty) return true;
    return _salvarProjeto(salvarComoRascunho: true, quiet: true);
  }

  /// Retorna `true` se persistiu com sucesso.
  Future<bool> _salvarProjeto({
    bool salvarComoRascunho = false,
    bool quiet = false,
  }) async {
    setState(() {
      _erroForm = null;
    });
    if (_projetoId.isNotEmpty && !_usuarioPodeEditarTermoTapCompleto) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Sem permissão para alterar este TAP: apenas quem cadastrou o termo '
              'ou membros da Alta Gestão podem editar.',
            ),
          ),
        );
      }
      return false;
    }
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _erroForm = 'Informe o nome do projeto.');
      return false;
    }
    final val = ProjetosDateBoundsService.validarIntervalo(
      inicio: _ini,
      fim: _fim,
      paiInicio: DateTime(2000),
      paiFim: DateTime(2100),
      entidade: 'Projeto',
    );
    if (val != null) {
      setState(() => _erroForm = val);
      return false;
    }

    final m = _montarModelo();
    try {
      if (_projetoId.isEmpty) {
        final criado = await _repo.criarProjeto(m);
        final id = criado.id;
        final prioridadeOk = criado.prioridadeGravada;
        if (!mounted) return false;
        final novo = await _repo.getProjetoPorId(id);
        setState(() {
          _projetoId = id;
          _projetoSalvo = novo;
          if (novo != null) {
            _status = novo.status;
            _planoSimples = novo.planoSimples;
          }
        });
        await _carregarPlano();
        if (!mounted) return false;
        final planoOk = _planoMinimoParaEnvio(_planoArvore);
        if (!quiet) {
          if (salvarComoRascunho) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  planoOk
                      ? 'Rascunho salvo. Retome quando quiser pelo menu Meus rascunhos.'
                      : (_planoSimples
                          ? 'Rascunho salvo. Inclua no Plano pelo menos uma entrega antes de enviar. Retome pelo menu Meus rascunhos.'
                          : 'Rascunho salvo. Inclua no Plano pelo menos uma etapa e uma entrega antes de enviar. '
                              'Retome pelo menu Meus rascunhos.'),
                ),
                action: planoOk
                    ? null
                    : SnackBarAction(
                        label: 'Abrir Plano',
                        onPressed: () {
                          if (_tabs.length > 1) _tabs.animateTo(1);
                        },
                      ),
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  planoOk
                      ? 'TAP gravado. Defina responsáveis e vínculos no Plano, se ainda não cadastrou.'
                      : (_planoSimples
                          ? 'TAP gravado. Acesse a aba Plano e inclua pelo menos uma entrega para poder enviar à análise.'
                          : 'TAP gravado. Acesse a aba Plano e inclua pelo menos uma etapa e uma entrega para poder enviar à análise.'),
                ),
                action: planoOk
                    ? null
                    : SnackBarAction(
                        label: 'Abrir Plano',
                        onPressed: () {
                          if (_tabs.length > 1) _tabs.animateTo(1);
                        },
                      ),
              ),
            );
          }
        }
        if (!quiet && !prioridadeOk) _snackMigracaoPrioridadePortfolio();
        return true;
      } else {
        final prioridadeOk = await _repo.atualizarProjeto(m.copyWith(id: _projetoId));
        if (!mounted) return false;
        final novo = await _repo.getProjetoPorId(_projetoId);
        if (novo != null) {
          setState(() {
            _projetoSalvo = novo;
            _status = novo.status;
            _planoSimples = novo.planoSimples;
          });
        }
        await _carregarPlano();
        if (!mounted) return false;
        final planoOk = _planoMinimoParaEnvio(_planoArvore);
        if (!quiet) {
          if (salvarComoRascunho) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  planoOk
                      ? 'Rascunho salvo. Retome quando quiser pelo menu Meus rascunhos.'
                      : (_planoSimples
                          ? 'Rascunho salvo. Complete o plano (pelo menos uma entrega) antes de enviar. Retome pelo menu Meus rascunhos.'
                          : 'Rascunho salvo. Complete o plano (etapa + entrega) antes de enviar. '
                              'Retome pelo menu Meus rascunhos.'),
                ),
                action: planoOk
                    ? null
                    : SnackBarAction(
                        label: 'Abrir Plano',
                        onPressed: () {
                          if (_tabs.length > 1) _tabs.animateTo(1);
                        },
                      ),
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  planoOk
                      ? 'TAP atualizado.'
                      : (_planoSimples
                          ? 'TAP atualizado. Complete o plano na aba Plano (pelo menos uma entrega) para enviar à análise.'
                          : 'TAP atualizado. Complete o plano na aba Plano (etapa + entrega) para enviar à análise.'),
                ),
                action: planoOk
                    ? null
                    : SnackBarAction(
                        label: 'Abrir Plano',
                        onPressed: () {
                          if (_tabs.length > 1) _tabs.animateTo(1);
                        },
                      ),
              ),
            );
          }
        }
        if (!quiet && !prioridadeOk) _snackMigracaoPrioridadePortfolio();
        return true;
      }
    } catch (e) {
      if (!mounted) return false;
      if (!quiet) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar: $e')),
        );
      }
      return false;
    }
  }

  Future<void> _enviarTapParaAnalise() async {
    if (_projetoId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Salve o TAP antes de enviar para análise.')),
      );
      return;
    }
    if (!_usuarioPodeEditarTermoTapCompleto) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Apenas quem cadastrou o TAP ou a Alta Gestão pode enviar para análise.',
          ),
        ),
      );
      return;
    }
    if (!_patrocinadorDefinido || !_gerenteDefinido) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Defina patrocinador e gestor no termo (buscar na base ou informar nome manualmente).',
          ),
        ),
      );
      return;
    }
    await _carregarPlano();
    if (!mounted) return;
    if (!_planoMinimoParaEnvio(_planoArvore)) {
      if (_tabs.length > 1) _tabs.animateTo(1);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _planoSimples
                ? 'Monte o plano na aba Plano: é necessário pelo menos uma entrega antes de enviar à análise.'
                : 'Monte o plano na aba Plano: é necessário pelo menos uma etapa e uma entrega antes de enviar à análise.',
          ),
          action: SnackBarAction(
            label: 'Aba Plano',
            onPressed: () {
              if (_tabs.length > 1) _tabs.animateTo(1);
            },
          ),
        ),
      );
      return;
    }
    if (_status != StatusProjetoPublico.rascunho) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Somente TAP em rascunho pode ser enviado para análise.')),
      );
      return;
    }
    final ok = await _salvarProjeto();
    if (!mounted || !ok) return;
    try {
      await _repo.enviarTapParaAnalise(_projetoId);
      await _recarregarProjetoDoServidor();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('TAP enviado para análise dos gestores.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _exportarTapPdf() async {
    if (_projetoId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Salve o TAP antes de gerar o PDF.')),
      );
      return;
    }
    final ok = await _salvarProjeto();
    if (!mounted || !ok) return;
    try {
      await _carregarPlano();
      if (!mounted) return;
      final p = _projetoSalvo;
      if (p == null) return;
      final nome = _nome.text.trim().replaceAll(RegExp(r'[^\w\-]+'), '_');
      final slug = nome.isEmpty ? _projetoId.substring(0, 8) : nome;
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (ctx) => TapPdfPreviewScreen(
            projeto: p,
            arvore: _planoArvore,
            pdfFileName: 'tap-$slug.pdf',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao gerar PDF: $e')),
        );
      }
    }
  }

  Future<void> _aprovarTapEIniciarExecucao() async {
    final u = widget.usuarioLogado;
    if (_projetoId.isEmpty || u?.id == null) return;
    final pode = u!.id == _patrocinadorId ||
        u.adminModuloProjetos ||
        u.isAdministrador ||
        _membroAltaGestao;
    if (!pode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Apenas o patrocinador cadastrado, administrador do sistema, administrador do módulo '
            'ou membro do time Alta Gestão pode aprovar o TAP.',
          ),
        ),
      );
      return;
    }
    if (_status != StatusProjetoPublico.emAnalise) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('O TAP precisa estar em análise para ser aprovado.')),
      );
      return;
    }
    try {
      await _repo.aprovarTapIniciarExecucao(_projetoId, u.id!);
      await _recarregarProjetoDoServidor();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('TAP aprovado. Projeto em execução.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _definirPatGerenteBusca({required bool patrocinador}) async {
    if (_membrosTimesIds.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não há usuários em times. Inclua em Gestão de times apenas pessoas com acesso '
            'aprovado ao módulo de projetos — ou use “Informar manualmente”.',
          ),
        ),
      );
      return;
    }
    final busca = TextEditingController();
    List<UsuarioModel> resultados = [];
    var primeiraCargaPatGer = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          if (primeiraCargaPatGer) {
            primeiraCargaPatGer = false;
            _usuarioRepo
                .buscarUsuariosParaProjetos(
                  '',
                  apenasIdsMembrosDeTimes: _membrosTimesIds,
                )
                .then((r) {
              if (ctx.mounted) setS(() => resultados = r);
            });
          }
          return AlertDialog(
            title: Text(patrocinador ? 'Patrocinador — buscar' : 'Gerente — buscar'),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Somente membros cadastrados em algum time (crivo do módulo).',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: busca,
                    decoration: const InputDecoration(
                      labelText: 'Filtrar por nome, CPF, cargo ou e-mail',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) async {
                      final r = await _usuarioRepo.buscarUsuariosParaProjetos(
                        v,
                        apenasIdsMembrosDeTimes: _membrosTimesIds,
                      );
                      setS(() => resultados = r);
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 220,
                    child: resultados.isEmpty
                        ? Center(
                            child: Text(
                              busca.text.trim().isEmpty
                                  ? 'Carregando lista de membros de times…'
                                  : 'Nenhum membro encontrado com esse filtro.',
                              textAlign: TextAlign.center,
                            ),
                          )
                        : ListView.builder(
                            itemCount: resultados.length,
                            itemBuilder: (_, i) {
                              final u = resultados[i];
                              return ListTile(
                                title: Text(u.nome),
                                subtitle: Text(
                                  [u.cargo, u.documento, u.email]
                                      .whereType<String>()
                                      .where((s) => s.isNotEmpty)
                                      .join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () {
                                  if (u.id == null) return;
                                  setState(() {
                                    if (patrocinador) {
                                      _patrocinadorId = u.id;
                                      _patrocinadorNomeManual = null;
                                      _patrocinadorLabel = u.nome;
                                    } else {
                                      _gerenteId = u.id;
                                      _gerenteNomeManual = null;
                                      _gerenteLabel = u.nome;
                                    }
                                  });
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
            ],
          );
        },
      ),
    );
    busca.dispose();
  }

  Future<void> _definirPatGerenteManual({required bool patrocinador}) async {
    final existente = patrocinador
        ? (_patrocinadorNomeManual ?? _patrocinadorLabel ?? '')
        : (_gerenteNomeManual ?? _gerenteLabel ?? '');
    final ctrl = TextEditingController(text: existente);
    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          patrocinador
              ? 'Patrocinador — manual'
              : 'Gerente do projeto — manual',
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Nome para constar no TAP, sem vínculo ao cadastro de usuários. '
                'Se o patrocinador for apenas manual, a aprovação do TAP fica a cargo de administradores do módulo ou do sistema.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.35),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Nome completo',
                  border: OutlineInputBorder(),
                ),
                autofocus: true,
                textCapitalization: TextCapitalization.words,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Limpar'),
          ),
          FilledButton(
            onPressed: () {
              final t = ctrl.text.trim();
              if (t.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Informe o nome ou use Limpar.')),
                );
                return;
              }
              Navigator.pop(ctx, t);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted || result == null) return;
    setState(() {
      if (result.isEmpty) {
        if (patrocinador) {
          _patrocinadorId = null;
          _patrocinadorNomeManual = null;
          _patrocinadorLabel = null;
        } else {
          _gerenteId = null;
          _gerenteNomeManual = null;
          _gerenteLabel = null;
        }
      } else {
        if (patrocinador) {
          _patrocinadorId = null;
          _patrocinadorNomeManual = result;
          _patrocinadorLabel = result;
        } else {
          _gerenteId = null;
          _gerenteNomeManual = result;
          _gerenteLabel = result;
        }
      }
    });
  }

  Widget _linhaPatrocinadorGerente({
    required bool patrocinador,
    required String tituloCurto,
    bool bloquearEdicao = false,
  }) {
    final label = patrocinador ? _patrocinadorLabel : _gerenteLabel;
    final id = patrocinador ? _patrocinadorId : _gerenteId;
    final manual = patrocinador ? _patrocinadorNomeManual : _gerenteNomeManual;
    final origem = id != null
        ? 'Usuário do sistema'
        : (manual != null && manual.trim().isNotEmpty)
            ? 'Nome manual'
            : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: bloquearEdicao
                  ? null
                  : () => _definirPatGerenteBusca(patrocinador: patrocinador),
              icon: const Icon(Icons.person_search_outlined, size: 20),
              label: Text('Buscar $tituloCurto'),
            ),
            OutlinedButton.icon(
              onPressed: bloquearEdicao
                  ? null
                  : () => _definirPatGerenteManual(patrocinador: patrocinador),
              icon: const Icon(Icons.edit_note_outlined, size: 20),
              label: Text('Manual: $tituloCurto'),
            ),
          ],
        ),
        if (label != null && label.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Definido: $label${origem != null ? ' · $origem' : ''}',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabBar = TabBar(
      controller: _tabs,
      isScrollable: true,
      tabs: const [
        Tab(icon: Icon(Icons.description_outlined), text: 'Termo'),
        Tab(icon: Icon(Icons.account_tree_outlined), text: 'Plano'),
        Tab(icon: Icon(Icons.groups_outlined), text: 'Pessoas no plano'),
      ],
    );
    final view = TabBarView(
      controller: _tabs,
      children: [
        _abaTermo(),
        _abaPlano(),
        _abaEquipe(),
      ],
    );

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  Expanded(child: tabBar),
                  TextButton.icon(
                    onPressed: _exportarTapPdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                    label: const Text('PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: (_projetoId.isEmpty || _usuarioPodeEditarTermoTapCompleto)
                        ? _salvarComoRascunho
                        : null,
                    icon: const Icon(Icons.drafts_outlined, size: 20),
                    label: const Text('Salvar como rascunho'),
                  ),
                  TextButton.icon(
                    onPressed: (_projetoId.isEmpty || _usuarioPodeEditarTermoTapCompleto)
                        ? () => _salvarProjeto()
                        : null,
                    icon: const Icon(Icons.save_outlined, size: 20),
                    label: const Text('Salvar'),
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: view),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.projetoExistente == null ? 'Novo projeto' : 'Editar projeto'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.description_outlined), text: 'Termo'),
            Tab(icon: Icon(Icons.account_tree_outlined), text: 'Plano'),
            Tab(icon: Icon(Icons.groups_outlined), text: 'Pessoas no plano'),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: _exportarTapPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('PDF'),
          ),
          OutlinedButton.icon(
            onPressed: (_projetoId.isEmpty || _usuarioPodeEditarTermoTapCompleto)
                ? _salvarComoRascunho
                : null,
            icon: const Icon(Icons.drafts_outlined),
            label: const Text('Rascunho'),
          ),
          TextButton.icon(
            onPressed: (_projetoId.isEmpty || _usuarioPodeEditarTermoTapCompleto)
                ? () => _salvarProjeto()
                : null,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Salvar projeto'),
          ),
        ],
      ),
      body: view,
    );
  }

  Widget _abaTermo() {
    final ro = _termoSomenteLeitura;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_erroForm != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_erroForm!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              if (ro)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Material(
                    color: const Color(0xFFE8EAF6),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.visibility_outlined,
                              color: Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'TAP em somente leitura. Apenas quem cadastrou o termo ou '
                              'membros da Alta Gestão podem alterar o conteúdo.',
                              style: TextStyle(
                                height: 1.4,
                                color: Colors.grey.shade900,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              _cardRegistroTap(),
              const SizedBox(height: 12),
              _cardGovernancaInstitucional(),
              const SizedBox(height: 16),
              _fluxoAprovacaoTap(),
              const SizedBox(height: 20),
              TextField(
                controller: _nome,
                readOnly: ro,
                decoration: const InputDecoration(labelText: 'Nome do projeto *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descricao,
                readOnly: ro,
                decoration: const InputDecoration(labelText: 'Descrição resumida', border: OutlineInputBorder()),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<TipoProjetoPublico>(
                decoration: const InputDecoration(labelText: 'Tipo de projeto', border: OutlineInputBorder()),
                initialValue: _tipo,
                items: TipoProjetoPublico.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(TipoProjetoPublico.label(t)),
                      ),
                    )
                    .toList(),
                onChanged: ro ? null : (v) => setState(() => _tipo = v),
              ),
              const SizedBox(height: 12),
              Text(
                'Modo do cronograma (aba Plano)',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              if (_podeEscolherModoPlano && !ro)
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('Padrão'),
                      icon: Icon(Icons.account_tree_outlined, size: 18),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      label: Text('Simples'),
                      icon: Icon(Icons.view_list_outlined, size: 18),
                    ),
                  ],
                  selected: {_planoSimples},
                  onSelectionChanged: (Set<bool> s) {
                    if (s.isEmpty) return;
                    setState(() => _planoSimples = s.first);
                  },
                )
              else if (_podeEscolherModoPlano && ro)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    avatar: Icon(
                      _planoSimples ? Icons.view_list_outlined : Icons.account_tree_outlined,
                      size: 18,
                    ),
                    label: Text(_planoSimples ? 'Plano simples' : 'Plano padrão'),
                  ),
                )
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    avatar: Icon(
                      _planoSimples ? Icons.view_list_outlined : Icons.account_tree_outlined,
                      size: 18,
                    ),
                    label: Text(_planoSimples ? 'Plano simples (gravado)' : 'Plano padrão (gravado)'),
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                _planoSimples
                    ? 'Plano simples: cadastre só entregas e tarefas. O TAP (termo) segue igual; na base existe um registro técnico único por time.'
                    : 'Plano padrão: etapas (áreas), entregas e tarefas, com numeração completa.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.35),
              ),
              const SizedBox(height: 12),
              _cardClassificacaoRelatorios(),
              const SizedBox(height: 12),
              _campoStatusTap(),
              const SizedBox(height: 12),
              TextField(
                controller: _orgao,
                decoration: const InputDecoration(
                  labelText: 'Órgão / unidade demandante',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ListTile(
                      title: const Text('Prazo início *'),
                      subtitle: Text(_fmtData(_ini)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.grey.shade400),
                      ),
                      onTap: ro
                          ? null
                          : () async {
                              final d = await showDatePicker(
                                context: context,
                                initialDate: _ini,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (d != null) setState(() => _ini = d);
                            },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ListTile(
                      title: const Text('Prazo término *'),
                      subtitle: Text(_fmtData(_fim)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.grey.shade400),
                      ),
                      onTap: ro
                          ? null
                          : () async {
                              final d = await showDatePicker(
                                context: context,
                                initialDate: _fim,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (d != null) setState(() => _fim = d);
                            },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _orcamento,
                readOnly: ro,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(
                  labelText: 'Orçamento estimado (R\$)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _linhaPatrocinadorGerente(
                      patrocinador: true,
                      tituloCurto: 'patrocinador',
                      bloquearEdicao: ro,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _linhaPatrocinadorGerente(
                      patrocinador: false,
                      tituloCurto: 'gerente',
                      bloquearEdicao: ro,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ExpandableMultilineField(
                label: 'Justificativa',
                controller: _justificativa,
                readOnly: ro,
              ),
              const SizedBox(height: 12),
              ExpandableMultilineField(
                label: 'Objetivos',
                controller: _objetivos,
                readOnly: ro,
              ),
              const SizedBox(height: 12),
              ExpandableMultilineField(
                label: 'Escopo — o que será incluído',
                controller: _escopoInclui,
                readOnly: ro,
              ),
              const SizedBox(height: 12),
              ExpandableMultilineField(
                label: 'Escopo — o que não será incluído',
                controller: _escopoExclui,
                readOnly: ro,
              ),
              const SizedBox(height: 12),
              ExpandableMultilineField(
                label: 'Alinhamento estratégico',
                controller: _alinhamento,
                readOnly: ro,
                maxLinesCompact: 3,
              ),
              if ((_projetoSalvo?.tapSolicitacoesAltaGestao ?? const [])
                  .isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Solicitações registradas pela Alta Gestão (devoluções)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                ...(_projetoSalvo!.tapSolicitacoesAltaGestao.map((m) {
                  final fmt = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
                  final cit = m.citacoesCodigoTap.isEmpty
                      ? ''
                      : ' · Citado: ${m.citacoesCodigoTap.join(', ')}';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m.autorNome} · ${fmt.format(m.emUtc.toLocal())}$cit',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(m.texto),
                          ],
                        ),
                      ),
                    ),
                  );
                })),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('Riscos iniciais', style: Theme.of(context).textTheme.titleSmall),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: ro
                        ? null
                        : () => setState(() {
                              _riscos.add(ProjetoRiscoInicial(
                                descricao: '',
                                probabilidade: 3,
                                impacto: 3,
                                status: 'aberto',
                              ));
                            }),
                    icon: const Icon(Icons.add),
                    label: const Text('Adicionar risco'),
                  ),
                ],
              ),
              ...List.generate(_riscos.length, (i) {
                final r = _riscos[i];
                final p = r.probabilidade ?? 3;
                final im = r.impacto ?? 3;
                final sc = p * im;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextFormField(
                                  key: ValueKey('risco_nome_$i'),
                                  initialValue: r.descricao,
                                  readOnly: ro,
                                  decoration: InputDecoration(
                                    labelText: 'Nome do risco ${i + 1}',
                                    hintText: 'Texto curto e direto',
                                    border: const OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  onChanged: ro
                                      ? null
                                      : (v) => setState(() {
                                            _riscos[i] = r.copyWith(descricao: v);
                                          }),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remover',
                                icon: const Icon(Icons.delete_outline,
                                    color: PedidoCertoTheme.errorRed),
                                onPressed: ro
                                    ? null
                                    : () {
                                        setState(() => _riscos.removeAt(i));
                                      },
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  initialValue: p.clamp(1, 5),
                                  decoration: const InputDecoration(
                                    labelText: 'Probabilidade (1–5)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: List.generate(
                                    5,
                                    (j) => DropdownMenuItem(
                                      value: j + 1,
                                      child: Text(
                                        '${j + 1} — ${ProjetoRiscoInicial.legendaProbabilidade(j + 1)}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  onChanged: ro
                                      ? null
                                      : (v) {
                                          if (v == null) return;
                                          setState(() {
                                            _riscos[i] =
                                                r.copyWith(probabilidade: v);
                                          });
                                        },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  initialValue: im.clamp(1, 5),
                                  decoration: const InputDecoration(
                                    labelText: 'Impacto (1–5)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: List.generate(
                                    5,
                                    (j) => DropdownMenuItem(
                                      value: j + 1,
                                      child: Text(
                                        '${j + 1} — ${ProjetoRiscoInicial.legendaImpacto(j + 1)}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  onChanged: ro
                                      ? null
                                      : (v) {
                                          if (v == null) return;
                                          setState(() {
                                            _riscos[i] = r.copyWith(impacto: v);
                                          });
                                        },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Score (automatico)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  child: Text(
                                    '$sc (${ProjetoRiscoInicial.legendaProbabilidade(p)} × ${ProjetoRiscoInicial.legendaImpacto(im)})',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: r.statusCanonico,
                                  decoration: const InputDecoration(
                                    labelText: 'Status',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 'aberto',
                                        child: Text('Risco não ocorreu')),
                                    DropdownMenuItem(
                                        value: 'em_tratamento',
                                        child: Text('Risco em tratamento')),
                                    DropdownMenuItem(
                                        value: 'resolvido',
                                        child: Text('Risco resolvido')),
                                  ],
                                  onChanged: ro
                                      ? null
                                      : (v) {
                                          if (v == null) return;
                                          setState(() {
                                            _riscos[i] = r.copyWith(status: v);
                                          });
                                        },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _sei,
                      readOnly: ro,
                      decoration: const InputDecoration(
                        labelText: 'Nº processo SEI (futura integração)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _pncp,
                      readOnly: ro,
                      decoration: const InputDecoration(
                        labelText: 'Identificador PNCP (futura integração)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardRegistroTap() {
    final p = _projetoSalvo;
    final nome = p?.tapRegistroNome;
    final em = _fmtDataHora(p?.tapRegistroEm);
    if (widget.usuarioLogado == null && nome == null) {
      return const SizedBox.shrink();
    }
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.badge_outlined, size: 20, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Registro do cadastro do TAP',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              nome != null
                  ? 'Gravado em nome de $nome.'
                  : 'Após o primeiro salvamento, constará nome, cargo, matrícula e unidade de quem cadastrou.',
              style: TextStyle(color: Colors.grey.shade800, height: 1.35),
            ),
            if (nome != null) ...[
              const SizedBox(height: 8),
              _linhaInfoRegistro('Cargo', p?.tapRegistroCargo ?? '—'),
              _linhaInfoRegistro('Matrícula', p?.tapRegistroMatricula ?? '—'),
              _linhaInfoRegistro('Unidade', p?.tapRegistroUnidade ?? '—'),
              _linhaInfoRegistro('Data e hora do cadastro', em ?? '—'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _linhaInfoRegistro(String rotulo, String valor) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: Text(rotulo, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          ),
          Expanded(child: Text(valor, style: const TextStyle(fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }

  Widget _campoStatusTap() {
    final admin = widget.usuarioLogado?.adminModuloProjetos == true ||
        widget.usuarioLogado?.isAdministrador == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Status do TAP',
            border: OutlineInputBorder(),
            helperText:
                'Fluxo: Rascunho (salvar e editar) → enviar à análise na trilha abaixo → gestores aprovam → '
                'projeto em execução com etapas e cronogramas já definidos no Plano.',
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Text(
              StatusProjetoPublico.labelPt(_status),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
        ),
        if (admin) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<StatusProjetoPublico>(
            decoration: const InputDecoration(
              labelText: 'Corrigir status (somente admin)',
              border: OutlineInputBorder(),
            ),
            initialValue: _status,
            items: StatusProjetoPublico.values
                .map(
                  (s) => DropdownMenuItem(
                    value: s,
                    child: Text(StatusProjetoPublico.labelPt(s)),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _status = v ?? StatusProjetoPublico.rascunho),
          ),
        ],
      ],
    );
  }

  Widget _gutDropdownField(String label, int? v, ValueChanged<int?>? onChanged) {
    return DropdownButtonFormField<int?>(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      initialValue: v,
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('Não informado')),
        ...List.generate(
          5,
          (i) => DropdownMenuItem<int?>(value: i + 1, child: Text('${i + 1}')),
        ),
      ],
      onChanged: onChanged,
    );
  }

  Widget _cardClassificacaoRelatorios() {
    final produto = (_gutGravidade != null && _gutUrgencia != null && _gutTendencia != null)
        ? _gutGravidade! * _gutUrgencia! * _gutTendencia!
        : null;
    return ExpansionTile(
      initiallyExpanded: _projetoEstrategico || _gutGravidade != null,
      title: Text(
        'Prioridade no portfólio (relatórios)',
        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        'Marcação estratégica e matriz GUT (Gravidade, Urgência, Tendência)',
        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Projeto estratégico'),
                subtitle: const Text(
                  'Usado nos painéis executivos: estes projetos aparecem como prioritários no portfólio.',
                ),
                value: _projetoEstrategico,
                onChanged: _termoSomenteLeitura
                    ? null
                    : (v) => setState(() => _projetoEstrategico = v),
              ),
              const SizedBox(height: 8),
              Text(
                'Matriz GUT: escala 1 (baixo) a 5 (alto). Informe os três eixos para obter o produto G×U×T (prioridade relativa).',
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade800, height: 1.35),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) {
                  final row = c.maxWidth > 520;
                  if (row) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _gutDropdownField(
                            'Gravidade (G)',
                            _gutGravidade,
                            _termoSomenteLeitura
                                ? null
                                : (x) => setState(() => _gutGravidade = x),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _gutDropdownField(
                            'Urgência (U)',
                            _gutUrgencia,
                            _termoSomenteLeitura
                                ? null
                                : (x) => setState(() => _gutUrgencia = x),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _gutDropdownField(
                            'Tendência (T)',
                            _gutTendencia,
                            _termoSomenteLeitura
                                ? null
                                : (x) => setState(() => _gutTendencia = x),
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      _gutDropdownField(
                        'Gravidade (G)',
                        _gutGravidade,
                        _termoSomenteLeitura
                            ? null
                            : (x) => setState(() => _gutGravidade = x),
                      ),
                      const SizedBox(height: 8),
                      _gutDropdownField(
                        'Urgência (U)',
                        _gutUrgencia,
                        _termoSomenteLeitura
                            ? null
                            : (x) => setState(() => _gutUrgencia = x),
                      ),
                      const SizedBox(height: 8),
                      _gutDropdownField(
                        'Tendência (T)',
                        _gutTendencia,
                        _termoSomenteLeitura
                            ? null
                            : (x) => setState(() => _gutTendencia = x),
                      ),
                    ],
                  );
                },
              ),
              if (produto != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Produto GUT: $produto  (G×U×T)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _cardGovernancaInstitucional() {
    return ExpansionTile(
      initiallyExpanded: false,
      title: Text(
        'Governança e papéis (setor público)',
        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(
            'Patrocinador e alta gestão: autoridade política e orçamentária; aprova o TAP e alinha ao PPA.\n\n'
            'Gestor do projeto: coordena prazos, riscos e comunicação com a equipe e normas de contratação.\n\n'
            'Equipe técnica e parceiros: execução (servidores ou contratos licitados), reporte ao gestor.\n\n'
            'Órgãos de controle: Controladoria, Jurídico, TCE/TCU e MP — transparência e legalidade.\n\n'
            'Stakeholders: órgãos e conselhos impactados; consulta na abertura.\n\n'
            'Beneficiário final: cidadão ou servidor usuário; requisitos levantados na fase de abertura.',
            style: TextStyle(color: Colors.grey.shade800, height: 1.45, fontSize: 13.5),
          ),
        ),
      ],
    );
  }

  Widget _fluxoAprovacaoTap() {
    final enviar = _status == StatusProjetoPublico.rascunho &&
        _projetoId.isNotEmpty &&
        _usuarioPodeEditarTermoTapCompleto;
    final u = widget.usuarioLogado;
    final podeAprovar = u != null &&
        _status == StatusProjetoPublico.emAnalise &&
        _projetoId.isNotEmpty &&
        (u.id == _patrocinadorId ||
            u.adminModuloProjetos ||
            u.isAdministrador ||
            _membroAltaGestao);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Trilha do TAP',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (enviar)
              FilledButton.tonalIcon(
                onPressed: _enviarTapParaAnalise,
                icon: const Icon(Icons.send_outlined, size: 20),
                label: const Text('Enviar para análise (gestores / patrocinador)'),
              ),
            if (enviar &&
                _projetoId.isNotEmpty &&
                !_planoMinimoParaEnvio(_planoArvore))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _planoSimples
                      ? 'Obrigatório para o envio: aba Plano com pelo menos uma entrega (e tarefas se desejar).'
                      : 'Obrigatório para o envio: aba Plano com pelo menos uma etapa e uma entrega.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ),
            if (podeAprovar)
              FilledButton.icon(
                onPressed: _aprovarTapEIniciarExecucao,
                icon: const Icon(Icons.verified_outlined, size: 20),
                label: const Text('Aprovar TAP e iniciar o projeto'),
              ),
          ],
        ),
        if (_projetoSalvo?.tapEnviadoEm != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Enviado para análise em ${_fmtDataHora(_projetoSalvo!.tapEnviadoEm) ?? '—'}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ),
        if (_projetoSalvo?.tapAprovadoEm != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'TAP aprovado em ${_fmtDataHora(_projetoSalvo!.tapAprovadoEm) ?? '—'}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ),
      ],
    );
  }

  ProjectModel _projetoParaPlano() => _montarModelo().copyWith(id: _projetoId.isEmpty ? '' : _projetoId);

  Future<void> _snack(Object e) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
  }

  Future<bool> _confirmarExclusaoNoPlano({
    required String titulo,
    required String mensagem,
  }) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(mensagem, style: const TextStyle(height: 1.35)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade800),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    return r == true;
  }

  String? _actorIdPlanoOuSnack() {
    final id = widget.usuarioLogado?.id;
    if (id == null || id.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'É necessário estar logado para excluir itens do plano.',
            ),
          ),
        );
      }
      return null;
    }
    return id;
  }

  Future<void> _excluirEtapaNoPlano(ProjectModel projeto, ProjectAreaModel area) async {
    final uid = _actorIdPlanoOuSnack();
    if (uid == null) return;
    if (projeto.id.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Salve o projeto antes de excluir etapas.'),
          ),
        );
      }
      return;
    }
    if (area.id.isEmpty) return;
    if (!await _confirmarExclusaoNoPlano(
      titulo: 'Excluir etapa?',
      mensagem:
          'A etapa “${area.nome}” e todas as entregas e tarefas vinculadas serão removidas permanentemente. Não é possível desfazer.',
    )) {
      return;
    }
    try {
      await _repo.excluirArea(
        projectId: projeto.id,
        actorId: uid,
        areaId: area.id,
        nome: area.nome,
      );
      await _carregarPlano();
      await _atualizarProjetoComFormularioQuiet();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Etapa excluída.')),
        );
      }
    } catch (e) {
      await _snack(e);
    }
  }

  Future<void> _excluirEntregaNoPlano(
    ProjectAreaModel area,
    ProjectDemandModel demanda,
  ) async {
    final uid = _actorIdPlanoOuSnack();
    if (uid == null) return;
    if (area.projectId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Salve o projeto antes de excluir entregas.'),
          ),
        );
      }
      return;
    }
    if (demanda.id.isEmpty) return;
    if (!await _confirmarExclusaoNoPlano(
      titulo: 'Excluir entrega?',
      mensagem:
          'A entrega “${demanda.nome}” e todas as tarefas vinculadas serão removidas permanentemente. Não é possível desfazer.',
    )) {
      return;
    }
    try {
      await _repo.excluirDemanda(
        projectId: area.projectId,
        actorId: uid,
        demandId: demanda.id,
        nome: demanda.nome,
      );
      await _carregarPlano();
      await _atualizarProjetoComFormularioQuiet();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Entrega excluída.')),
        );
      }
    } catch (e) {
      await _snack(e);
    }
  }

  Future<void> _excluirTarefaNoPlano(TaskProjetoModel tarefa) async {
    final uid = _actorIdPlanoOuSnack();
    if (uid == null) return;
    if (_projetoId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Salve o projeto antes de excluir tarefas.'),
          ),
        );
      }
      return;
    }
    if (tarefa.id.isEmpty) return;
    if (!await _confirmarExclusaoNoPlano(
      titulo: 'Excluir tarefa?',
      mensagem:
          'A tarefa “${tarefa.titulo}” e o checklist vinculado serão removidos permanentemente. Não é possível desfazer.',
    )) {
      return;
    }
    try {
      await _repo.excluirTarefa(
        projectId: _projetoId,
        actorId: uid,
        taskId: tarefa.id,
        titulo: tarefa.titulo,
      );
      await _carregarPlano();
      await _atualizarProjetoComFormularioQuiet();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tarefa excluída.')),
        );
      }
    } catch (e) {
      await _snack(e);
    }
  }

  Future<void> _adicionarChecklistItemNoPlano(TaskProjetoModel tarefa) async {
    final uid = _actorIdPlanoOuSnack();
    if (uid == null) return;
    if (_projetoId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Salve o projeto antes de adicionar itens ao checklist.'),
          ),
        );
      }
      return;
    }
    if (tarefa.id.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Salve a tarefa antes de adicionar itens ao checklist.'),
          ),
        );
      }
      return;
    }
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Novo item do checklist'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Descrição do item',
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    final titulo = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || titulo.isEmpty) return;
    final ativos =
        tarefa.checklistItems.where((c) => c.arquivadoAt == null).length;
    try {
      await _repo.inserirChecklistItem(
        projectId: _projetoId,
        taskId: tarefa.id,
        actorId: uid,
        titulo: titulo,
        ordem: ativos,
      );
      await _carregarPlano();
      await _atualizarProjetoComFormularioQuiet();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Item do checklist adicionado.')),
        );
      }
    } catch (e) {
      await _snack(e);
    }
  }

  Future<void> _excluirChecklistItemNoPlano(
    TaskProjetoModel tarefa,
    TaskChecklistItemModel item,
  ) async {
    final uid = _actorIdPlanoOuSnack();
    if (uid == null) return;
    if (_projetoId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Salve o projeto antes de excluir itens do checklist.'),
          ),
        );
      }
      return;
    }
    if (!await _confirmarExclusaoNoPlano(
      titulo: 'Excluir item do checklist?',
      mensagem:
          'O item “${item.titulo}” será removido permanentemente. Não é possível desfazer.',
    )) {
      return;
    }
    try {
      await _repo.excluirChecklistItem(
        projectId: _projetoId,
        actorId: uid,
        itemId: item.id,
        taskId: tarefa.id,
        titulo: item.titulo,
      );
      await _carregarPlano();
      await _atualizarProjetoComFormularioQuiet();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Item do checklist excluído.')),
        );
      }
    } catch (e) {
      await _snack(e);
    }
  }

  void _snackMigracaoPrioridadePortfolio() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'TAP salvo. Para gravar "projeto estratégico" e matriz GUT no banco, execute no Supabase (SQL Editor) o arquivo '
          'supabase/migrations/20260407130000_projects_estrategico_gut.sql — ou scripts/gestao_projetos_relatorio_estrategico_gut.sql. '
          'Depois salve de novo.',
        ),
        duration: Duration(seconds: 16),
      ),
    );
  }

  /// Caixa de contexto do plano (contraste e hierarquia melhores que bodySmall cinza solto).
  Widget _planoContextoInfo(String texto) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: PedidoCertoTheme.borderGray.withValues(alpha: 0.9),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Text(
          texto,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: cs.onSurface,
            height: 1.45,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  /// Aviso quando o TAP ainda não tem `project_id` (primeira inclusão no plano dispara salvamento automático).
  Widget _bannerAutoSavePlanoSeNecessario() {
    if (_projetoId.isNotEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            'O projeto ainda não está gravado. Ao incluir etapa, entrega ou tarefa, o rascunho é salvo automaticamente '
            '(nome e datas do Termo precisam estar válidos).',
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: Colors.blue.shade900,
            ),
          ),
        ),
      ),
    );
  }

  Widget _abaPlano() {
    if (_planoCarregando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_times.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _planoSimples
                ? 'Cadastre um time em Gestão de times antes de incluir entregas.'
                : 'Cadastre um time em Gestão de times antes de vincular etapas.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ),
      );
    }
    final tree = _planoArvore;
    final projeto = _projetoParaPlano();
    final podeEditar = _podeEditarPlanoNoTap;
    if (_planoSimples) {
      final primeira =
          (tree != null && tree.areas.isNotEmpty) ? tree.areas.first : null;
      const indiceEtapa1 = 1;
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kPlanoListaLarguraMax),
          child: PageStorage(
            bucket: _planoListaPageStorageBucket,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
          if (!podeEditar)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _planoContextoInfo(
                'Plano liberado para acompanhamento no workspace. '
                'Edição ampliada pelo fluxo do projeto após aprovação.',
              ),
            ),
          _bannerAutoSavePlanoSeNecessario(),
          _planoContextoInfo(
            'Plano simples: cadastre entregas e, em cada uma, as tarefas. '
            'Não há etapas na tela — na base existe um registro técnico único (Cronograma) com o time escolhido.',
          ),
          const SizedBox(height: 14),
          if (tree != null && tree.areas.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Este projeto está em modo simples, mas há mais de uma área no banco. '
                    'Somente a primeira é exibida aqui. Para etapas completas, use projeto em modo padrão.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.orange.shade900,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          if (podeEditar)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.secondary,
                foregroundColor: Theme.of(context).colorScheme.onSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _novaEntregaPlanoSimples,
              icon: const Icon(Icons.add_circle_outline, size: 22),
              label: const Text('Nova entrega'),
            ),
          const SizedBox(height: 12),
          if (primeira == null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                podeEditar
                    ? 'Nenhuma entrega ainda. Use "Nova entrega" (será pedido o time na primeira vez).'
                    : 'Sem entregas cadastradas.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            )
          else
            ...primeira.demands.asMap().entries.map(
                  (e) => _tilePlanoEntrega(
                    primeira.area,
                    e.value,
                    podeEditar,
                    indiceEtapa1,
                    e.key + 1,
                  ),
                ),
            ],
            ),
          ),
        ),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _kPlanoListaLarguraMax),
        child: PageStorage(
          bucket: _planoListaPageStorageBucket,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
        if (!podeEditar)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _planoContextoInfo(
              'Plano liberado para acompanhamento no workspace. '
              'Edição ampliada pelo fluxo do projeto após aprovação.',
            ),
          ),
        _bannerAutoSavePlanoSeNecessario(),
        _planoContextoInfo(
            'Hierarquia numerada: etapa n.0 → entregas n.1, n.2… → tarefas n.m.p (ex.: 1.0 → 1.1 → 1.1.1). '
          'Cada nível pode ter responsável.',
        ),
        const SizedBox(height: 14),
        if (podeEditar)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () async {
              if (!await _garantirProjetoSalvoAntesDoPlano()) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Preencha nome e datas no Termo (ou salve o rascunho) antes de incluir etapas no plano.',
                      ),
                    ),
                  );
                }
                return;
              }
              if (!mounted) return;
              final a = await showAreaFormDialog(
                context,
                projeto: _projetoParaPlano(),
                times: _times,
                usuarioIdsMembrosDeTimes: _membrosTimesIds,
                usuarioRepo: _usuarioRepo,
                arvorePlano: _planoArvore,
              );
              if (a == null) return;
              try {
                await _repo.criarArea(a);
                await _carregarPlano();
                await _atualizarProjetoComFormularioQuiet();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Etapa criada.')),
                  );
                }
              } catch (e) {
                await _snack(e);
              }
            },
            icon: const Icon(Icons.add_circle_outline, size: 22),
            label: const Text('Nova etapa'),
          ),
        const SizedBox(height: 12),
        if (tree == null || tree.areas.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              podeEditar ? 'Nenhuma etapa ainda. Use "Nova etapa".' : 'Sem etapas cadastradas.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
          )
        else
          ...tree.areas.asMap().entries.map(
                (e) => _tilePlanoEtapa(projeto, e.value, podeEditar, e.key + 1),
              ),
            ],
          ),
        ),
      ),
    );
  }

  ProjectAreaModel? _areaExibidaPlanoSimples(ProjectTree? tree) {
    if (tree == null || tree.areas.isEmpty) return null;
    return tree.areas.first.area;
  }

  Future<String?> _escolherTimeCronogramaSimples() async {
    if (_times.isEmpty) return null;
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        var tid = _times.first.id;
        return StatefulBuilder(
          builder: (ctx, setSt) {
            return AlertDialog(
              title: const Text('Time do cronograma'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Time vinculado ao plano simples',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  DropdownButton<String>(
                    isExpanded: true,
                    value: tid,
                    items: _times
                        .map((t) => DropdownMenuItem(value: t.id, child: Text(t.nome)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSt(() => tid = v);
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                FilledButton(onPressed: () => Navigator.pop(ctx, tid), child: const Text('Continuar')),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _novaEntregaPlanoSimples() async {
    if (!await _garantirProjetoSalvoAntesDoPlano()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Preencha nome e datas no Termo (ou salve o rascunho) antes de incluir entregas no plano.',
            ),
          ),
        );
      }
      return;
    }
    final projeto = _projetoParaPlano();
    var area = _areaExibidaPlanoSimples(_planoArvore);
    if (area == null) {
      final teamId = await _escolherTimeCronogramaSimples();
      if (teamId == null || teamId.isEmpty) return;
      final a = ProjectAreaModel(
        id: '',
        projectId: _projetoId,
        teamId: teamId,
        nome: 'Cronograma',
        dataInicio: projeto.dataInicio,
        dataFim: projeto.dataFim,
      );
      try {
        await _repo.criarArea(a);
        await _carregarPlano();
        await _atualizarProjetoComFormularioQuiet();
        if (!mounted) return;
        area = _areaExibidaPlanoSimples(_planoArvore);
      } catch (e) {
        await _snack(e);
        return;
      }
    }
    if (area == null) return;
    await _novaEntregaNaEtapa(area);
  }

  Widget _tilePlanoEtapa(
    ProjectModel projeto,
    ProjectAreaTree at,
    bool podeEditar,
    int indiceEtapa1,
  ) {
    final a = at.area;
    final codEtapa = TapHierarquiaCodigo.etapa(indiceEtapa1);
    final depEtapa = _legendaEntregaPredecessoraNoPlano(a.dependsOnDemandId);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.18),
        ),
      ),
      clipBehavior: Clip.antiAlias,
        child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
        key: PageStorageKey<String>('cad_plano_area_${a.id}'),
        leading: Icon(Icons.view_timeline_outlined, color: cs.primary),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        collapsedBackgroundColor: cs.surface,
        backgroundColor: cs.primaryContainer.withValues(alpha: 0.22),
        iconColor: cs.primary,
        collapsedIconColor: cs.onSurfaceVariant,
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                '$codEtapa · ${a.nome}',
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                  fontSize: 15,
                ),
              ),
            ),
            if (a.incluidoAltaGestao)
              Padding(
                padding: const EdgeInsets.only(left: 6, top: 2),
                child: _chipInclusaoAltaGestao(),
              ),
            if (podeEditar) ...[
              IconButton(
                tooltip: 'Nova entrega',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.add_circle_outline, color: cs.primary, size: 22),
                onPressed: () async {
                  await _novaEntregaNaEtapa(a);
                },
              ),
              IconButton(
                tooltip: 'Editar etapa',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.edit_outlined, color: cs.onSurfaceVariant, size: 21),
                onPressed: () async {
                  await _editarAreaNoPlano(projeto, a);
                },
              ),
              IconButton(
                tooltip: 'Excluir etapa',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.delete_outline, color: Colors.red.shade700, size: 22),
                onPressed: () async {
                  await _excluirEtapaNoPlano(projeto, a);
                },
              ),
            ],
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Etapa · ${_fmtData(a.dataInicio)} — ${_fmtData(a.dataFim)}'
            '${a.teamNome != null ? ' · ${a.teamNome}' : ''}'
            '${a.responsavelNome != null ? ' · Resp.: ${a.responsavelNome}' : ''}'
            '${depEtapa != null ? '\nApós entrega: $depEtapa' : ''}',
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        children: [
          ...at.demands.asMap().entries.map(
                (e) => _tilePlanoEntrega(
                  a,
                  e.value,
                  podeEditar,
                  indiceEtapa1,
                  e.key + 1,
                ),
              ),
          if (at.demands.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Sem entregas.', style: TextStyle(color: Colors.grey)),
            ),
        ],
        ),
      ),
    );
  }

  Future<void> _editarAreaNoPlano(ProjectModel projeto, ProjectAreaModel a) async {
    final m = await showAreaFormDialog(
      context,
      projeto: projeto,
      times: _times,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      existente: a,
      usuarioRepo: _usuarioRepo,
      arvorePlano: _planoArvore,
    );
    if (m == null) return;
    try {
      await _repo.atualizarArea(m);
      await _carregarPlano();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Etapa atualizada.')),
        );
      }
    } catch (e) {
      await _snack(e);
    }
  }

  Future<void> _novaEntregaNaEtapa(ProjectAreaModel a) async {
    final d = await showDemandaFormDialog(
      context,
      area: a,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      usuarioRepo: _usuarioRepo,
      arvorePlano: _planoArvore,
    );
    if (d == null) return;
    try {
      await _repo.criarDemanda(d);
      await _carregarPlano();
      await _atualizarProjetoComFormularioQuiet();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Entrega criada.')),
        );
      }
    } catch (e) {
      await _snack(e);
    }
  }

  Future<void> _editarDemandaNoPlano(ProjectAreaModel area, ProjectDemandModel d) async {
    final m = await showDemandaFormDialog(
      context,
      area: area,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      existente: d,
      usuarioRepo: _usuarioRepo,
      arvorePlano: _planoArvore,
    );
    if (m == null) return;
    try {
      await _repo.atualizarDemanda(m);
      await _carregarPlano();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Entrega atualizada.')),
        );
      }
    } catch (e) {
      await _snack(e);
    }
  }

  Future<void> _novaTarefaNaDemandaPlano(ProjectDemandModel d) async {
    await fluxoNovaTarefaComOpcaoRepetir(
      context: context,
      demanda: d,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      usuarioRepo: _usuarioRepo,
      persistir: (tk) async {
        await _repo.criarTarefa(tk);
        await _carregarPlano();
        await _atualizarProjetoComFormularioQuiet();
      },
      onErro: _snack,
      responsaveisRapidosResolver: _responsaveisRapidosPlanoTarefa,
      arvorePlano: _planoArvore,
    );
  }

  Widget _tilePlanoEntrega(
    ProjectAreaModel area,
    ProjectDemandTree dt,
    bool podeEditar,
    int indiceEtapa1,
    int indiceEntrega1,
  ) {
    final d = dt.demand;
    final codEnt = TapHierarquiaCodigo.entrega(indiceEtapa1, indiceEntrega1);
    final rito = d.tipoRito == DemandaTipoRito.agile ? 'Agile' : 'Obra';
    final depEntrega = _legendaEntregaPredecessoraNoPlano(d.dependsOnDemandId);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final iconeRito = d.tipoRito == DemandaTipoRito.agile
        ? Icons.bolt_outlined
        : Icons.architecture_outlined;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: PedidoCertoTheme.borderGray.withValues(alpha: 0.95),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey<String>('cad_plano_demanda_${d.id}'),
            leading: Icon(iconeRito, size: 24, color: cs.tertiary),
            tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            collapsedBackgroundColor: cs.surface,
            backgroundColor: cs.tertiary.withValues(alpha: 0.08),
            iconColor: cs.primary,
            collapsedIconColor: cs.onSurfaceVariant,
            title: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '$codEnt · ${d.nome}',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                if (d.incluidoAltaGestao)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, top: 2),
                    child: _chipInclusaoAltaGestao(),
                  ),
                if (podeEditar) ...[
                  IconButton(
                    tooltip: 'Nova tarefa',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.add_circle_outline, color: cs.primary, size: 22),
                    onPressed: () async {
                      await _novaTarefaNaDemandaPlano(d);
                    },
                  ),
                  IconButton(
                    tooltip: 'Editar entrega',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.edit_outlined, color: cs.onSurfaceVariant, size: 21),
                    onPressed: () async {
                      await _editarDemandaNoPlano(area, d);
                    },
                  ),
                  IconButton(
                    tooltip: 'Excluir entrega',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.delete_outline, color: Colors.red.shade700, size: 22),
                    onPressed: () async {
                      await _excluirEntregaNoPlano(area, d);
                    },
                  ),
                ],
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Entrega · $rito · ${_fmtData(d.dataInicio)} — ${_fmtData(d.dataFim)}'
                '${d.responsavelNome != null ? ' · Resp.: ${d.responsavelNome}' : ''}'
                '${depEntrega != null ? '\nApós entrega: $depEntrega' : ''}',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: cs.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              ...dt.tasks.asMap().entries.map(
                    (e) => _linhaPlanoTarefa(
                      d,
                      e.value,
                      podeEditar,
                      indiceEtapa1,
                      indiceEntrega1,
                      e.key + 1,
                    ),
                  ),
              if (dt.tasks.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                  child: Text(
                    'Nenhuma tarefa — use o botão + ao lado do título da entrega para incluir.',
                    style: TextStyle(
                      fontSize: 13,
                      color: cs.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _linhaPlanoTarefa(
    ProjectDemandModel demanda,
    TaskProjetoModel tk,
    bool podeEditar,
    int indiceEtapa1,
    int indiceEntrega1,
    int indiceTarefa1,
  ) {
    final cod = TapHierarquiaCodigo.tarefa(indiceEtapa1, indiceEntrega1, indiceTarefa1);
    final depTarefa = _legendaEntregaPredecessoraNoPlano(tk.dependsOnDemandId);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final subtitulo =
        '${_fmtData(tk.dataInicio)} — ${_fmtData(tk.dataFim)}'
        '${tk.responsavelNome != null ? ' · ${tk.responsavelNome}' : ''}'
        '${depTarefa != null ? '\nApós entrega: $depTarefa' : ''}';

    Future<void> abrirEdicao() async {
      if (!podeEditar) return;
      final m = await showTarefaFormDialog(
        context,
        demanda: demanda,
        usuarioIdsMembrosDeTimes: _membrosTimesIds,
        existente: tk,
        usuarioRepo: _usuarioRepo,
        responsaveisRapidosDoPlano: _responsaveisRapidosPlanoTarefa(),
        arvorePlano: _planoArvore,
      );
      if (m == null) return;
      try {
        await _repo.atualizarTarefa(m);
        await _carregarPlano();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tarefa atualizada.')),
          );
        }
      } catch (e) {
        await _snack(e);
      }
    }

    final itensCkAtivos = tk.checklistItems
        .where((c) => c.arquivadoAt == null)
        .toList()
      ..sort((a, b) => a.ordem.compareTo(b.ordem));

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: PedidoCertoTheme.brandGreen.withValues(alpha: 0.9),
                width: 4,
              ),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.task_alt_outlined, size: 22, color: cs.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: podeEditar ? abrirEdicao : null,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    '$cod · ${tk.titulo}',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                                if (tk.incluidoAltaGestao) ...[
                                  const SizedBox(width: 6),
                                  _chipInclusaoAltaGestao(),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              subtitulo,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                                height: 1.35,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (podeEditar || itensCkAtivos.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            'Checklist',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: cs.onSurfaceVariant,
                              letterSpacing: 0.2,
                            ),
                          ),
                          if (podeEditar) ...[
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () async {
                                await _adicionarChecklistItemNoPlano(tk);
                              },
                              icon: Icon(Icons.add, size: 18, color: cs.primary),
                              label: Text(
                                'Item',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: cs.primary,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (itensCkAtivos.isEmpty && podeEditar)
                        Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 2),
                          child: Text(
                            'Nenhum item ainda. Use "Item" acima para incluir.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontStyle: FontStyle.italic,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      for (final item in itensCkAtivos)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                item.concluido
                                    ? Icons.check_box
                                    : Icons.check_box_outline_blank,
                                size: 18,
                                color: cs.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Text(
                                    item.titulo,
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.3,
                                      decoration: item.concluido
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                              if (podeEditar)
                                IconButton(
                                  icon: Icon(Icons.delete_outline,
                                      size: 20, color: Colors.red.shade700),
                                  tooltip: 'Excluir item do checklist',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                      minWidth: 32, minHeight: 32),
                                  onPressed: () async {
                                    await _excluirChecklistItemNoPlano(tk, item);
                                  },
                                ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              if (podeEditar) ...[
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 22),
                  tooltip: 'Editar tarefa',
                  onPressed: abrirEdicao,
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline,
                      size: 22, color: Colors.red.shade700),
                  tooltip: 'Excluir tarefa',
                  onPressed: () async {
                    await _excluirTarefaNoPlano(tk);
                  },
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _abaEquipe() {
    if (_projetoId.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Salve o projeto na aba "Termo de abertura" para ver os responsáveis do plano.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ),
      );
    }
    final tema = Theme.of(context);
    final agregadosPlano = _agregadosResponsaveisDoPlano();
    String timesPlanoStr(Set<String> s) {
      if (s.isEmpty) return '—';
      final l = s.toList()..sort();
      return l.join(', ');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(
                'Responsáveis no plano (TAP)',
                style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Pessoas indicadas como responsáveis em etapas, entregas ou tarefas. '
                'O time exibido é o da etapa onde a pessoa aparece no cronograma.',
                style: tema.textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
              ),
              if (_planoCarregando || _carregandoDadosRespPlano) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(minHeight: 2),
              ],
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(Colors.teal.shade50),
                  columns: const [
                    DataColumn(label: Text('Nome')),
                    DataColumn(label: Text('Cargo')),
                    DataColumn(label: Text('Matrícula')),
                    DataColumn(label: Text('Time(s) no plano')),
                  ],
                  rows: agregadosPlano.isEmpty
                      ? [
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  _planoCarregando
                                      ? 'Carregando plano…'
                                      : 'Nenhum responsável definido nas etapas, entregas ou tarefas.',
                                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                                ),
                              ),
                              const DataCell(SizedBox()),
                              const DataCell(SizedBox()),
                              const DataCell(SizedBox()),
                            ],
                          ),
                        ]
                      : agregadosPlano.map((a) {
                          final u = a.usuarioId != null ? _usuariosResponsaveisPlano[a.usuarioId!] : null;
                          final nome = u?.nome ?? a.nomeFallback;
                          final cargo = (u?.cargo != null && u!.cargo!.trim().isNotEmpty) ? u.cargo! : '—';
                          final mat =
                              (u?.matricula != null && u!.matricula!.trim().isNotEmpty) ? u.matricula! : '—';
                          return DataRow(
                            cells: [
                              DataCell(Text(nome)),
                              DataCell(Text(cargo)),
                              DataCell(Text(mat)),
                              DataCell(Text(timesPlanoStr(a.times))),
                            ],
                          );
                        }).toList(),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Vínculos entre entregas',
                style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Configure na aba Plano, ao editar etapa, entrega ou tarefa: campo '
                '"Só concluir… após finalizar a entrega". O PDF do TAP lista esses pré-requisitos.',
                style: tema.textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Agrega ocorrências de um mesmo responsável no plano (várias etapas / times).
class _AggRespPlano {
  _AggRespPlano({
    required this.chave,
    required this.usuarioId,
    required this.nomeFallback,
  });

  final String chave;
  final String? usuarioId;
  final String nomeFallback;
  final Set<String> times = {};
}
