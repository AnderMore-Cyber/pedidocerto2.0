import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/gestao_projetos/services/plano_dependencia_ui.dart';
import '../../../modules/gestao_projetos/services/projeto_plano_progresso.dart';
import '../../../modules/gestao_projetos/services/projeto_portfolio_metrics.dart';
import '../../../modules/gestao_projetos/services/projeto_visibilidade_ses.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import '../projeto_cadastro_screen.dart';
import '../projetos_form_dialogs.dart';
import '../tap_pdf_preview_screen.dart';
import 'ses_projetos_theme.dart';

/// Insere referência a etapa / entrega / tarefa (renderizada como destaque no texto).
String _tokenCitacao(String tipo, String texto) {
  final safe = texto.replaceAll('[', '‹').replaceAll(']', '›');
  return '[[$tipo:$safe]]';
}

/// Insere menção a usuário (nome + matrícula visíveis no comentário).
String _tokenUsuarioMencao(String nome, String? matricula) {
  final n = nome.replaceAll('[', '‹').replaceAll(']', '›').replaceAll('|', '¦');
  final m =
      (matricula == null || matricula.trim().isEmpty ? '—' : matricula.trim())
          .replaceAll('[', '‹')
          .replaceAll(']', '›')
          .replaceAll('|', '¦');
  return '[[user:$n|$m]]';
}

List<InlineSpan> _spansComentarioTexto(String texto, TextStyle base) {
  final re = RegExp(r'\[\[(etapa|entrega|tarefa|user):([^\]]+)\]\]');
  final spans = <InlineSpan>[];
  var pos = 0;
  for (final m in re.allMatches(texto)) {
    if (m.start > pos) {
      spans.add(TextSpan(text: texto.substring(pos, m.start), style: base));
    }
    final kind = m.group(1)!;
    final raw = m.group(2)!;
    late final String display;
    late final Color fg;
    late final Color bg;
    switch (kind) {
      case 'etapa':
        display = 'Etapa: $raw';
        fg = SesProjetosTheme.sidebarBg;
        bg = fg.withValues(alpha: 0.14);
        break;
      case 'entrega':
        display = 'Entrega: $raw';
        fg = const Color(0xFF1565C0);
        bg = fg.withValues(alpha: 0.12);
        break;
      case 'tarefa':
        display = 'Tarefa: $raw';
        fg = const Color(0xFF2E7D32);
        bg = fg.withValues(alpha: 0.12);
        break;
      case 'user':
        final pipe = raw.indexOf('|');
        final nomeVis =
            (pipe >= 0 ? raw.substring(0, pipe) : raw).replaceAll('¦', '|');
        final matVis =
            (pipe >= 0 ? raw.substring(pipe + 1) : '—').replaceAll('¦', '|');
        display = '@$nomeVis · mat. $matVis';
        fg = const Color(0xFF6A1B9A);
        bg = fg.withValues(alpha: 0.12);
        break;
      default:
        display = raw;
        fg = Colors.grey.shade800;
        bg = Colors.transparent;
    }
    spans.add(
      TextSpan(
        text: display,
        style: base.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
          backgroundColor: bg,
        ),
      ),
    );
    spans.add(const TextSpan(text: ' '));
    pos = m.end;
  }
  if (pos < texto.length) {
    spans.add(TextSpan(text: texto.substring(pos), style: base));
  }
  return spans;
}

/// Separador automático entre o bloco de citações/menções e o texto da mensagem.
const int _kEspacosDepoisCitacaoComentario = 5;

String get _kSepDepoisCitacaoComentario =>
    ' ' * _kEspacosDepoisCitacaoComentario;

enum _ComentInserirKind { usuario, plano }

_ComentInserirKind? _kindTrechoComentarioInserido(String trecho) {
  if (trecho.startsWith('[[user:')) return _ComentInserirKind.usuario;
  if (trecho.startsWith('[[etapa:') ||
      trecho.startsWith('[[entrega:') ||
      trecho.startsWith('[[tarefa:')) {
    return _ComentInserirKind.plano;
  }
  return null;
}

bool _textoTerminaComTokenCitacaoComentario(String s) {
  final t = s.trimRight();
  return RegExp(r'\[\[(?:etapa|entrega|tarefa|user):[^\]]+\]\]$').hasMatch(t);
}

String? _ultimoTokenCitacaoNoFim(String bTrim) {
  final re = RegExp(r'\[\[(?:etapa|entrega|tarefa|user):[^\]]+\]\]');
  RegExpMatch? last;
  for (final m in re.allMatches(bTrim)) {
    last = m;
  }
  if (last == null || last.end != bTrim.length) return null;
  return bTrim.substring(last.start, last.end);
}

/// Normaliza `autor : mensagem` e espaços em torno de `-` / `|` ao enviar.
String _normalizarCorpoComentarioEnvio(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return s;
  final sep = _kSepDepoisCitacaoComentario;
  final i = s.indexOf(' : ');
  if (i > 0 && s.substring(0, i).contains(']]')) {
    final left = s.substring(0, i).trim();
    final right = s.substring(i + 3).trim();
    s = '$left$sep$right';
  }
  s = s.replaceAll(RegExp(r'\s*-\s*'), ' - ');
  s = s.replaceAll(RegExp(r'\s*\|\s*'), ' | ');
  while (s.contains('$sep$sep')) {
    s = s.replaceAll('$sep$sep', sep);
  }
  return s;
}

/// Cores lavadas das colunas do Kanban (fundo + borda lateral).
abstract final class _KanbanColores {
  static const Color todoBg = Color(0xFFE8F5E9);
  static const Color todoBorder = Color(0xFFB2DFDB);
  static const Color doingBg = Color(0xFFFFFDE7);
  static const Color doingBorder = Color(0xFFFFF59D);
  static const Color revBg = Color(0xFFF0F0F0);
  static const Color revBorder = Color(0xFFBDBDBD);
  static const Color doneBg = Color(0xFFE8EEF7);
  static const Color doneBorder = Color(0xFF90CAF9);
}

/// Contagem de tarefas por coluna Kanban (visão geral / gráficos).
Map<TaskStatusProjeto, int> _contarTarefasPorStatusWorkspace(ProjectTree? tree) {
  final m = {for (final k in TaskStatusProjeto.values) k: 0};
  if (tree == null) return m;
  for (final a in tree.areas) {
    if (a.area.arquivadoAt != null) continue;
    for (final d in a.demands) {
      if (d.demand.arquivadoAt != null) continue;
      for (final t in d.tasks) {
        if (t.arquivadoAt != null) continue;
        m[t.status] = (m[t.status] ?? 0) + 1;
      }
    }
  }
  return m;
}

Color _corStatusTarefaWorkspace(TaskStatusProjeto s) {
  switch (s) {
    case TaskStatusProjeto.aberta:
      return const Color(0xFF546E7A);
    case TaskStatusProjeto.emAndamento:
      return const Color(0xFFF9A825);
    case TaskStatusProjeto.revisao:
      return const Color(0xFF7E57C2);
    case TaskStatusProjeto.concluida:
      return const Color(0xFF2E7D32);
  }
}

/// Sem arrastar com **mouse** nos eixos do scroll: na web isso roubava o gesto do [Draggable].
/// Toque/trackpad continuam rolando; mouse usa roda para rolar listas horizontais/verticais.
class _KanbanScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}

/// Detalhe do projeto: cabeçalho azul, abas (mock SES) e conteúdos com dados reais + complementos locais.
class ProjetoWorkspaceScreen extends StatefulWidget {
  const ProjetoWorkspaceScreen({
    super.key,
    required this.projetoId,
    this.usuarioLogado,
    this.initialTab = 0,
  });

  final String projetoId;
  final UsuarioModel? usuarioLogado;

  /// Índice inicial das abas (0 = Visão geral; Kanban = 2; Comentários = última).
  final int initialTab;

  @override
  State<ProjetoWorkspaceScreen> createState() => _ProjetoWorkspaceScreenState();
}

class _ProjetoWorkspaceScreenState extends State<ProjetoWorkspaceScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _repo = GestaoProjetosRepository();
  final _userRepo = UsuarioRepository();

  late TabController _tabController;
  ProjectTree? _tree;
  ProjectModel? _project;
  String? _gerenteNome;
  bool _loading = true;
  int? _riskSelected;
  /// Filtro por célula da matriz (P×I); `null` = mostrar todos os riscos.
  int? _riskFiltroProb;
  int? _riskFiltroImpacto;
  Set<String> _membrosTimesIds = {};
  List<TeamModel> _times = [];
  List<ProjectTeamMemberModel> _equipeProjeto = [];
  bool _membroAltaGestao = false;

  List<TaskKanbanMovimentacaoModel> _movKanbanServidor = [];
  List<ProjectPlanoAuditEntryModel> _auditServidor = [];
  bool _mostrarArquivadosKanban = false;
  final Set<String> _kanban5w2hAberto = {};
  /// Checklist do cartão Kanban: fechado por padrão para não poluir o cartão.
  final Set<String> _kanbanChecklistAberto = {};
  /// Por entrega: lista de tarefas arquivadas expandida no agrupamento do Kanban.
  final Set<String> _kanbanEntregaArquivadosExpandido = {};
  /// Por tarefa: itens de checklist arquivados expandidos no cartão.
  final Set<String> _kanbanChecklistArquivadoExpandido = {};

  List<ProjectCommentModel> _comentariosRemoto = [];
  bool _carregandoComentarios = false;
  /// Matrícula (minúscula) → id de usuário, para resolver `[[user:…|mat]]` ao enviar.
  final Map<String, String> _matriculaLowerParaUsuarioId = {};
  final _comentarioCtrl = TextEditingController();
  final _comentarioFocus = FocusNode();
  bool _heroDescExpanded = false;
  /// Em telas estreitas (< 720), o hero azul pode ser recolhido para liberar espaço ao conteúdo.
  bool _heroMobileCollapsed = false;

  static const _tabLabels = [
    'Visão geral',
    'Equipe',
    'Kanban',
    'Riscos',
    'KPIs',
    'Análise MAE',
    'Histórico',
    'Comentários',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final idx = widget.initialTab.clamp(0, _tabLabels.length - 1);
    _tabController = TabController(
        length: _tabLabels.length, vsync: this, initialIndex: idx);
    _tabController.addListener(_onTabWorkspaceChanged);
    _load();
  }

  static const _tabIndexComentarios = 7;

  void _onTabWorkspaceChanged() {
    if (_tabController.indexIsChanging) return;
    if (_tabController.index == _tabIndexComentarios) {
      unawaited(_marcarMencoesLidasSePossivel());
    }
    if (mounted) setState(() {});
  }

  Future<void> _marcarMencoesLidasSePossivel() async {
    final uid = widget.usuarioLogado?.id;
    if (uid == null || uid.isEmpty) return;
    try {
      await _repo.marcarMencoesComoLidasNoProjeto(
        projectId: widget.projetoId,
        usuarioId: uid,
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.removeListener(_onTabWorkspaceChanged);
    _tabController.dispose();
    _comentarioCtrl.dispose();
    _comentarioFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && mounted && !_loading) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = await _repo.getProjetoPorId(widget.projetoId);
      final tree = await _repo.carregarArvoreProjeto(widget.projetoId);
      var movs = <TaskKanbanMovimentacaoModel>[];
      var auds = <ProjectPlanoAuditEntryModel>[];
      try {
        movs = await _repo.listarMovimentacoesKanbanProjeto(widget.projetoId);
        auds = await _repo.listarAuditoriaPlanoProjeto(widget.projetoId);
      } catch (_) {}
      final membros = await _repo.listarUsuarioIdsMembrosDeAlgumTime();
      var equipe = <ProjectTeamMemberModel>[];
      try {
        equipe = await _repo.listarEquipeProjeto(widget.projetoId);
      } catch (_) {}
      String? gn;
      if (p?.gerenteProjetoId != null) {
        final u = await _userRepo.getUsuarioById(p!.gerenteProjetoId!);
        gn = u?.nome;
      } else {
        final m = p?.gerenteProjetoNomeManual?.trim();
        if (m != null && m.isNotEmpty) gn = m;
      }
      var alta = false;
      final uid = widget.usuarioLogado?.id;
      if (uid != null && uid.isNotEmpty) {
        try {
          alta = await _repo.usuarioMembroAltaGestao(uid);
        } catch (_) {}
      }
      final times = await _repo.listarTimes();
      if (mounted) {
        setState(() {
          _project = p;
          _tree = tree;
          _gerenteNome = gn;
          _membrosTimesIds = membros;
          _times = times;
          _equipeProjeto = equipe;
          _membroAltaGestao = alta;
          _riskSelected = null;
          _riskFiltroProb = null;
          _riskFiltroImpacto = null;
          _movKanbanServidor = movs;
          _auditServidor = auds;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (mounted) {
      await _atualizarMapaMatriculasMencao();
      await _carregarComentariosDoServidor();
      if (mounted && _tabController.index == _tabIndexComentarios) {
        await _marcarMencoesLidasSePossivel();
      }
    }
  }

  Future<void> _atualizarMapaMatriculasMencao() async {
    _matriculaLowerParaUsuarioId.clear();
    final ids = <String>{};
    for (final m in _equipeProjeto) {
      ids.add(m.usuarioId);
    }
    final p = _project;
    if (p?.gerenteProjetoId != null) ids.add(p!.gerenteProjetoId!);
    if (p?.patrocinadorId != null) ids.add(p!.patrocinadorId!);
    final cb = p?.createdBy;
    if (cb != null && cb.isNotEmpty) ids.add(cb);
    final tree = _tree;
    if (tree != null) {
      for (final a in tree.areas) {
        for (final d in a.demands) {
          for (final t in d.tasks) {
            final rid = t.responsavelId;
            if (rid != null && rid.isNotEmpty) ids.add(rid);
          }
        }
      }
    }
    if (ids.isEmpty) return;
    try {
      final todos = await _userRepo.getUsuarios();
      for (final u in todos) {
        if (u.id == null || !ids.contains(u.id)) continue;
        final mat = u.matricula?.trim();
        if (mat != null && mat.isNotEmpty) {
          _matriculaLowerParaUsuarioId[mat.toLowerCase()] = u.id!;
        }
      }
    } catch (_) {}
  }

  Future<void> _carregarComentariosDoServidor() async {
    if (!mounted) return;
    setState(() => _carregandoComentarios = true);
    try {
      final list = await _repo.listarComentariosProjeto(widget.projetoId);
      if (mounted) setState(() => _comentariosRemoto = list);
    } catch (e) {
      if (mounted) {
        setState(() => _comentariosRemoto = []);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível carregar comentários: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _carregandoComentarios = false);
    }
  }

  Set<String> _extrairUsuarioIdsMencionadosNoTexto(String body) {
    final re = RegExp(r'\[\[user:([^\]|]+)\|([^\]]+)\]\]');
    final out = <String>{};
    for (final m in re.allMatches(body)) {
      final matRaw = m.group(2)!.replaceAll('¦', '|').trim();
      if (matRaw.isEmpty || matRaw == '—' || matRaw == '-') continue;
      final uid = _matriculaLowerParaUsuarioId[matRaw.toLowerCase()];
      if (uid != null) out.add(uid);
    }
    return out;
  }

  Future<void> _enviarComentarioServidor() async {
    final t = _normalizarCorpoComentarioEnvio(_comentarioCtrl.text);
    if (t.isEmpty) return;
    final aid = widget.usuarioLogado?.id;
    if (aid == null || aid.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('É necessário estar logado para comentar.')),
        );
      }
      return;
    }
    final mencoes = _extrairUsuarioIdsMencionadosNoTexto(t).toList();
    try {
      await _repo.inserirComentarioProjeto(
        projectId: widget.projetoId,
        authorId: aid,
        body: t,
        mentionedUserIds: mencoes,
      );
      if (!mounted) return;
      _comentarioCtrl.clear();
      await _carregarComentariosDoServidor();
    } catch (e) {
      if (!mounted) return;
      var msg = 'Não foi possível enviar o comentário: $e';
      if (e is PostgrestException && e.code == '23503') {
        msg =
            'Não foi possível registrar o comentário: o cadastro do seu usuário (tabela usuarios) '
            'precisa estar alinhado ao login. Peça ao administrador para conferir o vínculo do seu id.';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  /// Abre o cadastro completo do TAP (termo + abas): criador ou Alta Gestão.
  bool _podeEditarTermoTapCompleto(ProjectModel proj) {
    final u = widget.usuarioLogado?.id;
    if (u == null || u.isEmpty) return false;
    final c = proj.createdBy;
    if (c != null && c.isNotEmpty && c == u) return true;
    return _membroAltaGestao;
  }

  /// Acesso ao workspace (painel / URL): criador, gerente, patrocinador, equipe RACI ou responsável por tarefa.
  bool _acessoWorkspace(ProjectModel p) {
    final u = widget.usuarioLogado?.id;
    if (u == null || u.isEmpty) return false;
    if (_membroAltaGestao) return true;
    if (p.createdBy == u) return true;
    if (p.gerenteProjetoId == u) return true;
    if (p.patrocinadorId == u) return true;
    if (_equipeProjeto.any((m) => m.usuarioId == u)) return true;
    final tree = _tree;
    if (tree != null && usuarioEhResponsavelEmAlgumaTarefa(tree, u)) {
      return true;
    }
    return false;
  }

  /// Etapas, entregas e tarefas no workspace (FAB, Kanban, lista).
  bool _podeEditarPlanoEstrutura(ProjectModel proj) {
    if (proj.status == StatusProjetoPublico.encerrado ||
        proj.status == StatusProjetoPublico.cancelado) {
      return false;
    }
    return _acessoWorkspace(proj);
  }

  /// Inclusão / edição / remoção de pessoas na equipe formal (RACI).
  bool _podeGerirEquipeFormal(ProjectModel proj) =>
      _podeEditarTermoTapCompleto(proj);

  double _pctTempoDecorridoProjeto(ProjectModel p) {
    final ini =
        DateTime(p.dataInicio.year, p.dataInicio.month, p.dataInicio.day);
    final fim = DateTime(p.dataFim.year, p.dataFim.month, p.dataFim.day);
    final hoje = DateTime.now();
    final h = DateTime(hoje.year, hoje.month, hoje.day);
    final total = fim.difference(ini).inDays + 1;
    if (total <= 0) return 1;
    final decorrido = h.difference(ini).inDays.clamp(0, total);
    return decorrido / total;
  }

  List<_TaskFlat> get _tasksFlat {
    final tree = _tree;
    if (tree == null) return [];
    final out = <_TaskFlat>[];
    for (var ai = 0; ai < tree.areas.length; ai++) {
      final a = tree.areas[ai];
      final etapaArquivada = a.area.arquivadoAt != null;
      for (var di = 0; di < a.demands.length; di++) {
        final d = a.demands[di];
        final demandaArquivada = d.demand.arquivadoAt != null;
        for (var ti = 0; ti < d.tasks.length; ti++) {
          final task = d.tasks[ti];
          out.add(_TaskFlat(
            areaNome: a.area.nome,
            demandNome: d.demand.nome,
            task: task,
            etapaOrdem: ai + 1,
            demandOrdem: di + 1,
            tarefaOrdem: ti + 1,
            etapaArquivada: etapaArquivada,
            demandaArquivada: demandaArquivada,
          ));
        }
      }
    }
    out.sort((a, b) => a.task.dataFim.compareTo(b.task.dataFim));
    return out;
  }

  List<_TaskFlat> _taskFlatsTarefasArquivadasNaDemanda(
    ProjectAreaTree at,
    ProjectDemandTree dt,
    int etapaOrdem1,
    int demandOrdem1,
  ) {
    final etapaArq = at.area.arquivadoAt != null;
    final demArq = dt.demand.arquivadoAt != null;
    final out = <_TaskFlat>[];
    for (var ti = 0; ti < dt.tasks.length; ti++) {
      final task = dt.tasks[ti];
      if (task.arquivadoAt == null) continue;
      out.add(_TaskFlat(
        areaNome: at.area.nome,
        demandNome: dt.demand.nome,
        task: task,
        etapaOrdem: etapaOrdem1,
        demandOrdem: demandOrdem1,
        tarefaOrdem: ti + 1,
        etapaArquivada: etapaArq,
        demandaArquivada: demArq,
      ));
    }
    return out;
  }

  ProjectDemandModel? _demandaPorId(String demandId) {
    final tree = _tree;
    if (tree == null) return null;
    for (final at in tree.areas) {
      for (final dt in at.demands) {
        if (dt.demand.id == demandId) return dt.demand;
      }
    }
    return null;
  }

  Map<String, String> _responsaveisRapidosPlano() =>
      responsaveisPlanoVisiveisParaTarefa(
        responsaveisUnicosDoPlano(_tree),
        _membrosTimesIds,
      );

  Future<void> _snackErro(Object e) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Erro: $e')));
  }

  Future<({bool confirmou, String? observacao})>
      _dialogoObservacaoMovimentacaoKanban({
    required TaskStatusProjeto de,
    required TaskStatusProjeto para,
  }) async {
    final ctrl = TextEditingController();
    final r = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Movimentar no Kanban'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Coluna ${_statusLabel(de)} → ${_statusLabel(para)}.',
                style: TextStyle(color: Colors.grey.shade800, height: 1.35),
              ),
              const SizedBox(height: 14),
              Text(
                'Deseja registrar alguma observação sobre esta movimentação?',
                style: TextStyle(
                    fontWeight: FontWeight.w600, color: Colors.grey.shade900),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Observação (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (r != true) {
      return (confirmou: false, observacao: null);
    }
    final o = ctrl.text.trim();
    return (confirmou: true, observacao: o.isEmpty ? null : o);
  }

  Future<void> _atualizarTarefaStatus(
    TaskProjetoModel t,
    TaskStatusProjeto status, {
    bool registrarMovimentacaoKanban = false,
    _TaskFlat? contextoPlano,
  }) async {
    final anterior = t.status;
    if (anterior == status) return;
    String? observacao;
    if (registrarMovimentacaoKanban) {
      final d = await _dialogoObservacaoMovimentacaoKanban(
          de: anterior, para: status);
      if (!d.confirmou) return;
      observacao = d.observacao;
    }
    final uid = widget.usuarioLogado?.id;
    try {
      await _repo.atualizarTarefa(t.copyWith(status: status));
      if (registrarMovimentacaoKanban &&
          uid != null &&
          uid.isNotEmpty) {
        try {
          await _repo.registrarMovimentacaoKanban(
            projectId: widget.projetoId,
            taskId: t.id,
            usuarioId: uid,
            de: anterior,
            para: status,
            observacao: observacao,
          );
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content: Text(
                      'Status atualizado; histórico Kanban não gravado: $e')),
            );
          }
        }
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status: ${_statusLabel(status)}')),
        );
      }
    } catch (e) {
      await _snackErro(e);
    }
  }

  Future<void> _editarTarefaDialog(_TaskFlat tf) async {
    final demanda = _demandaPorId(tf.task.demandId);
    if (demanda == null) {
      await _snackErro('Entrega da tarefa não encontrada.');
      return;
    }
    final m = await showTarefaFormDialog(
      context,
      demanda: demanda,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      existente: tf.task,
      usuarioRepo: _userRepo,
      responsaveisRapidosDoPlano: _responsaveisRapidosPlano(),
      arvorePlano: _tree,
    );
    if (m == null) return;
    try {
      await _repo.atualizarTarefa(m);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Tarefa atualizada.')));
      }
    } catch (e) {
      await _snackErro(e);
    }
  }

  Future<void> _editarEntregaKanban(ProjectAreaTree at, ProjectDemandTree dt) async {
    final m = await showDemandaFormDialog(
      context,
      area: at.area,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      existente: dt.demand,
      usuarioRepo: _userRepo,
      arvorePlano: _tree,
    );
    if (m == null) return;
    try {
      await _repo.atualizarDemanda(m);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Entrega atualizada.')),
        );
      }
    } catch (e) {
      await _snackErro(e);
    }
  }

  Future<ProjectDemandModel?> _escolherEntregaDialog() async {
    final tree = _tree;
    if (tree == null) return null;
    final itens = <({ProjectDemandModel d, String label})>[];
    for (final at in tree.areas) {
      for (final dt in at.demands) {
        itens.add((d: dt.demand, label: '${at.area.nome} › ${dt.demand.nome}'));
      }
    }
    if (itens.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Cadastre etapas e entregas no TAP (editar projeto) antes de criar tarefas.'),
          ),
        );
      }
      return null;
    }
    return showDialog<ProjectDemandModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nova tarefa'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: itens.length,
            itemBuilder: (_, i) {
              final e = itens[i];
              return ListTile(
                title:
                    Text(e.label, maxLines: 3, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(ctx, e.d),
              );
            },
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
        ],
      ),
    );
  }

  Future<void> _sheetIncluirNoPlano() async {
    final proj = _project;
    if (proj == null || !_podeEditarPlanoEstrutura(proj)) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!proj.planoSimples)
                ListTile(
                  leading: const Icon(Icons.view_timeline_outlined),
                  title: const Text('Nova etapa'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _abrirNovaEtapaWorkspace();
                  },
                ),
              ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: const Text('Nova entrega'),
                onTap: () {
                  Navigator.pop(ctx);
                  _abrirNovaEntregaWorkspace();
                },
              ),
              ListTile(
                leading: const Icon(Icons.add_task_outlined),
                title: const Text('Nova tarefa'),
                onTap: () {
                  Navigator.pop(ctx);
                  _abrirNovaTarefa();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<String?> _escolherTimeCronogramaSimplesWorkspace() async {
    if (_times.isEmpty) return null;
    String? tid = _times.first.id;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Time do cronograma'),
          content: StatefulBuilder(
            builder: (context, setSt) {
              return DropdownButtonFormField<String>(
                initialValue: tid,
                decoration: const InputDecoration(labelText: 'Time'),
                items: _times
                    .map((t) =>
                        DropdownMenuItem(value: t.id, child: Text(t.nome)))
                    .toList(),
                onChanged: (v) => setSt(() => tid = v),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                tid = null;
                Navigator.pop(ctx);
              },
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Ok'),
            ),
          ],
        );
      },
    );
    return tid;
  }

  Future<ProjectAreaModel?> _garantirAreaPlanoSimplesWorkspace(
      ProjectModel projeto) async {
    var tree = _tree;
    if (tree != null && tree.areas.isNotEmpty) {
      return tree.areas.first.area;
    }
    final teamId = await _escolherTimeCronogramaSimplesWorkspace();
    if (teamId == null || teamId.isEmpty) return null;
    try {
      await _repo.criarArea(
        ProjectAreaModel(
          id: '',
          projectId: projeto.id,
          teamId: teamId,
          nome: 'Cronograma',
          dataInicio: projeto.dataInicio,
          dataFim: projeto.dataFim,
        ),
      );
      await _load();
      tree = _tree;
      if (tree != null && tree.areas.isNotEmpty) {
        return tree.areas.first.area;
      }
    } catch (e) {
      await _snackErro(e);
    }
    return null;
  }

  Future<void> _abrirNovaEtapaWorkspace() async {
    final proj = _project;
    if (proj == null || !_podeEditarPlanoEstrutura(proj)) return;
    if (proj.planoSimples) return;
    if (_times.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cadastre um time em Gestão de times antes.'),
          ),
        );
      }
      return;
    }
    final m = await showAreaFormDialog(
      context,
      projeto: proj,
      times: _times,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      usuarioRepo: _userRepo,
      arvorePlano: _tree,
    );
    if (m == null) return;
    try {
      await _repo.criarArea(m);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Etapa criada.')),
        );
      }
    } catch (e) {
      await _snackErro(e);
    }
  }

  Future<void> _abrirNovaEntregaWorkspace() async {
    final proj = _project;
    if (proj == null || !_podeEditarPlanoEstrutura(proj)) return;
    ProjectAreaModel? area;
    final tree = _tree;
    if (proj.planoSimples) {
      area = await _garantirAreaPlanoSimplesWorkspace(proj);
    } else {
      if (tree == null || tree.areas.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Inclua uma etapa antes (Nova etapa).'),
            ),
          );
        }
        return;
      }
      if (tree.areas.length == 1) {
        area = tree.areas.first.area;
      } else {
        if (!mounted) return;
        area = await showDialog<ProjectAreaModel>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: const Text('Em qual etapa?'),
            children: [
              for (final at in tree.areas)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, at.area),
                  child: Text(at.area.nome, maxLines: 2),
                ),
            ],
          ),
        );
      }
    }
    if (area == null) return;
    if (!mounted) return;
    final d = await showDemandaFormDialog(
      context,
      area: area,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      usuarioRepo: _userRepo,
      arvorePlano: _tree,
    );
    if (d == null) return;
    try {
      await _repo.criarDemanda(d);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Entrega criada.')),
        );
      }
    } catch (e) {
      await _snackErro(e);
    }
  }

  Future<void> _abrirNovaTarefa() async {
    final d = await _escolherEntregaDialog();
    if (d == null || !mounted) return;
    await _abrirNovaTarefaParaDemanda(d);
  }

  Future<void> _abrirNovaTarefaParaDemanda(ProjectDemandModel demanda) async {
    if (!mounted) return;
    await fluxoNovaTarefaComOpcaoRepetir(
      context: context,
      demanda: demanda,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      usuarioRepo: _userRepo,
      persistir: (tk) async {
        await _repo.criarTarefa(tk);
        await _load();
      },
      onErro: _snackErro,
      responsaveisRapidosResolver: _responsaveisRapidosPlano,
      arvorePlano: _tree,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final proj = _project;
    if (proj == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Projeto')),
        body: const Center(child: Text('Projeto não encontrado.')),
      );
    }

    if (!_acessoWorkspace(proj)) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Projeto'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Você não tem permissão para ver este projeto. '
              'Peça para ser incluído na equipe do TAP (aba Equipe), '
              'ou fale com a Alta Gestão.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.4,
                color: Colors.grey.shade800,
              ),
            ),
          ),
        ),
      );
    }

    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final hoje = DateTime.now();
    final diasRest = proj.dataFim
        .difference(DateTime(hoje.year, hoje.month, hoje.day))
        .inDays;
    final pctTarefas = percentualTarefasConcluidas(_tree);
    final progPct = (pctTarefas ?? 0).round().clamp(0, 100);
    final orcPct = proj.orcamentoEstimado != null && proj.orcamentoEstimado! > 0
        ? (progPct.clamp(0, 100))
        : 66;
    final riscoCount = proj.riscosIniciais.length;

    final tabIx = _tabController.index;
    final fabKanban = tabIx == 2;
    final fabRisco = tabIx == 3;
    final projBloqueado = proj.status == StatusProjetoPublico.encerrado ||
        proj.status == StatusProjetoPublico.cancelado;
    final podePlano = _podeEditarPlanoEstrutura(proj);
    final mostrarFabPlano =
        fabKanban && podePlano && !projBloqueado && !_loading;

    return Scaffold(
      backgroundColor: SesProjetosTheme.pageBg,
      appBar: AppBar(
        backgroundColor: SesProjetosTheme.cardWhite,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.black87,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Colors.grey.shade200),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Workspace · SES Projetos',
              style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w600),
            ),
            Text(
              proj.nome,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87),
            ),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (proj.status != StatusProjetoPublico.encerrado &&
              proj.status != StatusProjetoPublico.cancelado &&
              _podeEditarTermoTapCompleto(proj))
            IconButton(
              tooltip: 'Editar termo e plano (TAP)',
              icon: const Icon(Icons.edit_note_outlined),
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (ctx) => ProjetoCadastroScreen(
                      projetoExistente: proj,
                      usuarioLogado: widget.usuarioLogado,
                      createdBy: proj.createdBy,
                      embedded: false,
                      permitirEdicaoPlanoForaRascunho: true,
                    ),
                  ),
                );
                if (mounted) await _load();
              },
            ),
        ],
      ),
      floatingActionButton: !_loading
          ? (mostrarFabPlano
              ? FloatingActionButton.extended(
                  backgroundColor: SesProjetosTheme.sidebarBg,
                  foregroundColor: Colors.white,
                  onPressed: _sheetIncluirNoPlano,
                  icon: const Icon(Icons.add_chart_outlined),
                  label: const Text('Incluir no plano'),
                )
              : fabRisco && !projBloqueado
                  ? FloatingActionButton.extended(
                      backgroundColor: SesProjetosTheme.sidebarBg,
                      foregroundColor: Colors.white,
                      onPressed: () => _dialogRisco(proj),
                      icon: const Icon(Icons.add_moderator_outlined),
                      label: const Text('Novo risco'),
                    )
                  : null)
          : null,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = MediaQuery.sizeOf(context).width < 720;
          final hero = _heroHeader(
            context,
            proj: proj,
            df: df,
            diasRest: diasRest,
            progPct: progPct,
            orcPct: orcPct,
            riscoCount: riscoCount,
          );
          // Em telas baixas o hero completo + TabBar excede a altura do body e estoura a Column.
          const tabBarH = 52.0;
          const minTabViewH = 96.0;
          Widget heroSlot = hero;
          if (narrow &&
              !_heroMobileCollapsed &&
              constraints.hasBoundedHeight) {
            final H = constraints.maxHeight;
            final roomHeroExp = math.max(0.0, H - tabBarH);
            var maxHero = roomHeroExp - minTabViewH;
            if (maxHero < 64) {
              maxHero = roomHeroExp * 0.5;
            }
            final hi = math.max(32.0, roomHeroExp - 2);
            maxHero = maxHero.clamp(40.0, hi);
            maxHero = math.min(maxHero, roomHeroExp * 0.58);
            heroSlot = ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHero),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                clipBehavior: Clip.hardEdge,
                child: hero,
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heroSlot,
              Material(
                elevation: 1,
                shadowColor: Colors.black26,
                color: SesProjetosTheme.cardWhite,
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  dividerColor: Colors.transparent,
                  labelColor: SesProjetosTheme.sidebarBg,
                  unselectedLabelColor: Colors.grey.shade600,
                  labelStyle:
                      const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  unselectedLabelStyle:
                      const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                  indicator: const UnderlineTabIndicator(
                    borderSide:
                        BorderSide(width: 3, color: SesProjetosTheme.sidebarBg),
                    insets: EdgeInsets.symmetric(horizontal: 10),
                  ),
                  tabs: [for (final l in _tabLabels) Tab(text: l)],
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: SesProjetosTheme.pageBg,
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _tabVisaoGeral(proj, progPct),
                      _tabEquipe(proj),
                      _tabKanban(),
                      _tabRiscos(proj),
                      _tabKpis(progPct),
                      _tabMae(),
                      _tabHistorico(),
                      _tabComentarios(),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _heroCronogramaStrip(ProjectModel proj, int diasRest) {
    final tree = _tree;
    final pctDec = _pctTempoDecorridoProjeto(proj);
    final projecao = dataProjecaoFimPorRitmo(proj, tree);
    final atrRitmo = projecaoAposPrazoPlanejado(proj, tree);
    final alertaPrazo =
        diasRest < 30 && proj.status == StatusProjetoPublico.emExecucao;
    final risco = atrRitmo || alertaPrazo;
    final df = DateFormat('dd/MM/yyyy', 'pt_BR');

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule,
                  size: 16, color: Colors.white.withValues(alpha: 0.88)),
              const SizedBox(width: 8),
              Text(
                'Linha do tempo',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              Text(
                '${(pctDec * 100).round()}% do prazo decorrido',
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pctDec.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: Colors.white24,
              color: risco
                  ? SesProjetosTheme.accentOrange
                  : Colors.lightGreenAccent.shade400,
            ),
          ),
          if (projecao != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  atrRitmo ? Icons.flag_circle_outlined : Icons.flag_outlined,
                  size: 15,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Projeção de término (ritmo atual): ${df.format(projecao)}'
                    '${atrRitmo ? ' — após o prazo planejado' : ''}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (risco) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded,
                    size: 15, color: Colors.orange.shade100),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    atrRitmo
                        ? 'Ritmo atual não fecha no prazo — revise escopo ou recursos.'
                        : 'Prazo próximo — revise o cronograma e prioridades.',
                    style: TextStyle(
                        color: Colors.orange.shade50,
                        fontSize: 11.5,
                        height: 1.3),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroHeader(
    BuildContext context, {
    required ProjectModel proj,
    required DateFormat df,
    required int diasRest,
    required int progPct,
    required int orcPct,
    required int riscoCount,
  }) {
    return LayoutBuilder(
      builder: (context, c) {
        final narrow = c.maxWidth < 720;
        return Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
              narrow ? 12 : 18, narrow ? 10 : 12, narrow ? 12 : 18, 10),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [SesProjetosTheme.headerHero, Color(0xFF243B6B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: ClipRect(
              clipBehavior: Clip.hardEdge,
              child: narrow && _heroMobileCollapsed
                  ? _heroMobileCollapsedBar(context, proj, progPct, diasRest)
                  : Column(
                    key: const ValueKey('hero_expanded'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (narrow)
                        Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            icon: const Icon(Icons.unfold_less_outlined),
                            color: Colors.white70,
                            tooltip: 'Minimizar cabeçalho',
                            onPressed: () => setState(
                                () => _heroMobileCollapsed = true),
                          ),
                        ),
                      if (narrow)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ring(progPct),
                            const SizedBox(height: 10),
                            _heroTextBlock(context, proj, df, diasRest),
                          ],
                        )
                      else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ring(progPct),
                            const SizedBox(width: 16),
                            Expanded(
                                child: _heroTextBlock(
                                    context, proj, df, diasRest)),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: (c.maxWidth * 0.30).clamp(220.0, 380.0),
                              child: _heroKpis(riscoCount, orcPct, narrow: false),
                            ),
                          ],
                        ),
                      if (narrow) ...[
                        const SizedBox(height: 10),
                        _heroKpis(riscoCount, orcPct, narrow: true),
                      ],
                      _heroCronogramaStrip(proj, diasRest),
                    ],
                  ),
            ),
          ),
        );
      },
    );
  }

  /// Faixa compacta do hero em mobile (mesma identidade visual; toque expande de novo).
  Widget _heroMobileCollapsedBar(
    BuildContext context,
    ProjectModel proj,
    int progPct,
    int diasRest,
  ) {
    return Material(
      key: const ValueKey('hero_collapsed'),
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _heroMobileCollapsed = false),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 40,
                child: Text(
                  '$progPct%',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  proj.nome,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: SesProjetosTheme.success.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  StatusProjetoPublico.labelPt(proj.status),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.expand_more, color: Colors.white70),
                tooltip: 'Expandir resumo do projeto',
                onPressed: () =>
                    setState(() => _heroMobileCollapsed = false),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ring(int pct) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: pct / 100.0),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        const size = 76.0;
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: size,
                height: size,
                child: CircularProgressIndicator(
                  value: v,
                  strokeWidth: 6,
                  backgroundColor: Colors.white24,
                  color: Colors.white,
                ),
              ),
              Text(
                '${(v * 100).round()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _heroTextBlock(
    BuildContext context,
    ProjectModel proj,
    DateFormat df,
    int diasRest,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                proj.nome,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: SesProjetosTheme.success.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                StatusProjetoPublico.labelPt(proj.status),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Builder(
          builder: (context) {
            final desc = proj.descricao ?? proj.escopo ?? proj.objetivos ?? '—';
            final long = desc.length > 120 || desc.contains('\n');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  desc,
                  maxLines: _heroDescExpanded ? 8 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      height: 1.35,
                      fontSize: 13.5),
                ),
                if (long)
                  TextButton(
                    onPressed: () =>
                        setState(() => _heroDescExpanded = !_heroDescExpanded),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: Colors.white70,
                    ),
                    child: Text(
                      _heroDescExpanded
                          ? 'Ver menos'
                          : 'Ver descrição completa',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            _meta('Início', df.format(proj.dataInicio)),
            _meta('Prazo previsto', df.format(proj.dataFim)),
            _meta(
              'Dias restantes',
              diasRest < 0 ? 'Encerrado' : '$diasRest',
            ),
            _meta('Responsável', _gerenteNome ?? '—'),
          ],
        ),
      ],
    );
  }

  Widget _meta(String k, String v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
        Text(
          v,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _heroKpis(int riscoCount, int orcPct, {required bool narrow}) {
    Widget card(IconData i, String t, String v, {required bool compact}) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: 10,
          vertical: compact ? 7 : 10,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(i, color: Colors.white70, size: compact ? 16 : 18),
                Expanded(
                  child: Text(
                    v,
                    textAlign: TextAlign.end,
                    maxLines: compact ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: compact ? 12.5 : 16,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 3 : 4),
            Text(
              t,
              maxLines: compact ? 2 : 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.78),
                fontSize: compact ? 9.5 : 10.5,
                height: 1.2,
              ),
            ),
          ],
        ),
      );
    }

    final wTarefas =
        '${_tree?.tarefasConcluidas ?? 0}/${_tree?.totalTarefas ?? 0}';
    final soma5w2h = _tree?.somaQuanto5w2h ?? 0.0;
    final txtSoma5w2h = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: r'R$',
      decimalDigits: 2,
    ).format(soma5w2h);
    final cards = <Widget>[
      card(Icons.checklist, 'Tarefas no plano', wTarefas, compact: narrow),
      card(Icons.warning_amber_outlined, 'Riscos (termo)', '$riscoCount',
          compact: narrow),
      card(Icons.pie_chart_outline, 'Budget (estim.)', '$orcPct%',
          compact: narrow),
      card(Icons.account_balance_wallet_outlined, 'Σ 5W2H (Quanto)',
          txtSoma5w2h,
          compact: narrow),
    ];

    if (narrow) {
      return SizedBox(
        height: 118,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: cards.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => SizedBox(width: 132, child: cards[i]),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 8),
            Expanded(child: cards[1]),
            const SizedBox(width: 8),
            Expanded(child: cards[2]),
            const SizedBox(width: 8),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }

  Widget _workspaceSectionTitle(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 22, color: SesProjetosTheme.sidebarBg),
        const SizedBox(width: 8),
        Text(title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800)),
      ],
    );
  }

  String _tapPdfSlugNome(ProjectModel proj) {
    final nome = proj.nome.trim().replaceAll(RegExp(r'[^\w\-]+'), '_');
    if (nome.isNotEmpty) return nome;
    final id = widget.projetoId;
    return id.length <= 8 ? id : id.substring(0, 8);
  }

  Future<void> _abrirDownloadTapPdf(ProjectModel proj) async {
    if (!mounted) return;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (ctx) => TapPdfPreviewScreen(
            projeto: proj,
            arvore: _tree,
            pdfFileName: 'tap-${_tapPdfSlugNome(proj)}.pdf',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao abrir PDF do TAP: $e')),
        );
      }
    }
  }

  Widget _tabVisaoGeral(ProjectModel proj, int progPct) {
    final tipo = TipoProjetoPublico.label(
      TipoProjetoPublico.fromDb(proj.tipoProjeto) ?? TipoProjetoPublico.outros,
    );
    final tree = _tree;
    final pctTempo =
        (_pctTempoDecorridoProjeto(proj) * 100).clamp(0, 100).round();
    final mapSt = _contarTarefasPorStatusWorkspace(tree);
    final totT = mapSt.values.fold<int>(0, (a, b) => a + b);
    final fmtMoeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');
    final riscos = proj.riscosIniciais;
    var expostoBaixo = 0;
    var expostoMed = 0;
    var expostoAlto = 0;
    for (final r in riscos) {
      final s = r.score;
      if (s <= 7) {
        expostoBaixo++;
      } else if (s <= 14) {
        expostoMed++;
      } else {
        expostoAlto++;
      }
    }
    final projLin = projecaoAposPrazoPlanejado(proj, tree);
    final gut = proj.gutProduto;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final pad = w > 900 ? 20.0 : 12.0;
        final wideCharts = w >= 760;

        Widget linhaCharts() {
          final pie = _vgCard(
            'Distribuição do plano (Kanban)',
            totT == 0
                ? const SizedBox(
                    height: 120,
                    child: Center(child: Text('Sem tarefas no plano')),
                  )
                : SizedBox(height: 220, child: _vgPieTarefas(mapSt)),
          );
          final risco = _vgCard(
            'Nível de exposição — riscos do TAP (score P×I)',
            riscos.isEmpty
                ? const SizedBox(
                    height: 120,
                    child: Center(
                      child: Text('Nenhum risco cadastrado no termo.'),
                    ),
                  )
                : SizedBox(
                    height: 220,
                    child: _vgBarExposicaoRiscos(
                        expostoBaixo, expostoMed, expostoAlto),
                  ),
          );
          if (wideCharts) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: pie),
                const SizedBox(width: 12),
                Expanded(child: risco),
              ],
            );
          }
          return Column(
            children: [
              pie,
              const SizedBox(height: 12),
              risco,
            ],
          );
        }

        return SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _workspaceSectionTitle(
                          Icons.dashboard_customize_outlined,
                          'Painel estratégico — visão geral',
                        ),
                      ),
                      IconButton(
                        tooltip: 'Baixar PDF do TAP',
                        icon: const Icon(Icons.picture_as_pdf_outlined,
                            color: SesProjetosTheme.sidebarBg),
                        onPressed: () => _abrirDownloadTapPdf(proj),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'KPIs e gráficos alinhados ao TAP e ao cronograma. Tipo: $tipo. '
                    'Percentual de entregas = tarefas “Concluído” / total (mesma base do Kanban).',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.grey.shade700,
                      height: 1.4,
                    ),
                  ),
                  if (proj.status == StatusProjetoPublico.emAnalise) ...[
                    const SizedBox(height: 12),
                    Material(
                      color: const Color(0xFFFFF8E1),
                      borderRadius: BorderRadius.circular(12),
                      child: ListTile(
                        leading: Icon(Icons.hourglass_top,
                            color: Colors.orange.shade800),
                        title: const Text('TAP em análise'),
                        subtitle: Text(
                          'Aguardando decisão da Alta Gestão. '
                          'Quem pode editar o termo: autor do cadastro ou membros do time Alta Gestão.',
                          style: TextStyle(
                            color: Colors.grey.shade800,
                            height: 1.35,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, c) {
                      const gap = 10.0;
                      final n = c.maxWidth > 920 ? 4 : (c.maxWidth > 520 ? 2 : 1);
                      final cell =
                          n <= 1 ? c.maxWidth : (c.maxWidth - (n - 1) * gap) / n;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          SizedBox(
                            width: cell,
                            child: _vgKpiTile(
                              'Avanço do plano',
                              '$progPct%',
                              '$totT tarefa(s) no cronograma',
                              progPct / 100,
                              SesProjetosTheme.sidebarBg,
                            ),
                          ),
                          SizedBox(
                            width: cell,
                            child: _vgKpiTile(
                              'Tempo do prazo macro',
                              '$pctTempo%',
                              'Decorrido (início → data fim)',
                              pctTempo / 100,
                              Colors.indigo,
                            ),
                          ),
                          SizedBox(
                            width: cell,
                            child: _vgKpiTile(
                              'Riscos no TAP',
                              '${riscos.length}',
                              projLin
                                  ? 'Projeção linear: término após prazo'
                                  : 'Projeção linear sob controle',
                              null,
                              projLin
                                  ? SesProjetosTheme.danger
                                  : SesProjetosTheme.success,
                              subHighlight: projLin,
                            ),
                          ),
                          SizedBox(
                            width: cell,
                            child: _vgKpiTile(
                              'Prioridade GUT',
                              gut?.toString() ?? '—',
                              proj.projetoEstrategico
                                  ? 'Marcado estratégico no portfólio'
                                  : 'Demais projetos',
                              null,
                              proj.projetoEstrategico
                                  ? Colors.deepOrange
                                  : Colors.blueGrey,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    proj.orcamentoEstimado != null
                        ? 'Orçamento estimado (TAP): ${fmtMoeda.format(proj.orcamentoEstimado!)}'
                        : 'Orçamento estimado não informado no TAP.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 16),
                  _vgCard(
                    'Comparativo: % entregas × % tempo decorrido',
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        height: 200,
                        child: _vgBarComparativo(
                          progPct.toDouble(), pctTempo.toDouble()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  linhaCharts(),
                  if ((proj.alinhamentoEstrategico ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _workspaceSectionTitle(Icons.alt_route_outlined,
                        'Alinhamento estratégico (texto do TAP)'),
                    const SizedBox(height: 10),
                    _vgCard(
                      '',
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(
                          proj.alinhamentoEstrategico!.trim(),
                          style: TextStyle(
                            height: 1.45,
                            color: Colors.grey.shade900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _vgCard(String title, Widget child) {
    return Material(
      color: Colors.white,
      elevation: 1,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title.isNotEmpty) ...[
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }

  Widget _vgKpiTile(
    String titulo,
    String valor,
    String subtitulo,
    double? progress,
    Color accent, {
    bool subHighlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 3,
            height: 18,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            titulo,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            valor,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitulo,
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              color: subHighlight
                  ? SesProjetosTheme.danger
                  : Colors.grey.shade600,
              fontWeight:
                  subHighlight ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: accent.withValues(alpha: 0.12),
                color: accent,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _vgPieTarefas(Map<TaskStatusProjeto, int> mapSt) {
    final entries = TaskStatusProjeto.values
        .where((k) => (mapSt[k] ?? 0) > 0)
        .map((k) => MapEntry(k, mapSt[k]!))
        .toList();
    if (entries.isEmpty) {
      return const Center(child: Text('Sem dados'));
    }
    return Column(
      children: [
        Expanded(
          child: PieChart(
            PieChartData(
              sectionsSpace: 1,
              centerSpaceRadius: 44,
              sections: [
                for (var i = 0; i < entries.length; i++)
                  PieChartSectionData(
                    color: _corStatusTarefaWorkspace(entries[i].key),
                    value: entries[i].value.toDouble(),
                    title: '${entries[i].value}',
                    radius: 54,
                    titleStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            for (final e in entries)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _corStatusTarefaWorkspace(e.key),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${labelColunaKanbanPt(e.key)}: ${e.value}',
                    style: const TextStyle(fontSize: 10.5),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  Widget _vgBarExposicaoRiscos(int baixo, int med, int alto) {
    final sum = baixo + med + alto;
    final maxY = math.max(1, sum).toDouble();
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY * 1.12,
        minY: 0,
        barGroups: [
          BarChartGroupData(
            x: 0,
            barRods: [
              BarChartRodData(
                toY: baixo.toDouble(),
                width: 22,
                color: SesProjetosTheme.success,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
          BarChartGroupData(
            x: 1,
            barRods: [
              BarChartRodData(
                toY: med.toDouble(),
                width: 22,
                color: SesProjetosTheme.accentOrange,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
          BarChartGroupData(
            x: 2,
            barRods: [
              BarChartRodData(
                toY: alto.toDouble(),
                width: 22,
                color: SesProjetosTheme.danger,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
        ],
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (v, m) {
                const labels = ['Baixo\n(1–7)', 'Médio\n(8–14)', 'Alto\n(15–25)'];
                final i = v.toInt();
                if (i < 0 || i > 2) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    labels[i],
                    style: const TextStyle(fontSize: 9, height: 1.1),
                    textAlign: TextAlign.center,
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: maxY <= 4 ? 1 : null,
              getTitlesWidget: (v, m) => Text(
                '${v.toInt()}',
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: true),
      ),
    );
  }

  Widget _vgBarComparativo(double progEntrega, double progTempo) {
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: 100,
        minY: 0,
        barGroups: [
          BarChartGroupData(
            x: 0,
            barRods: [
              BarChartRodData(
                toY: progEntrega.clamp(0, 100),
                width: 40,
                color: SesProjetosTheme.sidebarBg,
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
          BarChartGroupData(
            x: 1,
            barRods: [
              BarChartRodData(
                toY: progTempo.clamp(0, 100),
                width: 40,
                color: Colors.indigo,
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
        ],
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (v, m) {
                if (v.toInt() == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child:
                        Text('% entregas', style: TextStyle(fontSize: 10)),
                  );
                }
                if (v.toInt() == 1) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('% tempo macro',
                        style: TextStyle(fontSize: 10)),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              interval: 25,
              getTitlesWidget: (v, m) => Text(
                '${v.toInt()}%',
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: const FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 25,
        ),
        borderData: FlBorderData(show: true),
      ),
    );
  }

  Widget _tabKanban() {
    final proj = _project!;
    final podePlano = _podeEditarPlanoEstrutura(proj);
    final list = _tasksFlat;
    final ativas =
        list.where((e) => !e.foraDoFluxoAtivoKanban).toList();
    final arquivadas =
        list.where((e) => e.foraDoFluxoAtivoKanban).toList();
    final aFazer = ativas
        .where((e) => e.task.status == TaskStatusProjeto.aberta)
        .toList();
    final and = ativas
        .where((e) => e.task.status == TaskStatusProjeto.emAndamento)
        .toList();
    final rev = ativas
        .where((e) => e.task.status == TaskStatusProjeto.revisao)
        .toList();
    final done = ativas
        .where((e) => e.task.status == TaskStatusProjeto.concluida)
        .toList();

    return LayoutBuilder(
      builder: (context, c) {
        final horizontal = c.maxWidth > 900;
        final children = <Widget>[
          _kanbanCol(
            'A fazer',
            aFazer,
            colunaStatus: TaskStatusProjeto.aberta,
            internalScroll: horizontal,
            washBg: _KanbanColores.todoBg,
            washBorder: _KanbanColores.todoBorder,
            podeEditar: podePlano,
          ),
          _kanbanCol(
            'Em andamento',
            and,
            colunaStatus: TaskStatusProjeto.emAndamento,
            internalScroll: horizontal,
            washBg: _KanbanColores.doingBg,
            washBorder: _KanbanColores.doingBorder,
            podeEditar: podePlano,
          ),
          _kanbanCol(
            'Revisão',
            rev,
            colunaStatus: TaskStatusProjeto.revisao,
            internalScroll: horizontal,
            washBg: _KanbanColores.revBg,
            washBorder: _KanbanColores.revBorder,
            podeEditar: podePlano,
          ),
          _kanbanCol(
            'Concluído',
            done,
            colunaStatus: TaskStatusProjeto.concluida,
            internalScroll: horizontal,
            washBg: _KanbanColores.doneBg,
            washBorder: _KanbanColores.doneBorder,
            podeEditar: podePlano,
          ),
        ];
        if (_mostrarArquivadosKanban && arquivadas.isNotEmpty) {
          children.add(
            _kanbanColArquivados(
              arquivadas,
              internalScroll: horizontal,
              podeEditar: podePlano,
            ),
          );
        }
        final hint = Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                podePlano
                    ? 'Arraste o cartão para outra coluna (exceto controles do checklist, botão 5W2H e menu ⋮). '
                        'Toque no cartão ou use ⋮ para editar a tarefa; no cabeçalho da entrega, ⋮ inclui «Editar entrega». '
                        'Em cada entrega e em cada tarefa há expansão para itens arquivados (tarefas / checklist). '
                        'Ao mover de coluna, você pode registrar observação; o histórico fica na aba Histórico.'
                    : 'Visualização do Kanban. Quem faz parte do projeto pode alterar status quando o plano estiver editável.',
                style: TextStyle(
                    fontSize: 12, color: Colors.grey.shade700, height: 1.35),
              ),
              if (arquivadas.isNotEmpty) ...[
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Mostrar tarefas arquivadas'),
                  subtitle: Text(
                    '${arquivadas.length} arquivada(s)',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                  value: _mostrarArquivadosKanban,
                  onChanged: (v) {
                    setState(() => _mostrarArquivadosKanban = v);
                  },
                ),
              ],
            ],
          ),
        );
        final board = horizontal
            ? LayoutBuilder(
                builder: (context, lc) {
                  final h = lc.maxHeight.isFinite
                      ? lc.maxHeight
                      : MediaQuery.sizeOf(context).height * 0.55;
                  final boardH = (h - 8).clamp(280.0, 900.0);
                  final n = children.length;
                  const spacing = 12.0;
                  const padH = 12.0;
                  final innerW =
                      (lc.maxWidth - padH * 2).clamp(0.0, double.infinity);
                  const minCol = 260.0;
                  final idealCol =
                      n > 0 ? (innerW - (n - 1) * spacing) / n : minCol;
                  final preencherLargura = idealCol >= minCol;
                  final colFixa = idealCol.clamp(260.0, 340.0);

                  Widget linhaColunas(List<Widget> cols) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < cols.length; i++) ...[
                          if (i > 0) const SizedBox(width: spacing),
                          if (preencherLargura)
                            Expanded(child: cols[i])
                          else
                            SizedBox(width: colFixa, child: cols[i]),
                        ],
                      ],
                    );
                  }

                  final cols = children;
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(padH, 0, padH, 12),
                    child: SizedBox(
                      height: boardH,
                      child: preencherLargura
                          ? linhaColunas(cols)
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                height: boardH,
                                child: linhaColunas(cols),
                              ),
                            ),
                    ),
                  );
                },
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  for (final w in children)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 16), child: w),
                ],
              );
        return ScrollConfiguration(
          behavior: _KanbanScrollBehavior(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              hint,
              Expanded(child: board),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _confirmarDestrutivo(
    String titulo,
    String mensagem,
  ) async {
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
            child: const Text('Tenho certeza'),
          ),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _acaoMenuEntregaKanban(
    String v,
    ProjectAreaTree at,
    ProjectDemandTree dt,
  ) async {
    final uid = widget.usuarioLogado?.id;
    if (uid == null || uid.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('É necessário estar logado.')),
        );
      }
      return;
    }
    final pid = widget.projetoId;
    try {
      switch (v) {
        case 'editar_entrega':
          await _editarEntregaKanban(at, dt);
          return;
        case 'arquivar_entrega':
          if (!await _confirmarDestrutivo(
            'Arquivar entrega?',
            'A entrega “${dt.demand.nome}” e suas tarefas sairão do fluxo ativo do Kanban. '
                'Você poderá desarquivar depois.',
          )) {
            return;
          }
          await _repo.arquivarDemanda(
              projectId: pid, actorId: uid, demandId: dt.demand.id);
          break;
        case 'desarquivar_entrega':
          await _repo.desarquivarDemanda(
              projectId: pid, actorId: uid, demandId: dt.demand.id);
          break;
        case 'excluir_entrega':
          if (!await _confirmarDestrutivo(
            'Excluir entrega?',
            'Esta ação remove a entrega “${dt.demand.nome}” e todas as tarefas vinculadas. Não é possível desfazer.',
          )) {
            return;
          }
          await _repo.excluirDemanda(
            projectId: pid,
            actorId: uid,
            demandId: dt.demand.id,
            nome: dt.demand.nome,
          );
          break;
        case 'arquivar_etapa':
          if (!await _confirmarDestrutivo(
            'Arquivar etapa?',
            'A etapa “${at.area.nome}” e o que estiver sob ela sairão do fluxo ativo.',
          )) {
            return;
          }
          await _repo.arquivarArea(
              projectId: pid, actorId: uid, areaId: at.area.id);
          break;
        case 'desarquivar_etapa':
          await _repo.desarquivarArea(
              projectId: pid, actorId: uid, areaId: at.area.id);
          break;
        case 'excluir_etapa':
          if (!await _confirmarDestrutivo(
            'Excluir etapa?',
            'Esta ação remove a etapa “${at.area.nome}”, entregas e tarefas vinculadas. Não é possível desfazer.',
          )) {
            return;
          }
          await _repo.excluirArea(
            projectId: pid,
            actorId: uid,
            areaId: at.area.id,
            nome: at.area.nome,
          );
          break;
        default:
          return;
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Plano atualizado.')),
        );
      }
    } catch (e) {
      await _snackErro(e);
    }
  }

  /// Cartões do Kanban agrupados por entrega (sem nível de etapa na UI).
  List<Widget> _kanbanGrupoPorEntrega(
    List<_TaskFlat> coluna,
    DateFormat df, {
    required bool podeEditar,
  }) {
    final tree = _tree;
    if (tree == null || coluna.isEmpty) {
      return coluna
          .map(
            (tf) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _kanbanTaskCard(tf, df, podeEditar: podeEditar),
            ),
          )
          .toList();
    }
    final ids = {for (final t in coluna) t.task.id};
    final out = <Widget>[];
    final idsColocados = <String>{};
    for (var ai = 0; ai < tree.areas.length; ai++) {
      final at = tree.areas[ai];
      for (var di = 0; di < at.demands.length; di++) {
        final dt = at.demands[di];
        final nestaColuna =
            dt.tasks.where((tk) => ids.contains(tk.id)).toList();
        if (nestaColuna.isEmpty) continue;
        for (final tk in nestaColuna) {
          idsColocados.add(tk.id);
        }
        final demandaArq = dt.demand.arquivadoAt != null;
        final etapaArq = at.area.arquivadoAt != null;
        out.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: true,
                tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: demandaOuTarefasComDependencia(dt)
                    ? Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(Icons.link,
                            size: 18, color: Colors.deepOrange.shade700),
                      )
                    : null,
                title: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '${dt.demand.nome} · Entrega ${ai + 1}.${di + 1}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (podeEditar)
                      PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        icon: Icon(Icons.more_horiz,
                            size: 20, color: Colors.grey.shade700),
                        onSelected: (v) =>
                            unawaited(_acaoMenuEntregaKanban(v, at, dt)),
                        itemBuilder: (ctx) => [
                          if (podeEditar)
                            const PopupMenuItem(
                              value: 'editar_entrega',
                              child: Text('Editar entrega…'),
                            ),
                          if (podeEditar) const PopupMenuDivider(),
                          if (!demandaArq)
                            const PopupMenuItem(
                              value: 'arquivar_entrega',
                              child: Text('Arquivar entrega'),
                            )
                          else
                            const PopupMenuItem(
                              value: 'desarquivar_entrega',
                              child: Text('Desarquivar entrega'),
                            ),
                          const PopupMenuItem(
                            value: 'excluir_entrega',
                            child: Text('Excluir entrega…'),
                          ),
                          const PopupMenuDivider(),
                          if (!etapaArq)
                            const PopupMenuItem(
                              value: 'arquivar_etapa',
                              child: Text('Arquivar etapa inteira'),
                            )
                          else
                            const PopupMenuItem(
                              value: 'desarquivar_etapa',
                              child: Text('Desarquivar etapa'),
                            ),
                          const PopupMenuItem(
                            value: 'excluir_etapa',
                            child: Text('Excluir etapa inteira…'),
                          ),
                        ],
                      ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${nestaColuna.length} nesta coluna',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                    if (demandaArq || etapaArq)
                      Text(
                        [
                          if (etapaArq) 'Etapa arquivada',
                          if (demandaArq) 'Entrega arquivada',
                        ].join(' · '),
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.brown.shade800,
                            fontWeight: FontWeight.w600),
                      ),
                    preRequisitoEntregaCompacto(
                        tree, dt.demand.dependsOnDemandId),
                    avisoDemandaIncluiTarefasComPreRequisito(dt, compact: true),
                  ],
                ),
                children: [
                  ...nestaColuna.map((tk) {
                    final tf = coluna.firstWhere((x) => x.task.id == tk.id);
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: _kanbanTaskCard(tf, df, podeEditar: podeEditar),
                    );
                  }),
                  ..._kanbanBlocoArquivadosNaEntrega(
                    at,
                    dt,
                    ai + 1,
                    di + 1,
                    df,
                    podeEditar: podeEditar,
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }
    final orfas =
        coluna.where((tf) => !idsColocados.contains(tf.task.id)).toList();
    for (final tf in orfas) {
      out.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _kanbanTaskCard(tf, df, podeEditar: podeEditar),
        ),
      );
    }
    if (out.isEmpty) {
      return coluna
          .map(
            (tf) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _kanbanTaskCard(tf, df, podeEditar: podeEditar),
            ),
          )
          .toList();
    }
    return out;
  }

  /// Linha expansível com tarefas arquivadas da entrega (dentro do grupo Kanban).
  List<Widget> _kanbanBlocoArquivadosNaEntrega(
    ProjectAreaTree at,
    ProjectDemandTree dt,
    int etapaOrdem1,
    int demandOrdem1,
    DateFormat df, {
    required bool podeEditar,
  }) {
    final arq = _taskFlatsTarefasArquivadasNaDemanda(
        at, dt, etapaOrdem1, demandOrdem1);
    if (arq.isEmpty) return [];
    final did = dt.demand.id;
    final exp = _kanbanEntregaArquivadosExpandido.contains(did);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
        child: InkWell(
          onTap: () => setState(() {
            if (exp) {
              _kanbanEntregaArquivadosExpandido.remove(did);
            } else {
              _kanbanEntregaArquivadosExpandido.add(did);
            }
          }),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              children: [
                Icon(
                  exp ? Icons.expand_less : Icons.archive_outlined,
                  size: 22,
                  color: Colors.brown.shade700,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tarefas arquivadas (${arq.length})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.brown.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      if (exp)
        for (final tf in arq)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: _kanbanTaskCard(tf, df, podeEditar: podeEditar),
          ),
    ];
  }

  /// Entregas ativas sem tarefas: visíveis em «A fazer» para não «sumirem» do quadro.
  List<Widget> _widgetsEntregasSemTarefasColunaAfazer({
    required bool podeEditar,
    required DateFormat df,
  }) {
    final tree = _tree;
    if (tree == null) return [];
    final out = <Widget>[];
    for (var ai = 0; ai < tree.areas.length; ai++) {
      final at = tree.areas[ai];
      if (at.area.arquivadoAt != null) continue;
      for (var di = 0; di < at.demands.length; di++) {
        final dt = at.demands[di];
        if (dt.demand.arquivadoAt != null) continue;
        if (dt.tasks.isNotEmpty) continue;
        out.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _kanbanCartaoEntregaSemTarefas(
              at,
              dt,
              ordemEtapa: ai + 1,
              ordemEntrega: di + 1,
              podeEditar: podeEditar,
              df: df,
            ),
          ),
        );
      }
    }
    return out;
  }

  Widget _kanbanCartaoEntregaSemTarefas(
    ProjectAreaTree at,
    ProjectDemandTree dt, {
    required int ordemEtapa,
    required int ordemEntrega,
    required bool podeEditar,
    required DateFormat df,
  }) {
    final nome = dt.demand.nome;
    return Material(
      color: Colors.blueGrey.shade50,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.blueGrey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.inventory_2_outlined,
                    size: 20, color: Colors.blueGrey.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$nome · Entrega $ordemEtapa.$ordemEntrega',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (podeEditar)
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.more_horiz,
                        size: 20, color: Colors.grey.shade700),
                    onSelected: (v) =>
                        unawaited(_acaoMenuEntregaKanban(v, at, dt)),
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'editar_entrega',
                        child: Text('Editar entrega…'),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'arquivar_entrega',
                        child: Text('Arquivar entrega'),
                      ),
                      const PopupMenuItem(
                        value: 'excluir_entrega',
                        child: Text('Excluir entrega…'),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'arquivar_etapa',
                        child: Text('Arquivar etapa inteira'),
                      ),
                      const PopupMenuItem(
                        value: 'excluir_etapa',
                        child: Text('Excluir etapa inteira…'),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Ainda não há tarefas nesta entrega. Ela aparece aqui até você incluir tarefas no plano.',
              style: TextStyle(
                  fontSize: 12, color: Colors.grey.shade700, height: 1.35),
            ),
            if (podeEditar) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => unawaited(
                      _abrirNovaTarefaParaDemanda(dt.demand)),
                  icon: const Icon(Icons.add_task, size: 18),
                  label: const Text('Nova tarefa'),
                ),
              ),
            ],
            ..._kanbanBlocoArquivadosNaEntrega(
              at,
              dt,
              ordemEtapa,
              ordemEntrega,
              df,
              podeEditar: podeEditar,
            ),
          ],
        ),
      ),
    );
  }

  bool _tarefaTem5w2h(TaskProjetoModel t) {
    final q = t.quanto;
    return (t.porQue != null && t.porQue!.trim().isNotEmpty) ||
        (t.onde != null && t.onde!.trim().isNotEmpty) ||
        (t.como != null && t.como!.trim().isNotEmpty) ||
        (q != null && q != 0);
  }

  Future<void> _adicionarChecklistItemUi(TaskProjetoModel task) async {
    final uid = widget.usuarioLogado?.id;
    if (uid == null || uid.isEmpty) return;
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
    if (ok != true) return;
    final titulo = ctrl.text.trim();
    if (titulo.isEmpty) return;
    final ativos =
        task.checklistItems.where((c) => c.arquivadoAt == null).length;
    try {
      await _repo.inserirChecklistItem(
        projectId: widget.projetoId,
        taskId: task.id,
        actorId: uid,
        titulo: titulo,
        ordem: ativos,
      );
      await _load();
    } catch (e) {
      await _snackErro(e);
    }
  }

  Future<void> _toggleChecklistItemUi(
      TaskProjetoModel task, TaskChecklistItemModel item, bool v) async {
    try {
      await _repo.atualizarChecklistItem(item.copyWith(concluido: v));
      await _load();
    } catch (e) {
      await _snackErro(e);
    }
  }

  Future<void> _menuChecklistItemUi(
      String v, TaskProjetoModel task, TaskChecklistItemModel item) async {
    final uid = widget.usuarioLogado?.id;
    if (uid == null || uid.isEmpty) return;
    try {
      switch (v) {
        case 'arq':
          if (!await _confirmarDestrutivo(
            'Arquivar item do checklist?',
            'O item “${item.titulo}” deixará de contar no progresso ativo.',
          )) {
            return;
          }
          await _repo.arquivarItemChecklist(
            projectId: widget.projetoId,
            actorId: uid,
            item: item,
          );
          break;
        case 'del':
          if (!await _confirmarDestrutivo(
            'Excluir item do checklist?',
            'Remover “${item.titulo}” permanentemente.',
          )) {
            return;
          }
          await _repo.excluirChecklistItem(
            projectId: widget.projetoId,
            actorId: uid,
            itemId: item.id,
            taskId: task.id,
            titulo: item.titulo,
          );
          break;
        default:
          return;
      }
      await _load();
    } catch (e) {
      await _snackErro(e);
    }
  }

  Future<void> _acaoMenuTarefaKanban(String v, _TaskFlat tf) async {
    final uid = widget.usuarioLogado?.id;
    if (uid == null || uid.isEmpty) return;
    final t = tf.task;
    final pid = widget.projetoId;
    try {
      switch (v) {
        case 'arquivar_tarefa':
          if (t.arquivadoAt != null) return;
          if (!await _confirmarDestrutivo(
            'Arquivar tarefa?',
            '“${t.titulo}” sairá das colunas ativas do Kanban.',
          )) {
            return;
          }
          await _repo.arquivarTarefa(
              projectId: pid, actorId: uid, taskId: t.id);
          break;
        case 'desarquivar_tarefa':
          if (t.arquivadoAt == null) return;
          await _repo.desarquivarTarefa(
              projectId: pid, actorId: uid, taskId: t.id);
          break;
        case 'excluir_tarefa':
          if (!await _confirmarDestrutivo(
            'Excluir tarefa?',
            'Remover “${t.titulo}” e seu checklist. Não é possível desfazer.',
          )) {
            return;
          }
          await _repo.excluirTarefa(
            projectId: pid,
            actorId: uid,
            taskId: t.id,
            titulo: t.titulo,
          );
          break;
        default:
          return;
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Plano atualizado.')),
        );
      }
    } catch (e) {
      await _snackErro(e);
    }
  }

  Widget _kanbanTaskCard(
    _TaskFlat tf,
    DateFormat df, {
    required bool podeEditar,
  }) {
    final card = _kanbanTaskCardBody(tf, df, podeEditar: podeEditar);
    if (!podeEditar || tf.foraDoFluxoAtivoKanban) return card;
    return Draggable<_KanbanDragPayload>(
      data: _KanbanDragPayload(tf),
      maxSimultaneousDrags: 1,
      feedback: Material(
        elevation: 12,
        borderRadius: BorderRadius.circular(10),
        color: Colors.white,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(Icons.drag_indicator,
                        size: 18, color: Colors.grey.shade700),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tf.task.titulo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  tf.codigoResumoKanban,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.38,
        child: IgnorePointer(child: card),
      ),
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: card,
      ),
    );
  }

  /// Corpo visual do cartão; o [Draggable] envolve tudo — toques rápidos no checkbox/menu competem com o reconhecedor de arraste.
  Widget _kanbanTaskCardBody(
    _TaskFlat tf,
    DateFormat df, {
    required bool podeEditar,
  }) {
    final t = tf.task;
    final feito = t.status == TaskStatusProjeto.concluida;
    final fluxoOk = !tf.foraDoFluxoAtivoKanban;
    final pct = (progressoUnitarioTarefa(t) * 100).round().clamp(0, 100);
    final aberto5 = _kanban5w2hAberto.contains(t.id);
    final itensCk =
        t.checklistItems.where((c) => c.arquivadoAt == null).toList();
    final itensCkArq =
        t.checklistItems.where((c) => c.arquivadoAt != null).toList();
    final nCkOk = itensCk.where((c) => c.concluido).length;

    return Material(
      color: tf.foraDoFluxoAtivoKanban
          ? Colors.brown.shade50
          : Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
            color: tf.foraDoFluxoAtivoKanban
                ? Colors.brown.shade200
                : Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (podeEditar && fluxoOk)
              Tooltip(
                message: 'Arrastar cartão',
                child: Padding(
                  padding: const EdgeInsets.only(left: 2, top: 6, right: 2),
                  child: Icon(Icons.drag_indicator,
                      size: 20, color: Colors.grey.shade600),
                ),
              )
            else
              const SizedBox(width: 6),
            SizedBox(
              width: 36,
              height: 40,
              child: Checkbox(
                value: feito,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (podeEditar && fluxoOk)
                    ? (v) {
                        if (v == true) {
                          _atualizarTarefaStatus(
                            t,
                            TaskStatusProjeto.concluida,
                            registrarMovimentacaoKanban: true,
                            contextoPlano: tf,
                          );
                        } else if (v == false) {
                          _atualizarTarefaStatus(
                            t,
                            TaskStatusProjeto.aberta,
                            registrarMovimentacaoKanban: true,
                            contextoPlano: tf,
                          );
                        }
                      }
                    : null,
              ),
            ),
            Expanded(
              child: InkWell(
                onTap: podeEditar ? () => _editarTarefaDialog(tf) : null,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _kanbanCodigoChip(
                              tf.codigoEntrega, const Color(0xFF1565C0)),
                          _kanbanCodigoChip(
                              tf.codigoTarefa, const Color(0xFF2E7D32)),
                          Tooltip(
                            message: '5W2H (expandir)',
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  if (aberto5) {
                                    _kanban5w2hAberto.remove(t.id);
                                  } else {
                                    _kanban5w2hAberto.add(t.id);
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4527A0)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(0xFF4527A0)
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: const Text(
                                  '5W2H',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF4527A0),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (tf.etapaArquivada || tf.demandaArquivada)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            [
                              if (tf.etapaArquivada) 'Etapa arquivada',
                              if (tf.demandaArquivada) 'Entrega arquivada',
                              if (t.arquivadoAt != null) 'Tarefa arquivada',
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.brown.shade900,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        t.titulo,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          decoration: feito ? TextDecoration.lineThrough : null,
                          color: feito ? Colors.grey.shade700 : null,
                        ),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (t.descricao != null &&
                          t.descricao!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          t.descricao!.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.3,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progressoUnitarioTarefa(t),
                          minHeight: 6,
                          backgroundColor: Colors.grey.shade200,
                          color: SesProjetosTheme.sidebarActive,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Progresso (status / tarefa): $pct%',
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade800,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          _prioBadge(t.titulo),
                          const Spacer(),
                          Text(
                            '${df.format(t.dataInicio)} → ${df.format(t.dataFim)}',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                      if (t.responsavelNome != null &&
                          t.responsavelNome!.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Resp.: ${t.responsavelNome}',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade800),
                          ),
                        ),
                      if (_tree != null)
                        preRequisitoEntregaCompacto(
                          _tree!,
                          t.dependsOnDemandId,
                          prefixo: 'Tarefa após',
                        ),
                      if (aberto5) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEDE7F6),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: const Color(0xFFD1C4E9)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '5W2H',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                  color: Colors.deepPurple.shade900,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _linha5w2h('Por quê?', t.porQue),
                              _linha5w2h('Onde?', t.onde),
                              _linha5w2h('Como?', t.como),
                              if (t.quanto != null)
                                _linha5w2h(
                                  'Quanto (R\$)?',
                                  t.quanto!.toStringAsFixed(2),
                                ),
                              if (!_tarefaTem5w2h(t))
                                Text(
                                  'Campos opcionais ainda não preenchidos (edite a tarefa).',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (itensCk.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Tooltip(
                          message: 'Expandir ou recolher itens do checklist',
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                if (_kanbanChecklistAberto.contains(t.id)) {
                                  _kanbanChecklistAberto.remove(t.id);
                                } else {
                                  _kanbanChecklistAberto.add(t.id);
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 6, horizontal: 2),
                              child: Row(
                                children: [
                                  Icon(
                                    _kanbanChecklistAberto.contains(t.id)
                                        ? Icons.expand_more
                                        : Icons.chevron_right,
                                    size: 22,
                                    color: Colors.grey.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      'Checklist · $nCkOk/${itensCk.length} concluído(s)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.grey.shade800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (_kanbanChecklistAberto.contains(t.id)) ...[
                          if (podeEditar && fluxoOk) ...[
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () =>
                                    unawaited(_adicionarChecklistItemUi(t)),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Item checklist'),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ),
                          ],
                          for (final it in itensCk)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 28,
                                    height: 32,
                                    child: Checkbox(
                                      value: it.concluido,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      onChanged: (podeEditar && fluxoOk)
                                          ? (v) {
                                              if (v == null) return;
                                              unawaited(_toggleChecklistItemUi(
                                                  t, it, v));
                                            }
                                          : null,
                                    ),
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        it.titulo,
                                        style: TextStyle(
                                          fontSize: 12,
                                          decoration: it.concluido
                                              ? TextDecoration.lineThrough
                                              : null,
                                          color: it.concluido
                                              ? Colors.grey.shade600
                                              : Colors.grey.shade900,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (podeEditar && fluxoOk)
                                    PopupMenuButton<String>(
                                      padding: EdgeInsets.zero,
                                      icon: Icon(Icons.more_vert,
                                          size: 18,
                                          color: Colors.grey.shade600),
                                      onSelected: (v) => unawaited(
                                          _menuChecklistItemUi(v, t, it)),
                                      itemBuilder: (ctx) => const [
                                        PopupMenuItem(
                                          value: 'arq',
                                          child: Text('Arquivar item'),
                                        ),
                                        PopupMenuItem(
                                          value: 'del',
                                          child: Text('Excluir item…'),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ] else if (podeEditar && fluxoOk) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () =>
                                unawaited(_adicionarChecklistItemUi(t)),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Item checklist'),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ),
                      ],
                      if (itensCkArq.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: () => setState(() {
                            if (_kanbanChecklistArquivadoExpandido
                                .contains(t.id)) {
                              _kanbanChecklistArquivadoExpandido.remove(t.id);
                            } else {
                              _kanbanChecklistArquivadoExpandido.add(t.id);
                            }
                          }),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 6, horizontal: 2),
                            child: Row(
                              children: [
                                Icon(
                                  _kanbanChecklistArquivadoExpandido
                                          .contains(t.id)
                                      ? Icons.expand_less
                                      : Icons.inventory_2_outlined,
                                  size: 22,
                                  color: Colors.brown.shade700,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Checklist arquivado (${itensCkArq.length})',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.brown.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_kanbanChecklistArquivadoExpandido.contains(t.id))
                          for (final it in itensCkArq)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                it.titulo,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.3,
                                  color: Colors.brown.shade800,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (podeEditar)
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.more_vert, size: 20),
                onSelected: (v) {
                  if (v == 'done') {
                    _atualizarTarefaStatus(
                      t,
                      TaskStatusProjeto.concluida,
                      registrarMovimentacaoKanban: fluxoOk,
                      contextoPlano: tf,
                    );
                  }
                  if (v == 'doing') {
                    _atualizarTarefaStatus(
                      t,
                      TaskStatusProjeto.emAndamento,
                      registrarMovimentacaoKanban: fluxoOk,
                      contextoPlano: tf,
                    );
                  }
                  if (v == 'review') {
                    _atualizarTarefaStatus(
                      t,
                      TaskStatusProjeto.revisao,
                      registrarMovimentacaoKanban: fluxoOk,
                      contextoPlano: tf,
                    );
                  }
                  if (v == 'todo') {
                    _atualizarTarefaStatus(
                      t,
                      TaskStatusProjeto.aberta,
                      registrarMovimentacaoKanban: fluxoOk,
                      contextoPlano: tf,
                    );
                  }
                  if (v == 'edit') _editarTarefaDialog(tf);
                  if (v == 'arquivar_tarefa' ||
                      v == 'desarquivar_tarefa' ||
                      v == 'excluir_tarefa') {
                    unawaited(_acaoMenuTarefaKanban(v, tf));
                  }
                },
                itemBuilder: (ctx) => [
                  if (fluxoOk) ...const [
                    PopupMenuItem(
                        value: 'done', child: Text('Marcar concluída')),
                    PopupMenuItem(
                        value: 'doing', child: Text('Em andamento')),
                    PopupMenuItem(
                        value: 'review', child: Text('Em revisão')),
                    PopupMenuItem(
                        value: 'todo', child: Text('Voltar a fazer')),
                    PopupMenuDivider(),
                  ],
                  const PopupMenuItem(value: 'edit', child: Text('Editar…')),
                  if (t.arquivadoAt == null)
                    const PopupMenuItem(
                      value: 'arquivar_tarefa',
                      child: Text('Arquivar tarefa…'),
                    )
                  else
                    const PopupMenuItem(
                      value: 'desarquivar_tarefa',
                      child: Text('Desarquivar tarefa'),
                    ),
                  const PopupMenuItem(
                    value: 'excluir_tarefa',
                    child: Text('Excluir tarefa…'),
                  ),
                ],
              )
            else
              const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }

  Widget _linha5w2h(String rotulo, String? valor) {
    final v = valor?.trim();
    if (v == null || v.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: RichText(
        text: TextSpan(
          style: TextStyle(fontSize: 11, color: Colors.grey.shade900),
          children: [
            TextSpan(
              text: '$rotulo ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: v),
          ],
        ),
      ),
    );
  }

  Widget _kanbanCodigoChip(String label, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget _kanbanCol(
    String title,
    List<_TaskFlat> tasks, {
    required TaskStatusProjeto colunaStatus,
    required bool internalScroll,
    required Color washBg,
    required Color washBorder,
    required bool podeEditar,
  }) {
    final df = DateFormat('dd MMM', 'pt_BR');
    final empty = Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          podeEditar
              ? 'Nenhuma tarefa nesta coluna.\nArraste uma tarefa até aqui.'
              : 'Nenhuma tarefa nesta coluna.',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: Colors.grey.shade600, fontSize: 13, height: 1.35),
        ),
      ),
    );
    final extrasAfazer = colunaStatus == TaskStatusProjeto.aberta
        ? _widgetsEntregasSemTarefasColunaAfazer(
            podeEditar: podeEditar, df: df)
        : <Widget>[];

    final grupos = tasks.isEmpty
        ? <Widget>[]
        : _kanbanGrupoPorEntrega(tasks, df, podeEditar: podeEditar);

    final children = [...grupos, ...extrasAfazer];

    final list = children.isEmpty
        ? empty
        : ListView(
            shrinkWrap: !internalScroll,
            physics:
                internalScroll ? null : const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: children,
          );

    final badgeCount = colunaStatus == TaskStatusProjeto.aberta
        ? tasks.length + extrasAfazer.length
        : tasks.length;

    return DragTarget<_KanbanDragPayload>(
      onWillAcceptWithDetails: (details) =>
          podeEditar &&
          !details.data.flat.foraDoFluxoAtivoKanban &&
          details.data.flat.task.status != colunaStatus,
      onAcceptWithDetails: (details) {
        if (!podeEditar) return;
        final tf = details.data.flat;
        if (tf.foraDoFluxoAtivoKanban) return;
        if (tf.task.status == colunaStatus) return;
        _atualizarTarefaStatus(
          tf.task,
          colunaStatus,
          registrarMovimentacaoKanban: true,
          contextoPlano: tf,
        );
      },
      builder: (context, candidate, rejected) {
        final hover = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: hover
                ? Color.lerp(washBg, SesProjetosTheme.sidebarActive, 0.08)!
                : washBg,
            borderRadius: BorderRadius.circular(12),
            border: Border(
              left: BorderSide(color: washBorder, width: 4),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: hover ? 0.1 : 0.05),
                blurRadius: hover ? 12 : 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                        child: Text(title,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 14))),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$badgeCount',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: SesProjetosTheme.sidebarBg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (internalScroll) Expanded(child: list) else list,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _kanbanColArquivados(
    List<_TaskFlat> tasks, {
    required bool internalScroll,
    required bool podeEditar,
  }) {
    final df = DateFormat('dd MMM', 'pt_BR');
    final empty = Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Nenhum item arquivado.',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: Colors.grey.shade600, fontSize: 13, height: 1.35),
        ),
      ),
    );
    final children = tasks.isEmpty
        ? <Widget>[]
        : _kanbanGrupoPorEntrega(tasks, df, podeEditar: podeEditar);
    final list = tasks.isEmpty
        ? empty
        : ListView(
            shrinkWrap: !internalScroll,
            physics:
                internalScroll ? null : const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: children,
          );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: Color.lerp(Colors.grey.shade100, Colors.brown.shade50, 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border(
          left: BorderSide(color: Colors.brown.shade300, width: 4),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Arquivados',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: Colors.brown.shade900,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${tasks.length}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: Colors.brown.shade800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (internalScroll) Expanded(child: list) else list,
          ],
        ),
      ),
    );
  }

  Widget _prioBadge(String title) {
    final p = title.hashCode.abs() % 3;
    final (label, color) = switch (p) {
      0 => ('Crítica', SesProjetosTheme.danger),
      1 => ('Alta', SesProjetosTheme.accentOrange),
      _ => ('Média', SesProjetosTheme.sidebarActive),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  (int, int) _probImpactoMatriz(ProjetoRiscoInicial r) {
    final p = r.probabilidade;
    final im = r.impacto;
    if (p != null && im != null) return (p, im);
    return (
      1 + r.descricao.hashCode.abs() % 5,
      1 + (r.descricao.hashCode ~/ 7).abs() % 5,
    );
  }

  List<int> _indicesRiscosNaCelula(
    List<ProjetoRiscoInicial> risks,
    int probabilidade,
    int impacto,
  ) {
    final out = <int>[];
    for (var i = 0; i < risks.length; i++) {
      final (p, im) = _probImpactoMatriz(risks[i]);
      if (p == probabilidade && im == impacto) out.add(i);
    }
    return out;
  }

  String _riscoStatusLabelPt(String canonico) {
    switch (canonico) {
      case 'em_tratamento':
        return 'Risco em tratamento';
      case 'resolvido':
        return 'Risco resolvido';
      default:
        return 'Risco não ocorreu';
    }
  }

  bool _riskIndiceVisivelNaLista(int i, List<ProjetoRiscoInicial> risks) {
    if (_riskFiltroProb == null || _riskFiltroImpacto == null) return true;
    final (p, im) = _probImpactoMatriz(risks[i]);
    return p == _riskFiltroProb && im == _riskFiltroImpacto;
  }

  Color _riscoStatusCor(String canonico) {
    switch (canonico) {
      case 'resolvido':
        return SesProjetosTheme.success;
      case 'em_tratamento':
        return const Color(0xFFE65100);
      default:
        return SesProjetosTheme.danger;
    }
  }

  Future<void> _persistirRiscos(
    ProjectModel proj,
    List<ProjetoRiscoInicial> riscos,
  ) async {
    try {
      final atualizado = proj.copyWith(riscosIniciais: riscos);
      await _repo.atualizarProjeto(atualizado);
      if (!mounted) return;
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Riscos atualizados.')),
        );
      }
    } catch (e) {
      if (mounted) await _snackErro(e);
    }
  }

  Future<void> _dialogRisco(ProjectModel proj, {int? index}) async {
    final existente =
        index != null && index >= 0 && index < proj.riscosIniciais.length
            ? proj.riscosIniciais[index]
            : null;
    final nome = TextEditingController(text: existente?.descricao ?? '');
    var prob = existente?.probabilidade ?? 3;
    var impacto = existente?.impacto ?? 3;
    var status = existente?.statusCanonico ?? 'aberto';

    int scoreAtual() => prob * impacto;

    Widget seletor1a5({
      required String titulo,
      required String descricao,
      required int valor,
      required ValueChanged<int> onPick,
      required String Function(int) legenda,
    }) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 4),
          Text(
            descricao,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(5, (i) {
              final n = i + 1;
              final sel = valor == n;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Material(
                    color: sel
                        ? SesProjetosTheme.sidebarBg
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: () => onPick(n),
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            '$n',
                            style: TextStyle(
                              color: sel ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 4),
          Text(
            legenda(valor),
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
          ),
        ],
      );
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          return AlertDialog(
            title: Text(index == null ? 'Novo risco' : 'Editar risco'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nome,
                      decoration: const InputDecoration(
                        labelText: 'Nome do risco',
                        hintText: 'Ex.: Atraso no desenvolvimento do app',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 16),
                    seletor1a5(
                      titulo: 'Probabilidade (1–5)',
                      descricao:
                          'Qual a probabilidade do risco acontecer?',
                      valor: prob,
                      onPick: (n) => setS(() => prob = n),
                      legenda: ProjetoRiscoInicial.legendaProbabilidade,
                    ),
                    const SizedBox(height: 16),
                    seletor1a5(
                      titulo: 'Impacto (1–5)',
                      descricao: 'Qual o impacto caso ocorra?',
                      valor: impacto,
                      onPick: (n) => setS(() => impacto = n),
                      legenda: ProjetoRiscoInicial.legendaImpacto,
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Score (automático)',
                        border: OutlineInputBorder(),
                        helperText: 'Probabilidade × impacto',
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${scoreAtual()}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: _riskColor(scoreAtual())
                                  .withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _riskFaixaLabel(scoreAtual()),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Status',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Situação atual do risco no projeto.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                        LayoutBuilder(
                          builder: (ctx, bc) {
                            final narrow = bc.maxWidth < 380;
                            Widget btn(String value, String label) {
                              final sel = status == value;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: narrow ? 2 : 4,
                                  ),
                                  child: Material(
                                    color: sel
                                        ? SesProjetosTheme.sidebarBg
                                        : Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(10),
                                    child: InkWell(
                                      onTap: () =>
                                          setS(() => status = value),
                                      borderRadius: BorderRadius.circular(10),
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: narrow ? 10 : 12,
                                          horizontal: 6,
                                        ),
                                        child: Text(
                                          label,
                                          textAlign: TextAlign.center,
                                          maxLines: 3,
                                          style: TextStyle(
                                            fontSize: narrow ? 10.5 : 11.5,
                                            fontWeight: FontWeight.w700,
                                            height: 1.2,
                                            color: sel
                                                ? Colors.white
                                                : Colors.black87,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                btn('aberto', 'Risco não ocorreu'),
                                btn('em_tratamento', 'Risco em tratamento'),
                                btn('resolvido', 'Risco resolvido'),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  if (nome.text.trim().isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                          content: Text('Informe o nome do risco.')),
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Salvar'),
              ),
            ],
          );
        },
      ),
    );

    final descricaoFinal = nome.text.trim();
    nome.dispose();
    if (ok != true || !mounted) return;

    final list = List<ProjetoRiscoInicial>.from(proj.riscosIniciais);
    final novo = ProjetoRiscoInicial(
      descricao: descricaoFinal,
      tipo: existente?.tipo,
      probabilidade: prob,
      impacto: impacto,
      status: status,
    );
    if (index != null && index >= 0 && index < list.length) {
      list[index] = novo;
    } else {
      list.add(novo);
    }
    await _persistirRiscos(proj, list);
  }

  Future<void> _confirmarExcluirRisco(ProjectModel proj, int index) async {
    final list = proj.riscosIniciais;
    if (index < 0 || index >= list.length) return;
    final nome = list[index].descricao.trim().isEmpty
        ? 'Risco ${index + 1}'
        : list[index].descricao.trim();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir risco'),
        content: Text('Remover “$nome” deste projeto?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SesProjetosTheme.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final nova = List<ProjetoRiscoInicial>.from(list)..removeAt(index);
    setState(() => _riskSelected = null);
    await _persistirRiscos(proj, nova);
  }

  String _riskFaixaLabel(int score) {
    if (score <= 4) return 'Baixo';
    if (score <= 9) return 'Moderado';
    if (score <= 16) return 'Alto';
    return 'Crítico';
  }

  Widget _tabRiscos(ProjectModel proj) {
    final bloqueado = proj.status == StatusProjetoPublico.encerrado ||
        proj.status == StatusProjetoPublico.cancelado;
    final risks = proj.riscosIniciais;

    if (risks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.shield_outlined,
                  size: 52, color: Colors.grey.shade400),
              const SizedBox(height: 14),
              Text(
                'Nenhum risco cadastrado',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade800,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Defina probabilidade e impacto; o score e as cores da matriz são calculados automaticamente.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 14, height: 1.35),
              ),
              if (!bloqueado) ...[
                const SizedBox(height: 22),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: SesProjetosTheme.sidebarBg,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 14),
                  ),
                  onPressed: () => _dialogRisco(proj),
                  icon: const Icon(Icons.add_moderator_outlined),
                  label: const Text('Cadastrar risco'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        final sideBySide = w >= 840 && h >= 400;
        final matrix = _riskMatrix(risks);
        final list = _riskList(proj, risks, bloqueado);
        final gap = sideBySide ? 16.0 : 20.0;
        final bottomFab =
            MediaQuery.paddingOf(context).bottom + 88;

        Widget scrollPainel(Widget child, {EdgeInsetsGeometry? pad}) {
          return Scrollbar(
            thumbVisibility: false,
            child: SingleChildScrollView(
              padding: pad,
              physics: const AlwaysScrollableScrollPhysics(),
              child: Align(
                alignment: Alignment.topCenter,
                child: child,
              ),
            ),
          );
        }

        if (sideBySide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 3,
                  child: scrollPainel(
                    matrix,
                    pad: EdgeInsets.only(right: 8, bottom: bottomFab),
                  ),
                ),
                SizedBox(width: gap),
                Expanded(
                  flex: 2,
                  child: scrollPainel(
                    list,
                    pad: EdgeInsets.only(left: 4, bottom: bottomFab),
                  ),
                ),
              ],
            ),
          );
        }
        return Scrollbar(
          thumbVisibility: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 12, 16, bottomFab),
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                matrix,
                SizedBox(height: gap),
                list,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _riskMatrix(List<ProjetoRiscoInicial> risks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Matriz de riscos 5×5',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Probabilidade aumenta de baixo para cima; impacto da esquerda para a direita. A cor de cada célula segue o score (P×I).',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.3),
        ),
        const SizedBox(height: 10),
        _riskLegend(),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final maxW = constraints.maxWidth;
            if (maxW <= 0) return const SizedBox.shrink();
            final side = maxW.clamp(200.0, 480.0);
            return SizedBox(
              width: side,
              height: side,
              child: Column(
                children: List.generate(5, (gridRow) {
                  final probabilidade = 5 - gridRow;
                  return Expanded(
                    child: Row(
                      children: List.generate(5, (gridCol) {
                        final impacto = gridCol + 1;
                        return Expanded(
                          child: _riskMatrixCell(
                            probabilidade: probabilidade,
                            impacto: impacto,
                            risks: risks,
                          ),
                        );
                      }),
                    ),
                  );
                }),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          'Eixo horizontal: impacto 1 → 5 · Eixo vertical: probabilidade 1 (base) → 5 (topo). '
          'Toque numa célula para mostrar só os riscos daquela combinação; toque de novo para limpar.',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600, height: 1.35),
        ),
      ],
    );
  }

  Widget _riskMatrixCell({
    required int probabilidade,
    required int impacto,
    required List<ProjetoRiscoInicial> risks,
  }) {
    final score = probabilidade * impacto;
    final color = _riskColor(score);
    final indices = _indicesRiscosNaCelula(risks, probabilidade, impacto);
    final escuro = score > 12;
    final filtroCelulaAtivo =
        _riskFiltroProb != null && _riskFiltroImpacto != null;
    final celulaDoFiltro = filtroCelulaAtivo &&
        probabilidade == _riskFiltroProb &&
        impacto == _riskFiltroImpacto;
    final badgeDestaque = celulaDoFiltro ||
        (!filtroCelulaAtivo &&
            _riskSelected != null &&
            indices.contains(_riskSelected!));

    return Opacity(
      opacity: filtroCelulaAtivo && !celulaDoFiltro ? 0.42 : 1,
      child: Padding(
        padding: const EdgeInsets.all(1.5),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: celulaDoFiltro
                  ? SesProjetosTheme.sidebarBg
                  : Colors.transparent,
              width: celulaDoFiltro ? 2.5 : 0,
            ),
          ),
          child: Material(
            color: color,
            borderRadius: BorderRadius.circular(4),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                setState(() {
                  if (celulaDoFiltro) {
                    _riskFiltroProb = null;
                    _riskFiltroImpacto = null;
                    _riskSelected = null;
                  } else {
                    _riskFiltroProb = probabilidade;
                    _riskFiltroImpacto = impacto;
                    _riskSelected =
                        indices.isNotEmpty ? indices.first : null;
                  }
                });
              },
              child: Stack(
                clipBehavior: Clip.hardEdge,
                fit: StackFit.expand,
                children: [
                  Center(
                    child: Text(
                      '$score',
                      style: TextStyle(
                        fontSize: 11,
                        color: escuro ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (indices.isNotEmpty)
                    Positioned(
                      right: 3,
                      top: 3,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeDestaque
                              ? Colors.white
                              : Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.9),
                            width: badgeDestaque ? 2 : 0,
                          ),
                        ),
                        child: Text(
                          indices.length > 1
                              ? '${indices.length}'
                              : '${indices.first + 1}',
                          style: TextStyle(
                            color: badgeDestaque
                                ? SesProjetosTheme.danger
                                : Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _riskColor(int score) {
    if (score <= 4) return const Color(0xFF81C784);
    if (score <= 9) return const Color(0xFFFFEE58);
    if (score <= 16) return const Color(0xFFFFB74D);
    return const Color(0xFFE57373);
  }

  Widget _riskLegend() {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        _leg('Baixo 1–4', _riskColor(2)),
        _leg('Moderado 5–9', _riskColor(6)),
        _leg('Alto 10–16', _riskColor(12)),
        _leg('Crítico 17–25', _riskColor(20)),
      ],
    );
  }

  Widget _leg(String t, Color c) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.black12),
          ),
        ),
        const SizedBox(width: 6),
        Text(t, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _riskList(
    ProjectModel proj,
    List<ProjetoRiscoInicial> risks,
    bool bloqueado,
  ) {
    final indicesVisiveis = [
      for (var i = 0; i < risks.length; i++)
        if (_riskIndiceVisivelNaLista(i, risks)) i,
    ];
    final filtroCelula =
        _riskFiltroProb != null && _riskFiltroImpacto != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Lista de riscos',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (filtroCelula)
              TextButton.icon(
                onPressed: () => setState(() {
                  _riskFiltroProb = null;
                  _riskFiltroImpacto = null;
                  _riskSelected = null;
                }),
                icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                label: const Text('Mostrar todos'),
              ),
            if (!bloqueado)
              TextButton.icon(
                onPressed: () => _dialogRisco(proj),
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Novo'),
              ),
          ],
        ),
        if (filtroCelula) ...[
          const SizedBox(height: 6),
          Text(
            'Filtrando por P=$_riskFiltroProb × I=$_riskFiltroImpacto '
            '(score ${_riskFiltroProb! * _riskFiltroImpacto!}).',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
        ],
        const SizedBox(height: 10),
        if (indicesVisiveis.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                filtroCelula
                    ? 'Nenhum risco nesta célula. Toque na célula na matriz ou em “Mostrar todos”.'
                    : 'Nenhum risco.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
              ),
            ),
          )
        else
          ...indicesVisiveis.map((i) {
          final r = risks[i];
          final (p, im) = _probImpactoMatriz(r);
          final sc = p * im;
          final st = r.statusCanonico;
          final stLabel = _riscoStatusLabelPt(st);
          final stColor = _riscoStatusCor(st);
          final band = _riskColor(sc);
          final sel = _riskSelected == i;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: Colors.white,
              elevation: sel ? 3 : 1,
              shadowColor: Colors.black26,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => setState(() {
                  _riskFiltroProb = p;
                  _riskFiltroImpacto = im;
                  _riskSelected = i;
                }),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border(
                      left: BorderSide(color: band, width: 5),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: SesProjetosTheme.sidebarBg
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Risco ${i + 1}',
                                      style: const TextStyle(
                                        color: SesProjetosTheme.sidebarBg,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: stColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      stLabel,
                                      style: TextStyle(
                                        color: stColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (!bloqueado)
                                    PopupMenuButton<String>(
                                      tooltip: 'Opções',
                                      icon: Icon(Icons.more_vert,
                                          color: Colors.grey.shade600),
                                      onSelected: (v) {
                                        if (v == 'edit') {
                                          _dialogRisco(proj, index: i);
                                        } else if (v == 'del') {
                                          _confirmarExcluirRisco(proj, i);
                                        }
                                      },
                                      itemBuilder: (ctx) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: ListTile(
                                            dense: true,
                                            contentPadding: EdgeInsets.zero,
                                            leading: Icon(Icons.edit_outlined,
                                                size: 22),
                                            title: Text('Editar'),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'del',
                                          child: ListTile(
                                            dense: true,
                                            contentPadding: EdgeInsets.zero,
                                            leading: Icon(
                                              Icons.delete_outline,
                                              size: 22,
                                              color: Colors.red,
                                            ),
                                            title: Text('Excluir',
                                                style: TextStyle(
                                                    color: Colors.red)),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                r.descricao.isEmpty ? '(Sem nome)' : r.descricao,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'P: chance de ocorrer · I: impacto se ocorrer',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _riskMetricChip('P', '$p',
                                      ProjetoRiscoInicial.legendaProbabilidade(p)),
                                  _riskMetricChip('I', '$im',
                                      ProjetoRiscoInicial.legendaImpacto(im)),
                                  _riskMetricChip(
                                    'Score',
                                    '$sc',
                                    _riskFaixaLabel(sc),
                                    emphasize: true,
                                    bandColor: band,
                                  ),
                                ],
                              ),
                            ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Color _riskMetricTituloEmFaixa(Color band) {
    return band.computeLuminance() > 0.72 ? Colors.black87 : Colors.white;
  }

  Widget _riskMetricChip(
    String prefix,
    String value,
    String subtitle, {
    bool emphasize = false,
    Color? bandColor,
  }) {
    final band = bandColor;
    final fgTitulo = emphasize && band != null
        ? _riskMetricTituloEmFaixa(band)
        : Colors.black87;
    final fgSub = emphasize && band != null
        ? fgTitulo.withValues(alpha: 0.92)
        : Colors.grey.shade700;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: emphasize && band != null
            ? band.withValues(alpha: 0.38)
            : emphasize
                ? SesProjetosTheme.sidebarBg.withValues(alpha: 0.08)
                : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: emphasize && band != null
              ? band.withValues(alpha: 0.95)
              : emphasize
                  ? SesProjetosTheme.sidebarBg.withValues(alpha: 0.25)
                  : Colors.grey.shade300,
          width: emphasize && band != null ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$prefix: $value',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: fgTitulo,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(fontSize: 11, color: fgSub),
          ),
        ],
      ),
    );
  }

  Widget _tabKpis(int progFisico) {
    const metaFis = 70.0;
    const metaFin = 65.0;
    const metaPrazo = 75.0;
    const metaQ = 90.0;
    final fin = (progFisico * 0.99).clamp(0, 100).toDouble();
    final prazo = (progFisico * 1.07).clamp(0, 100).toDouble();
    const qual = 94.0;

    final data = [
      _KpiData(
        'Execução física',
        progFisico.toDouble(),
        metaFis,
        progFisico >= metaFis,
        significado:
            'Quanto do escopo já virou entrega concluída: tarefas em “Concluído” '
            'sobre o total do plano (mesma lógica do Kanban e da visão geral).',
        ideal:
            'O ideal é acompanhar ou superar a curva esperada no tempo: valor próximo '
            'ou acima da meta quando o prazo macro já avançou — evita atraso acumulado '
            'de entregas.',
      ),
      _KpiData(
        'Execução financeira',
        fin,
        metaFin,
        fin >= metaFin,
        significado:
            'Relaciona uso do orçamento ao avanço físico e ao tempo (ideia de curva S). '
            'Nesta tela os números são ilustrativos até integrar medições e notas reais.',
        ideal:
            'Desejável que gastos evoluam alinhados ao físico: nem estouro prematuro '
            'nem grande sobra sem justificativa (pode indicar atraso de contratação ou de obra).',
      ),
      _KpiData(
        'Prazo cumprido',
        prazo,
        metaPrazo,
        prazo >= metaPrazo,
        significado:
            'Sintetiza se marcos e prazos do cronograma macro estão sendo honrados '
            '(indicador agregado; aqui em modo demonstração).',
        ideal:
            'Manter percentual alto: marcos no prazo. Abaixo da meta convida a replanejar, '
            'reforçar equipe ou escopo, ou rever dependências críticas.',
      ),
      _KpiData(
        'Qualidade (QA)',
        qual,
        metaQ,
        qual >= metaQ,
        significado:
            'Reflete conformidade com requisitos, revisões aceitas e baixo retrabalho '
            'crítico nos entregáveis (valor simulado neste protótipo).',
        ideal:
            'Igual ou acima da meta, com tendência de melhoria: qualidade estável evita '
            'custo oculto e retrabalho no fim do projeto.',
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _workspaceSectionTitle(
              Icons.insights_outlined, 'Indicadores de desempenho'),
          const SizedBox(height: 8),
          Material(
            color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          size: 20, color: SesProjetosTheme.sidebarBg),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Como ler os quadros',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: Colors.grey.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Cada cartão mostra um valor atual (%) e uma meta de referência definida '
                    'para a governança do portfólio. A barra verde indica que o indicador '
                    'atingiu ou passou a meta; laranja indica gap em relação ao esperado.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.45,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'A “meta” não é teto máximo: é o mínimo desejável neste recorte para '
                    'considerar o projeto saudável naquele eixo (físico, financeiro, prazo ou qualidade). '
                    'Execução física aqui repete o % de tarefas concluídas do plano; os demais '
                    'indicadores usam valores de exemplo até ligação com dados financeiros e de campo.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final n = c.maxWidth > 1000 ? 4 : (c.maxWidth > 600 ? 2 : 1);
              const gap = 12.0;
              final w = n <= 1
                  ? c.maxWidth
                  : ((c.maxWidth - gap * (n - 1)) / n).clamp(120.0, double.infinity);
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final d in data)
                    SizedBox(
                      width: w,
                      child: _kpiCard(d),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(_KpiData d) {
    final ratio = (d.valor / d.meta).clamp(0.0, 1.5);
    final ok = d.valor >= d.meta;
    final tooltipMsg =
        '${d.significado}\n\nIdeal: ${d.ideal}';
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Tooltip(
                    message: tooltipMsg,
                    waitDuration: const Duration(milliseconds: 400),
                    child: Text(
                      d.nome,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                Icon(
                  d.trendUp ? Icons.trending_up : Icons.trending_down,
                  color: d.trendUp
                      ? SesProjetosTheme.success
                      : SesProjetosTheme.danger,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              d.significado,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.35,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Ideal: ${d.ideal}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                height: 1.35,
                color: SesProjetosTheme.success.withValues(alpha: 0.95),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: d.valor),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) {
                return Text(
                  '${v.toStringAsFixed(1)}%',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                );
              },
            ),
            Text(
              'Meta mínima desejável: ${d.meta.toStringAsFixed(0)}%',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 8),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: ratio.clamp(0, 1)),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 8,
                    backgroundColor: Colors.grey.shade300,
                    color: ok
                        ? SesProjetosTheme.success
                        : SesProjetosTheme.accentOrange,
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            Text(
              '${((d.valor / d.meta) * 100).round()}% em relação à meta',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabMae() {
    final list =
        _tasksFlat.where((e) => !e.foraDoFluxoAtivoKanban).toList();
    final alta = list
        .where((e) => e.task.status != TaskStatusProjeto.concluida)
        .take(2)
        .toList();
    final medio = list
        .where((e) => e.task.status == TaskStatusProjeto.aberta)
        .take(2)
        .toList();
    final bom = list
        .where((e) => e.task.status == TaskStatusProjeto.concluida)
        .take(2)
        .toList();

    Widget col(String t, Color bg, List<_TaskFlat> items) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: bg.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t, style: TextStyle(fontWeight: FontWeight.w800, color: bg)),
            const SizedBox(height: 8),
            ...items.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• ${e.task.titulo}',
                    style: const TextStyle(fontSize: 13)),
              ),
            ),
            if (items.isEmpty)
              Text('—', style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _workspaceSectionTitle(Icons.track_changes, 'Monitor MAE — foco'),
          const SizedBox(height: 4),
          Text(
            'Onde concentrar esforços neste projeto agora?',
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final row = c.maxWidth > 800;
              final blocks = [
                col('Alta prioridade', SesProjetosTheme.danger, alta),
                col('Médio prazo', SesProjetosTheme.accentOrange, medio),
                col('Em bom andamento', SesProjetosTheme.success, bom),
              ];
              if (row) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: blocks[i]),
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    blocks[i],
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade200),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline, color: Colors.amber.shade900),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Recomendação MAE: projeto em acompanhamento. Mantenha o ritmo e monitore riscos abertos; '
                    'atualize o progresso semanalmente.',
                    style: TextStyle(color: Colors.grey.shade900, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _rotuloAuditoriaPlano(String acao) {
    switch (acao) {
      case 'arquivar_etapa':
        return 'Etapa arquivada';
      case 'desarquivar_etapa':
        return 'Etapa desarquivada';
      case 'excluir_etapa':
        return 'Etapa excluída';
      case 'arquivar_entrega':
        return 'Entrega arquivada';
      case 'desarquivar_entrega':
        return 'Entrega desarquivada';
      case 'excluir_entrega':
        return 'Entrega excluída';
      case 'arquivar_tarefa':
        return 'Tarefa arquivada';
      case 'desarquivar_tarefa':
        return 'Tarefa desarquivada';
      case 'excluir_tarefa':
        return 'Tarefa excluída';
      case 'criar_checklist_item':
        return 'Checklist · item criado';
      case 'excluir_checklist_item':
        return 'Checklist · item excluído';
      case 'arquivar_checklist_item':
        return 'Checklist · item arquivado';
      case 'desarquivar_checklist_item':
        return 'Checklist · item desarquivado';
      default:
        return 'Plano · $acao';
    }
  }

  String _nomeEtapaNoPlanoPorId(String areaId) {
    final tree = _tree;
    if (tree == null) return '';
    for (final a in tree.areas) {
      if (a.area.id == areaId) return a.area.nome;
    }
    return '';
  }

  String _nomeEntregaNoPlanoPorId(String demandId) {
    final tree = _tree;
    if (tree == null) return '';
    for (final a in tree.areas) {
      for (final d in a.demands) {
        if (d.demand.id == demandId) return d.demand.nome;
      }
    }
    return '';
  }

  Widget _tabHistorico() {
    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final dfHora = DateFormat('HH:mm', 'pt_BR');
    String tituloTarefaNoPlano(String taskId) {
      final tree = _tree;
      if (tree == null) return taskId;
      for (final a in tree.areas) {
        for (final d in a.demands) {
          for (final t in d.tasks) {
            if (t.id == taskId) return t.titulo;
          }
        }
      }
      return taskId;
    }

    String rotuloTarefa(String? taskId) {
      if (taskId == null || taskId.isEmpty) {
        return 'tarefa não identificada';
      }
      final t = tituloTarefaNoPlano(taskId);
      if (t == taskId) return 'tarefa removida ou fora do plano atual';
      return t;
    }

    /// Texto principal do cartão (sem UUIDs): o que a pessoa escreveu + nomes do plano.
    String textoAuditoriaLegivel(ProjectPlanoAuditEntryModel a) {
      final det = a.detalhe;
      String? dStr(String k) {
        final v = det?[k];
        if (v == null) return null;
        final s = v.toString().trim();
        return s.isEmpty ? null : s;
      }

      switch (a.acao) {
        case 'criar_checklist_item':
          final item = dStr('titulo') ?? 'item';
          return '“$item” adicionado à tarefa “${rotuloTarefa(dStr('task_id'))}”.';
        case 'excluir_checklist_item':
          final item = dStr('titulo') ?? 'item';
          return '“$item” removido da tarefa “${rotuloTarefa(dStr('task_id'))}”.';
        case 'arquivar_checklist_item':
          return 'Item de checklist arquivado na tarefa “${rotuloTarefa(dStr('task_id'))}”.';
        case 'desarquivar_checklist_item':
          return 'Item de checklist desarquivado na tarefa “${rotuloTarefa(dStr('task_id'))}”.';
        case 'arquivar_etapa':
          final n = _nomeEtapaNoPlanoPorId(a.entidadeId);
          return n.isEmpty ? 'Etapa arquivada.' : 'Etapa “$n” arquivada.';
        case 'desarquivar_etapa':
          final n = _nomeEtapaNoPlanoPorId(a.entidadeId);
          return n.isEmpty ? 'Etapa desarquivada.' : 'Etapa “$n” desarquivada.';
        case 'excluir_etapa':
          final n = dStr('nome') ?? _nomeEtapaNoPlanoPorId(a.entidadeId);
          return n.isEmpty ? 'Etapa excluída do plano.' : 'Etapa “$n” excluída.';
        case 'arquivar_entrega':
          final n = _nomeEntregaNoPlanoPorId(a.entidadeId);
          return n.isEmpty ? 'Entrega arquivada.' : 'Entrega “$n” arquivada.';
        case 'desarquivar_entrega':
          final n = _nomeEntregaNoPlanoPorId(a.entidadeId);
          return n.isEmpty ? 'Entrega desarquivada.' : 'Entrega “$n” desarquivada.';
        case 'excluir_entrega':
          final n = dStr('nome') ?? _nomeEntregaNoPlanoPorId(a.entidadeId);
          return n.isEmpty ? 'Entrega excluída do plano.' : 'Entrega “$n” excluída.';
        case 'arquivar_tarefa':
          final n = tituloTarefaNoPlano(a.entidadeId);
          return n == a.entidadeId
              ? 'Tarefa arquivada.'
              : 'Tarefa “$n” arquivada.';
        case 'desarquivar_tarefa':
          final n = tituloTarefaNoPlano(a.entidadeId);
          return n == a.entidadeId
              ? 'Tarefa desarquivada.'
              : 'Tarefa “$n” desarquivada.';
        case 'excluir_tarefa':
          final n = dStr('titulo') ?? tituloTarefaNoPlano(a.entidadeId);
          return n == a.entidadeId
              ? 'Tarefa excluída do plano.'
              : 'Tarefa “$n” excluída.';
        default:
          final partes = <String>[];
          final tit = dStr('titulo');
          final nom = dStr('nome');
          if (tit != null) partes.add('“$tit”');
          if (nom != null) partes.add('“$nom”');
          final tid = dStr('task_id');
          if (tid != null) partes.add('tarefa “${rotuloTarefa(tid)}”');
          if (partes.isNotEmpty) return partes.join(' · ');
          return _rotuloAuditoriaPlano(a.acao);
      }
    }

    final kanbanHists = _movKanbanServidor.map((k) {
      final obs = k.observacao?.trim();
      final obsLinha = (obs != null && obs.isNotEmpty)
          ? '\nObs.: $obs'
          : '';
      final nome = tituloTarefaNoPlano(k.taskId);
      return _HistEntry(
        tipo: _HistTipo.kanban,
        titulo: 'Kanban · movimentação de tarefa',
        texto: '“$nome”: ${_statusLabel(k.statusDe)} → ${_statusLabel(k.statusPara)}.$obsLinha',
        autor: k.usuarioNome,
        quando: k.createdAt,
      );
    }).toList();
    final auditHists = _auditServidor.map((a) {
      return _HistEntry(
        tipo: _HistTipo.auditoria,
        titulo: _rotuloAuditoriaPlano(a.acao),
        texto: textoAuditoriaLegivel(a),
        autor: a.actorNome,
        quando: a.createdAt,
      );
    }).toList();
    final entries = [...kanbanHists, ...auditHists];
    entries.sort((a, b) => b.quando.compareTo(a.quando));
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: entries.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _workspaceSectionTitle(Icons.history, 'Linha do tempo'),
                const SizedBox(height: 6),
                Text(
                  entries.isEmpty
                      ? 'Nenhum evento registrado ainda. '
                          'Movimentações no Kanban e ações no plano (arquivar, excluir, checklist) '
                          'aparecem aqui após serem salvas no servidor.'
                      : 'Eventos persistidos: movimentações do Kanban (quem, quando, colunas, observação) '
                          'e auditoria do plano.',
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade600, height: 1.35),
                ),
              ],
            ),
          );
        }
        final e = entries[i - 1];
        final idx = i - 1;
        final dot = switch (e.tipo) {
          _HistTipo.kanban => Colors.teal.shade400,
          _HistTipo.auditoria => Colors.deepPurple.shade300,
        };
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: Colors.white,
            elevation: 1,
            shadowColor: Colors.black26,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: idx == 0 ? SesProjetosTheme.sidebarBg : dot,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (idx < entries.length - 1)
                        Container(
                            width: 2, height: 40, color: Colors.grey.shade300),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.titulo,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(e.texto,
                            style: TextStyle(
                                color: Colors.grey.shade800, height: 1.35)),
                        const SizedBox(height: 6),
                        Text(
                          '${e.autor} · ${df.format(e.quando)} · ${dfHora.format(e.quando)}',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _inserirTrechoComentario(String trecho) {
    final c = _comentarioCtrl;
    final t = c.text;
    final sel = c.selection;
    final start = sel.isValid ? sel.start.clamp(0, t.length) : t.length;
    final end = sel.isValid ? sel.end.clamp(0, t.length) : t.length;
    final lo = start <= end ? start : end;
    final hi = start <= end ? end : start;

    var before = t.substring(0, lo);
    final after = t.substring(hi);
    final sep = _kSepDepoisCitacaoComentario;

    if (before.endsWith(sep)) {
      before = before.substring(0, before.length - sep.length);
    }

    final bTrim = before.trimRight();
    final kind = _kindTrechoComentarioInserido(trecho);

    if (kind != null &&
        (bTrim.isEmpty || _textoTerminaComTokenCitacaoComentario(bTrim))) {
      final newBefore = bTrim;
      final insert = bTrim.isEmpty
          ? '$trecho$sep'
          : () {
              final prev = _ultimoTokenCitacaoNoFim(bTrim);
              if (prev == null) return '$trecho$sep';
              final pk = _kindTrechoComentarioInserido(prev);
              final joiner = pk == kind ? ' - ' : ' | ';
              return '$joiner$trecho$sep';
            }();
      final newText = newBefore + insert + after;
      c.value = TextEditingValue(
        text: newText,
        selection:
            TextSelection.collapsed(offset: newBefore.length + insert.length),
      );
    } else {
      final ins = trecho.endsWith(' ') ? trecho : '$trecho ';
      c.value = TextEditingValue(
        text: t.replaceRange(lo, hi, ins),
        selection: TextSelection.collapsed(offset: lo + ins.length),
      );
    }
    _comentarioFocus.requestFocus();
  }

  Future<void> _abrirCitacoesPlano() async {
    final tree = _tree;
    if (tree == null || tree.areas.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Carregue o plano do projeto ou cadastre etapas no TAP.')),
      );
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: DefaultTabController(
              length: 3,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Citar etapa, entrega ou tarefa',
                    style: Theme.of(ctx)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'O trecho será inserido no comentário com destaque ao enviar.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const TabBar(
                    labelColor: SesProjetosTheme.sidebarBg,
                    tabs: [
                      Tab(text: 'Etapas'),
                      Tab(text: 'Entregas'),
                      Tab(text: 'Tarefas'),
                    ],
                  ),
                  SizedBox(
                    height: 360,
                    child: TabBarView(
                      children: [
                        ListView(
                          children: [
                            for (final a in tree.areas)
                              ListTile(
                                leading:
                                    const Icon(Icons.view_timeline_outlined),
                                title: Text(a.area.nome),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  _inserirTrechoComentario(
                                      _tokenCitacao('etapa', a.area.nome));
                                },
                              ),
                          ],
                        ),
                        ListView(
                          children: [
                            for (final ar in tree.areas)
                              for (final d in ar.demands)
                                ListTile(
                                  leading:
                                      const Icon(Icons.inventory_2_outlined),
                                  title: Text(d.demand.nome),
                                  subtitle: Text(ar.area.nome),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _inserirTrechoComentario(_tokenCitacao(
                                        'entrega', d.demand.nome));
                                  },
                                ),
                          ],
                        ),
                        ListView(
                          children: [
                            for (final ar in tree.areas)
                              for (final d in ar.demands)
                                for (final task in d.tasks)
                                  ListTile(
                                    leading: const Icon(Icons.task_alt),
                                    title: Text(task.titulo,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis),
                                    subtitle: Text(
                                        '${ar.area.nome} › ${d.demand.nome}'),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      _inserirTrechoComentario(
                                          _tokenCitacao('tarefa', task.titulo));
                                    },
                                  ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _abrirMencoesUsuarios() async {
    List<UsuarioModel> list = [];
    try {
      if (_membrosTimesIds.isNotEmpty) {
        list = await _userRepo.buscarUsuariosParaProjetos(
          '',
          limite: 200,
          apenasIdsMembrosDeTimes: _membrosTimesIds,
        );
      }
      final gid = _project?.gerenteProjetoId;
      if (gid != null && !list.any((u) => u.id == gid)) {
        final g = await _userRepo.getUsuarioById(gid);
        if (g != null) list = [g, ...list];
      }
      final equipeIds = _equipeProjeto.map((m) => m.usuarioId).toSet();
      if (equipeIds.isNotEmpty) {
        final todos = await _userRepo.getUsuarios();
        for (final u in todos) {
          if (u.id != null &&
              equipeIds.contains(u.id) &&
              !list.any((x) => x.id == u.id)) {
            list.add(u);
          }
        }
      }
      list.sort((a, b) => a.nome.compareTo(b.nome));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível carregar usuários: $e')));
      return;
    }
    if (!mounted) return;
    final filtroCtrl = TextEditingController();
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) {
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: StatefulBuilder(
                  builder: (ctx, setModal) {
                    final f = filtroCtrl.text.trim().toLowerCase();
                    final vis = f.isEmpty
                        ? list
                        : list.where((u) {
                            final mat = (u.matricula ?? '').toLowerCase();
                            return u.nome.toLowerCase().contains(f) ||
                                mat.contains(f);
                          }).toList();
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Mencionar usuário',
                          style: Theme.of(ctx)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Equipe formal (RACI), gerente e integrantes em times do módulo.',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: filtroCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Filtrar por nome ou matrícula…',
                            prefixIcon: Icon(Icons.search),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (_) => setModal(() {}),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 320,
                          child: vis.isEmpty
                              ? Center(
                                  child: Text(
                                    list.isEmpty
                                        ? 'Nenhum usuário vinculado a times. Inclua membros nos times do módulo.'
                                        : 'Nenhum resultado para o filtro.',
                                    textAlign: TextAlign.center,
                                    style:
                                        TextStyle(color: Colors.grey.shade600),
                                  ),
                                )
                              : ListView.builder(
                                  itemCount: vis.length,
                                  itemBuilder: (_, i) {
                                    final u = vis[i];
                                    final mat =
                                        u.matricula?.trim().isNotEmpty == true
                                            ? u.matricula!.trim()
                                            : '—';
                                    return ListTile(
                                      leading: const Icon(Icons.person_outline,
                                          color: SesProjetosTheme.sidebarBg),
                                      title: Text(u.nome),
                                      subtitle: Text('Mat. $mat'),
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        _inserirTrechoComentario(
                                            _tokenUsuarioMencao(
                                                u.nome, u.matricula));
                                      },
                                    );
                                  },
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          );
        },
      );
    } finally {
      filtroCtrl.dispose();
    }
  }

  String _raciLabelPt(RaciCodigo c) {
    switch (c) {
      case RaciCodigo.r:
        return 'R — executa';
      case RaciCodigo.a:
        return 'A — responsável pela conta';
      case RaciCodigo.c:
        return 'C — consultado';
      case RaciCodigo.i:
        return 'I — informado';
    }
  }

  Future<void> _recarregarEquipe() async {
    try {
      final list = await _repo.listarEquipeProjeto(widget.projetoId);
      if (mounted) setState(() => _equipeProjeto = list);
    } catch (e) {
      if (mounted) await _snackErro(e);
    }
  }

  Future<void> _dialogAdicionarMembroEquipe() async {
    if (_membrosTimesIds.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Inclua pessoas em Gestão de times antes de vinculá-las à equipe do projeto.',
          ),
        ),
      );
      return;
    }
    final busca = TextEditingController();
    final papelCtrl = TextEditingController(text: 'Membro');
    RaciCodigo raci = RaciCodigo.i;
    List<UsuarioModel> resultados = [];
    var primeira = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          if (primeira) {
            primeira = false;
            _userRepo
                .buscarUsuariosParaProjetos(
                  '',
                  apenasIdsMembrosDeTimes: _membrosTimesIds,
                )
                .then((r) {
              if (ctx.mounted) setS(() => resultados = r);
            });
          }
          final jaIds = _equipeProjeto.map((e) => e.usuarioId).toSet();
          return AlertDialog(
            title: const Text('Adicionar à equipe do projeto'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Somente membros de algum time do módulo. Cada pessoa entra uma vez por projeto.',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: papelCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Papel / função no projeto',
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButton<RaciCodigo>(
                      value: raci,
                      isExpanded: true,
                      items: [
                        for (final c in RaciCodigo.values)
                          DropdownMenuItem(
                            value: c,
                            child: Text(_raciLabelPt(c)),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setS(() => raci = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: busca,
                      decoration: const InputDecoration(
                        labelText: 'Buscar por nome, cargo, e-mail…',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (v) async {
                        final r = await _userRepo.buscarUsuariosParaProjetos(
                          v,
                          apenasIdsMembrosDeTimes: _membrosTimesIds,
                        );
                        setS(() => resultados = r);
                      },
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 200,
                      child: () {
                        final vis = resultados
                            .where((u) =>
                                u.id != null && !jaIds.contains(u.id!))
                            .toList();
                        if (vis.isEmpty) {
                          return const Center(
                            child: Text('Carregando ou nenhum resultado.'),
                          );
                        }
                        return ListView.builder(
                              itemCount: vis.length,
                              itemBuilder: (_, i) {
                                final u = vis[i];
                                final uid = u.id!;
                                return ListTile(
                                  title: Text(u.nome),
                                  subtitle: Text(
                                    [u.cargo, u.email]
                                        .whereType<String>()
                                        .where((s) => s.isNotEmpty)
                                        .join(' · '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () async {
                                    Navigator.pop(ctx);
                                    try {
                                      await _repo.adicionarMembroProjeto(
                                        ProjectTeamMemberModel(
                                          id: '',
                                          projectId: widget.projetoId,
                                          usuarioId: uid,
                                          papel: papelCtrl.text.trim().isEmpty
                                              ? 'Membro'
                                              : papelCtrl.text.trim(),
                                          raciCodigo: raci,
                                        ),
                                      );
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                              content: Text(
                                                  '${u.nome} incluído na equipe.')),
                                        );
                                        await _recarregarEquipe();
                                      }
                                    } catch (e) {
                                      if (mounted) await _snackErro(e);
                                    }
                                  },
                                );
                              },
                            );
                      }(),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fechar'),
              ),
            ],
          );
        },
      ),
    );
    busca.dispose();
    papelCtrl.dispose();
  }

  Future<void> _dialogEditarMembroEquipe(ProjectTeamMemberModel m) async {
    final papelCtrl = TextEditingController(text: m.papel);
    RaciCodigo raci = m.raciCodigo;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Editar · ${m.usuarioNome ?? m.usuarioId}'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: papelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Papel / função',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButton<RaciCodigo>(
                  value: raci,
                  isExpanded: true,
                  items: [
                    for (final c in RaciCodigo.values)
                      DropdownMenuItem(
                        value: c,
                        child: Text(_raciLabelPt(c)),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setS(() => raci = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await _repo.atualizarMembroProjeto(
                    ProjectTeamMemberModel(
                      id: m.id,
                      projectId: m.projectId,
                      usuarioId: m.usuarioId,
                      papel: papelCtrl.text.trim().isEmpty
                          ? 'Membro'
                          : papelCtrl.text.trim(),
                      raciCodigo: raci,
                      responsabilidadesRaci: m.responsabilidadesRaci,
                      dataDesignacao: m.dataDesignacao,
                      portariaDesignacao: m.portariaDesignacao,
                      observacoes: m.observacoes,
                      usuarioNome: m.usuarioNome,
                      usuarioEmail: m.usuarioEmail,
                      usuarioCargo: m.usuarioCargo,
                    ),
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Equipe atualizada.')),
                    );
                    await _recarregarEquipe();
                  }
                } catch (e) {
                  if (mounted) await _snackErro(e);
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    papelCtrl.dispose();
  }

  Future<void> _confirmarRemoverMembroEquipe(ProjectTeamMemberModel m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover da equipe?'),
        content: Text(
          'Remover ${m.usuarioNome ?? m.usuarioId} do projeto (vínculo RACI).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repo.removerMembroProjeto(m.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Membro removido.')),
        );
        await _recarregarEquipe();
      }
    } catch (e) {
      if (mounted) await _snackErro(e);
    }
  }

  Widget _tabEquipe(ProjectModel proj) {
    final bloqueado = proj.status == StatusProjetoPublico.encerrado ||
        proj.status == StatusProjetoPublico.cancelado;
    final podeGerirMembros = _podeGerirEquipeFormal(proj) && !bloqueado;
    return RefreshIndicator(
      onRefresh: _recarregarEquipe,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _workspaceSectionTitle(
                        Icons.groups_outlined, 'Equipe do projeto'),
                    const SizedBox(height: 6),
                    Text(
                      'Pessoas com papel formal no TAP (matriz RACI). '
                      'Quem está aqui também pode ver o rascunho na lista Rascunhos, quando aplicável.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: SesProjetosTheme.sidebarBg,
                  foregroundColor: Colors.white,
                ),
                onPressed:
                    podeGerirMembros ? _dialogAdicionarMembroEquipe : null,
                icon: const Icon(Icons.person_add_outlined, size: 20),
                label: const Text('Adicionar'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_equipeProjeto.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.group_add_outlined,
                        size: 52, color: Colors.grey.shade400),
                    const SizedBox(height: 14),
                    Text(
                      'Nenhuma pessoa na equipe formal ainda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Use Adicionar e escolha um servidor que já esteja em um time.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600, height: 1.35),
                    ),
                  ],
                ),
              ),
            )
          else
            ..._equipeProjeto.map((m) => _tileMembroEquipe(m, podeGerirMembros)),
        ],
      ),
    );
  }

  Widget _tileMembroEquipe(ProjectTeamMemberModel m, bool podeEditar) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        title: Text(
          m.usuarioNome ?? m.usuarioId,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${m.papel} · ${_raciLabelPt(m.raciCodigo)}'
          '${m.usuarioCargo != null && m.usuarioCargo!.trim().isNotEmpty ? '\n${m.usuarioCargo}' : ''}'
          '${m.usuarioEmail != null && m.usuarioEmail!.trim().isNotEmpty ? '\n${m.usuarioEmail}' : ''}',
          style: TextStyle(
            fontSize: 12.5,
            color: Colors.grey.shade700,
            height: 1.35,
          ),
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Editar papel e RACI',
              icon: const Icon(Icons.edit_outlined),
              onPressed:
                  podeEditar ? () => _dialogEditarMembroEquipe(m) : null,
            ),
            IconButton(
              tooltip: 'Remover',
              icon: Icon(
                Icons.delete_outline,
                color: podeEditar ? SesProjetosTheme.danger : Colors.grey,
              ),
              onPressed:
                  podeEditar ? () => _confirmarRemoverMembroEquipe(m) : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabComentarios() {
    final dfData = DateFormat('dd/MM/yyyy', 'pt_BR');
    final dfHora = DateFormat('HH:mm', 'pt_BR');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: _workspaceSectionTitle(
              Icons.chat_bubble_outline, 'Comentários da equipe'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Text(
            'Visível para quem tem acesso ao projeto. # insere citação ao plano e @ insere menção; '
            'entre citações do mesmo tipo use traço ( - ), entre menção e plano use barra ( | ). '
            'Após o bloco de citações o app coloca 5 espaços para você escrever a mensagem; '
            'também pode usar « : » antes do texto (será normalizado ao enviar). '
            'Menções geram aviso no Painel até você abrir esta aba.',
            style: TextStyle(
                fontSize: 12, color: Colors.grey.shade600, height: 1.35),
          ),
        ),
        Expanded(
          child: _carregandoComentarios
              ? const Center(child: CircularProgressIndicator())
              : _comentariosRemoto.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.forum_outlined,
                                size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              'Nenhum comentário ainda.',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey.shade800),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Use o campo abaixo. # cita etapa, entrega ou tarefa; @ menciona usuário. '
                              'Várias citações: traço entre iguais, barra entre menção e plano; 5 espaços antes da mensagem.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.grey.shade600, height: 1.35),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _comentariosRemoto.length,
                      itemBuilder: (context, i) {
                        final c = _comentariosRemoto[i];
                        final ini = _iniciaisAutorComentario(c.authorNome);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: Colors.white,
                            elevation: 1,
                            shadowColor: Colors.black26,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    backgroundColor: SesProjetosTheme.sidebarBg
                                        .withValues(alpha: 0.15),
                                    foregroundColor: SesProjetosTheme.sidebarBg,
                                    child: Text(ini,
                                        style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(c.authorNome,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15)),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Mat. ${c.authorMatricula?.trim().isNotEmpty == true ? c.authorMatricula!.trim() : '—'}',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade700),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${dfData.format(c.createdAt)} · ${dfHora.format(c.createdAt)}',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600),
                                        ),
                                        const SizedBox(height: 8),
                                        Text.rich(
                                          TextSpan(
                                            children: _spansComentarioTexto(
                                              c.body,
                                              TextStyle(
                                                  height: 1.45,
                                                  color: Colors.grey.shade900,
                                                  fontSize: 14),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),
        Material(
          color: SesProjetosTheme.cardWhite,
          elevation: 8,
          shadowColor: Colors.black26,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Citar etapa, entrega ou tarefa do plano',
                        icon: const Icon(Icons.tag,
                            color: SesProjetosTheme.sidebarBg),
                        onPressed: _abrirCitacoesPlano,
                      ),
                      IconButton(
                        tooltip:
                            'Mencionar usuário do projeto (nome e matrícula)',
                        icon: const Icon(Icons.alternate_email,
                            color: SesProjetosTheme.sidebarBg),
                        onPressed: _abrirMencoesUsuarios,
                      ),
                      Expanded(
                        child: Text(
                          '# plano · @ pessoa · - iguais · | misto · 5 espaços → mensagem',
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade600),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _comentarioCtrl,
                          focusNode: _comentarioFocus,
                          decoration: InputDecoration(
                            hintText: 'Escreva um comentário…',
                            filled: true,
                            fillColor: SesProjetosTheme.pageBg,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  BorderSide(color: Colors.grey.shade300),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  BorderSide(color: Colors.grey.shade300),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: SesProjetosTheme.sidebarBg,
                                  width: 1.5),
                            ),
                          ),
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.newline,
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: SesProjetosTheme.sidebarBg,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => unawaited(_enviarComentarioServidor()),
                        child: const Icon(Icons.send_rounded, size: 20),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _iniciaisAutorComentario(String nome) {
    final p = nome
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .take(2)
        .toList();
    if (p.isEmpty) return '?';
    return p.map((e) => e[0].toUpperCase()).join();
  }

  String _statusLabel(TaskStatusProjeto s) {
    switch (s) {
      case TaskStatusProjeto.aberta:
        return 'A fazer';
      case TaskStatusProjeto.emAndamento:
        return 'Em andamento';
      case TaskStatusProjeto.revisao:
        return 'Em revisão';
      case TaskStatusProjeto.concluida:
        return 'Concluída';
    }
  }
}

class _KanbanDragPayload {
  _KanbanDragPayload(this.flat);
  final _TaskFlat flat;
}

class _TaskFlat {
  _TaskFlat({
    required this.areaNome,
    required this.demandNome,
    required this.task,
    required this.etapaOrdem,
    required this.demandOrdem,
    required this.tarefaOrdem,
    this.etapaArquivada = false,
    this.demandaArquivada = false,
  });
  final String areaNome;
  final String demandNome;
  final TaskProjetoModel task;
  final int etapaOrdem;
  final int demandOrdem;
  final int tarefaOrdem;
  final bool etapaArquivada;
  final bool demandaArquivada;

  /// Fora das quatro colunas ativas (tarefa, entrega ou etapa arquivada).
  bool get foraDoFluxoAtivoKanban =>
      task.arquivadoAt != null || demandaArquivada || etapaArquivada;

  String get codigoEtapa => 'Etapa $etapaOrdem';
  String get codigoEntrega => 'Entrega $etapaOrdem.$demandOrdem';
  String get codigoTarefa => '$etapaOrdem.$demandOrdem.$tarefaOrdem';

  /// Exibição no Kanban (sem rótulo de etapa).
  String get codigoResumoKanban => '$codigoEntrega · $codigoTarefa';
}

class _KpiData {
  _KpiData(
    this.nome,
    this.valor,
    this.meta,
    this.trendUp, {
    required this.significado,
    required this.ideal,
  });
  final String nome;
  final double valor;
  final double meta;
  final bool trendUp;
  final String significado;
  final String ideal;
}

enum _HistTipo { kanban, auditoria }

class _HistEntry {
  _HistEntry({
    required this.tipo,
    required this.titulo,
    required this.texto,
    required this.autor,
    required this.quando,
  });
  final _HistTipo tipo;
  final String titulo;
  final String texto;
  final String autor;
  final DateTime quando;
}
