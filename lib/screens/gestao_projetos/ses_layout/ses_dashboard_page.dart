import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/gestao_projetos/services/projeto_portfolio_metrics.dart';
import '../../../modules/gestao_projetos/services/projeto_visibilidade_ses.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import 'projeto_workspace_screen.dart';
import 'ses_projetos_theme.dart';

/// Filtro plano simples / padrão no painel.
enum _FiltroPlanoPainel {
  todos,
  somenteSimples,
  somentePadrao,
}

extension on _FiltroPlanoPainel {
  bool? get asPlanoSimplesDb => switch (this) {
        _FiltroPlanoPainel.todos => null,
        _FiltroPlanoPainel.somenteSimples => true,
        _FiltroPlanoPainel.somentePadrao => false,
      };

  String get labelPt => switch (this) {
        _FiltroPlanoPainel.todos => 'Ambos',
        _FiltroPlanoPainel.somenteSimples => 'Simples',
        _FiltroPlanoPainel.somentePadrao => 'Padrão',
      };
}

/// Filtro de prioridade estratégica no painel do portfólio.
enum _FiltroEstrategicoPainel {
  todos,
  somenteEstrategicos,
  somenteNaoEstrategicos,
}

extension on _FiltroEstrategicoPainel {
  bool? get asBoolDb => switch (this) {
        _FiltroEstrategicoPainel.todos => null,
        _FiltroEstrategicoPainel.somenteEstrategicos => true,
        _FiltroEstrategicoPainel.somenteNaoEstrategicos => false,
      };

  String get labelPt => switch (this) {
        _FiltroEstrategicoPainel.todos => 'Todos',
        _FiltroEstrategicoPainel.somenteEstrategicos => 'Estratégicos',
        _FiltroEstrategicoPainel.somenteNaoEstrategicos => 'Não estratégicos',
      };
}

/// Eixo ignorado ao calcular opções de filtro em cascata no painel.
enum _DimFiltroPainelCascata { tipo, status, projeto, estrategico, plano }

/// Painel: KPIs no topo e listagem de projetos abaixo (filtros + tabela).
class SesDashboardPage extends StatefulWidget {
  const SesDashboardPage({super.key, this.usuarioLogado});

  final UsuarioModel? usuarioLogado;

  @override
  State<SesDashboardPage> createState() => _SesDashboardPageState();
}

class _SesDashboardPageState extends State<SesDashboardPage> {
  final _repo = GestaoProjetosRepository();

  List<ProjectModel> _todos = [];
  Map<String, ProjectTree> _arvores = {};
  List<ProjectModel> _lista = [];
  bool _loading = true;
  bool _loadingLista = false;
  String? _erroLista;

  TipoProjetoPublico? _filtroTipo;
  StatusProjetoPublico? _filtroStatus;
  String? _filtroProjetoId;
  _FiltroEstrategicoPainel _filtroEstrategico = _FiltroEstrategicoPainel.todos;
  _FiltroPlanoPainel _filtroPlano = _FiltroPlanoPainel.todos;

  /// Time **Alta Gestão**: vê todos os projetos no painel.
  bool _membroAltaGestao = false;

  /// União de projetos com RACI + projetos com tarefa atribuída ao usuário.
  Set<String> _idsProjetosVinculoUsuario = {};

  /// Menções (@) não lidas em comentários do workspace, por `project_id`.
  Map<String, int> _mencoesNaoLidasPorProjeto = {};

  @override
  void initState() {
    super.initState();
    _refreshTudo();
  }

  @override
  void dispose() {
    super.dispose();
  }

  List<ProjectModel> _filtrarProjetosPorVisibilidade(List<ProjectModel> all) {
    final uid = widget.usuarioLogado?.id;
    if (_membroAltaGestao) return all;
    return all
        .where(
          (p) => projetoVisivelParaUsuarioSes(
                projeto: p,
                usuarioId: uid,
                membroAltaGestao: _membroAltaGestao,
                idsProjetosComVinculo: _idsProjetosVinculoUsuario,
              ),
        )
        .toList();
  }

  Future<void> _carregarIndicadoresMencoes() async {
    final uid = widget.usuarioLogado?.id ?? '';
    if (uid.isEmpty) {
      if (mounted) setState(() => _mencoesNaoLidasPorProjeto = {});
      return;
    }
    try {
      final map = await _repo.contarMencoesNaoLidasAgrupadasPorProjeto(uid);
      if (mounted) setState(() => _mencoesNaoLidasPorProjeto = map);
    } catch (_) {
      if (mounted) setState(() => _mencoesNaoLidasPorProjeto = {});
    }
  }

  Future<void> _refreshTudo() async {
    setState(() {
      _loading = true;
      _erroLista = null;
    });
    try {
      final uid = widget.usuarioLogado?.id ?? '';
      var alta = false;
      var vinc = <String>{};
      if (uid.isNotEmpty) {
        try {
          alta = await _repo.usuarioMembroAltaGestao(uid);
        } catch (_) {}
        if (!alta) {
          final raci = await _repo.listarIdsProjetosComUsuarioNaEquipeRaci(uid);
          final tarefas = await _repo.listarIdsProjetosComTarefaDoUsuario(uid);
          vinc = {...raci, ...tarefas};
        }
      }
      final all = await _repo.listarProjetos();
      List<ProjectTree> trees = [];
      try {
        trees = await _repo.carregarArvoreCompleta();
      } catch (_) {
        /* árvore opcional para KPIs — lista de projetos segue disponível */
      }
      if (!mounted) return;
      final visivel = alta
          ? all
          : _filtrarProjetosPorVisibilidade(all);
      final idsOk = {for (final p in visivel) p.id};
      setState(() {
        _membroAltaGestao = alta;
        _idsProjetosVinculoUsuario = vinc;
        _todos = visivel;
        _arvores = {
          for (final t in trees)
            if (idsOk.contains(t.project.id)) t.project.id: t
        };
        _ajustarFiltrosEntreSi();
      });
      await _carregarLista();
    } catch (e) {
      if (mounted) {
        setState(() => _erroLista = e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Só permite excluir do painel projetos ainda não em execução (rascunho / em análise).
  bool _podeExcluirNoPainel(ProjectModel p) {
    return p.status == StatusProjetoPublico.rascunho ||
        p.status == StatusProjetoPublico.emAnalise;
  }

  Future<void> _confirmarExcluirProjeto(ProjectModel p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir projeto?'),
        content: Text(
          'O projeto "${p.nome}" sairá do portfólio (exclusão lógica). '
          'Esta ação não pode ser desfeita pelo painel.',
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
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repo.excluirProjetoSoft(p.id);
      await _refreshTudo();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Projeto excluído.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível excluir: $e')),
        );
      }
    }
  }

  Future<void> _confirmarArquivarProjeto(ProjectModel p) async {
    final uid = widget.usuarioLogado?.id ?? '';
    if (!_membroAltaGestao || uid.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Arquivar projeto?'),
        content: Text(
          '«${p.nome}» deixa de aparecer no painel principal e nas listagens ativas. '
          'A Alta Gestão pode consultá-lo em «Arquivados» e desarquivar quando necessário.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Arquivar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repo.arquivarProjeto(
        projectId: p.id,
        usuarioId: uid,
        usuarioNome: widget.usuarioLogado?.nome ?? '',
      );
      await _refreshTudo();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Projeto arquivado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível arquivar: $e')),
        );
      }
    }
  }

  Future<void> _carregarLista() async {
    setState(() {
      _ajustarFiltrosEntreSi();
      _loadingLista = true;
      _erroLista = null;
    });
    try {
      final list = await _repo.listarProjetos(
        tipoProjeto: _filtroTipo?.dbValue,
        status: _filtroStatus,
        projectId: _filtroProjetoId,
        projetoEstrategico: _filtroEstrategico.asBoolDb,
        planoSimples: _filtroPlano.asPlanoSimplesDb,
      );
      final filtrada = _filtrarProjetosPorVisibilidade(list);
      if (mounted) {
        setState(() {
          _lista = filtrada;
          _loadingLista = false;
        });
      }
      await _carregarIndicadoresMencoes();
    } catch (e) {
      if (mounted) {
        setState(() {
          _erroLista = e.toString();
          _loadingLista = false;
        });
      }
    }
  }

  bool _projetoPassaDemaisFiltros(ProjectModel p,
      {_DimFiltroPainelCascata? exceto}) {
    if (exceto != _DimFiltroPainelCascata.projeto &&
        _filtroProjetoId != null &&
        p.id != _filtroProjetoId) {
      return false;
    }
    if (exceto != _DimFiltroPainelCascata.tipo && _filtroTipo != null) {
      if (TipoProjetoPublico.fromDb(p.tipoProjeto) != _filtroTipo) {
        return false;
      }
    }
    if (exceto != _DimFiltroPainelCascata.status &&
        _filtroStatus != null &&
        p.status != _filtroStatus) {
      return false;
    }
    if (exceto != _DimFiltroPainelCascata.estrategico) {
      final want = _filtroEstrategico.asBoolDb;
      if (want != null && p.projetoEstrategico != want) return false;
    }
    if (exceto != _DimFiltroPainelCascata.plano) {
      final want = _filtroPlano.asPlanoSimplesDb;
      if (want != null && p.planoSimples != want) return false;
    }
    return true;
  }

  List<ProjectModel> _candidatosExceto(_DimFiltroPainelCascata exceto) {
    return _todos
        .where((p) => _projetoPassaDemaisFiltros(p, exceto: exceto))
        .toList();
  }

  /// Ajusta filtros que deixaram de ser compatíveis com os demais.
  void _ajustarFiltrosEntreSi() {
    if (_filtroProjetoId != null &&
        !_candidatosExceto(_DimFiltroPainelCascata.projeto)
            .any((x) => x.id == _filtroProjetoId)) {
      _filtroProjetoId = null;
    }
    if (_filtroTipo != null &&
        !_candidatosExceto(_DimFiltroPainelCascata.tipo).any(
            (x) => TipoProjetoPublico.fromDb(x.tipoProjeto) == _filtroTipo)) {
      _filtroTipo = null;
    }
    if (_filtroStatus != null &&
        !_candidatosExceto(_DimFiltroPainelCascata.status)
            .any((x) => x.status == _filtroStatus)) {
      _filtroStatus = null;
    }
    final poolEst = _candidatosExceto(_DimFiltroPainelCascata.estrategico);
    final temEst = poolEst.any((x) => x.projetoEstrategico);
    final temNaoEst = poolEst.any((x) => !x.projetoEstrategico);
    switch (_filtroEstrategico) {
      case _FiltroEstrategicoPainel.somenteEstrategicos:
        if (!temEst) _filtroEstrategico = _FiltroEstrategicoPainel.todos;
        break;
      case _FiltroEstrategicoPainel.somenteNaoEstrategicos:
        if (!temNaoEst) _filtroEstrategico = _FiltroEstrategicoPainel.todos;
        break;
      case _FiltroEstrategicoPainel.todos:
        break;
    }
    final poolPlano = _candidatosExceto(_DimFiltroPainelCascata.plano);
    final temS = poolPlano.any((x) => x.planoSimples);
    final temP = poolPlano.any((x) => !x.planoSimples);
    switch (_filtroPlano) {
      case _FiltroPlanoPainel.somenteSimples:
        if (!temS) _filtroPlano = _FiltroPlanoPainel.todos;
        break;
      case _FiltroPlanoPainel.somentePadrao:
        if (!temP) _filtroPlano = _FiltroPlanoPainel.todos;
        break;
      case _FiltroPlanoPainel.todos:
        break;
    }
  }

  String _tipoLabel(String? t) {
    final e = TipoProjetoPublico.fromDb(t);
    return e == null ? (t ?? '—') : TipoProjetoPublico.label(e);
  }

  Map<StatusProjetoPublico, int> _contagemPorStatus(
      Iterable<ProjectModel> projetos) {
    final m = <StatusProjetoPublico, int>{};
    for (final p in projetos) {
      m[p.status] = (m[p.status] ?? 0) + 1;
    }
    return m;
  }

  String _textoFiltroProjeto() {
    if (_filtroProjetoId == null) return 'Todos os projetos';
    for (final p in _todos) {
      if (p.id == _filtroProjetoId) return p.nome;
    }
    return 'Projeto (id não listado)';
  }

  Future<void> _abrirSelecaoProjetoComBusca() async {
    final sorted = [..._candidatosExceto(_DimFiltroPainelCascata.projeto)]
      ..sort((a, b) => a.nome.compareTo(b.nome));
    final escolha = await showDialog<String?>(
      context: context,
      builder: (ctx) => _DialogSelecionarProjetoComBusca(
        projetos: sorted,
        selecionadoId: _filtroProjetoId,
      ),
    );
    if (!mounted || escolha == null) return;
    final novoId = escolha.isEmpty ? null : escolha;
    if (novoId == _filtroProjetoId) return;
    setState(() {
      _filtroProjetoId = novoId;
      _ajustarFiltrosEntreSi();
    });
    await _carregarLista();
  }

  static const Color _filtroBorder = Color(0xFFCBD5E1);
  static const Color _filtroLabel = Color(0xFF64748B);
  static const Color _filtroLabelFloat = Color(0xFF334155);

  InputDecoration _decFiltroDashboard() {
    const r = BorderRadius.all(Radius.circular(12));
    return InputDecoration(
      filled: true,
      fillColor: SesProjetosTheme.cardWhite,
      isDense: false,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      labelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: _filtroLabel,
      ),
      floatingLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: _filtroLabelFloat,
      ),
      border: OutlineInputBorder(
        borderRadius: r,
        borderSide: BorderSide(color: _filtroBorder.withValues(alpha: 0.85)),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: r,
        borderSide: BorderSide(color: _filtroBorder),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: r,
        borderSide:
            BorderSide(color: SesProjetosTheme.sidebarBg, width: 2),
      ),
    );
  }

  static const TextStyle _filtroDropdownValor = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: Color(0xFF0F172A),
  );

  Widget _linhaAjudaFiltros() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text.rich(
        TextSpan(
          style: TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: Colors.grey.shade700,
          ),
          children: [
            TextSpan(
              text: 'Prioridade estratégica',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade800,
              ),
            ),
            const TextSpan(
              text:
                  ': filtra projetos marcados como estratégicos no TAP. ',
            ),
            TextSpan(
              text: 'Modo do plano',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade800,
              ),
            ),
            const TextSpan(
              text:
                  ': Simples (só entregas/tarefas) ou Padrão (etapas completas).',
            ),
          ],
        ),
      ),
    );
  }

  Widget _painelFiltrosPortfolio(double contentW) {
    final fieldDeco = _decFiltroDashboard();
    final projetoTile = Material(
      color: SesProjetosTheme.cardWhite,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: _loadingLista ? null : _abrirSelecaoProjetoComBusca,
        borderRadius: BorderRadius.circular(10),
        child: InputDecorator(
          decoration: fieldDeco.copyWith(
            labelText: 'Projeto',
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_filtroProjetoId != null)
                  IconButton(
                    icon: const Icon(Icons.clear, size: 20),
                    tooltip: 'Limpar projeto',
                    onPressed: _loadingLista
                        ? null
                        : () {
                            setState(() {
                              _filtroProjetoId = null;
                              _ajustarFiltrosEntreSi();
                            });
                            _carregarLista();
                          },
                  ),
                const Icon(Icons.arrow_drop_down, size: 28),
              ],
            ),
          ),
          child: Text(
            _textoFiltroProjeto(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _filtroProjetoId != null
                ? _filtroDropdownValor.copyWith(fontWeight: FontWeight.w600)
                : _filtroDropdownValor.copyWith(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w400,
                  ),
          ),
        ),
      ),
    );

    final candTipo = _candidatosExceto(_DimFiltroPainelCascata.tipo);
    final tiposPresentes = <TipoProjetoPublico>{};
    for (final p in candTipo) {
      final t = TipoProjetoPublico.fromDb(p.tipoProjeto);
      if (t != null) tiposPresentes.add(t);
    }
    final tiposItens = TipoProjetoPublico.values
        .where(tiposPresentes.contains)
        .toList(growable: false);

    final candStatus = _candidatosExceto(_DimFiltroPainelCascata.status);
    final statusPresentes =
        candStatus.map((p) => p.status).toSet();
    final statusItens = StatusProjetoPublico.values
        .where(statusPresentes.contains)
        .toList(growable: false);

    final candEst = _candidatosExceto(_DimFiltroPainelCascata.estrategico);
    final temEstrategico = candEst.any((p) => p.projetoEstrategico);
    final temNaoEstrategico = candEst.any((p) => !p.projetoEstrategico);

    final candPlano = _candidatosExceto(_DimFiltroPainelCascata.plano);
    final temPlanoSimples = candPlano.any((p) => p.planoSimples);
    final temPlanoPadrao = candPlano.any((p) => !p.planoSimples);

    final tipoDd = DropdownButtonFormField<TipoProjetoPublico?>(
      key: ValueKey<String>(
          'tipo_${_filtroStatus?.name}_${_filtroProjetoId}_${_filtroEstrategico.name}_${_filtroPlano.name}_${tiposItens.join(",")}'),
      style: _filtroDropdownValor,
      decoration: fieldDeco.copyWith(labelText: 'Tipo'),
      initialValue: _filtroTipo,
      items: [
        const DropdownMenuItem<TipoProjetoPublico?>(
            value: null, child: Text('Todos')),
        ...tiposItens.map(
          (t) => DropdownMenuItem(
            value: t,
            child: Text(TipoProjetoPublico.label(t)),
          ),
        ),
      ],
      onChanged: (v) {
        setState(() {
          _filtroTipo = v;
          _ajustarFiltrosEntreSi();
        });
        _carregarLista();
      },
    );

    final statusDd = DropdownButtonFormField<StatusProjetoPublico?>(
      key: ValueKey<String>(
          'st_${_filtroTipo?.name}_${_filtroProjetoId}_${_filtroEstrategico.name}_${_filtroPlano.name}_${statusItens.join(",")}'),
      style: _filtroDropdownValor,
      decoration: fieldDeco.copyWith(labelText: 'Status'),
      initialValue: _filtroStatus,
      items: [
        const DropdownMenuItem<StatusProjetoPublico?>(
            value: null, child: Text('Todos')),
        ...statusItens.map(
          (s) => DropdownMenuItem(
            value: s,
            child: Text(StatusProjetoPublico.labelPt(s)),
          ),
        ),
      ],
      onChanged: (v) {
        setState(() {
          _filtroStatus = v;
          _ajustarFiltrosEntreSi();
        });
        _carregarLista();
      },
    );

    final estItens = <_FiltroEstrategicoPainel>[
      _FiltroEstrategicoPainel.todos,
      if (temEstrategico) _FiltroEstrategicoPainel.somenteEstrategicos,
      if (temNaoEstrategico) _FiltroEstrategicoPainel.somenteNaoEstrategicos,
    ];

    final estDd = DropdownButtonFormField<_FiltroEstrategicoPainel>(
      key: ValueKey<String>(
          'est_${_filtroTipo?.name}_${_filtroStatus?.name}_${_filtroProjetoId}_${_filtroPlano.name}_$temEstrategico$temNaoEstrategico'),
      style: _filtroDropdownValor,
      decoration: fieldDeco.copyWith(labelText: 'Prioridade estratégica'),
      initialValue: _filtroEstrategico,
      items: [
        for (final e in estItens)
          DropdownMenuItem(
            value: e,
            child: Text(e.labelPt),
          ),
      ],
      onChanged: (v) {
        if (v == null) return;
        setState(() {
          _filtroEstrategico = v;
          _ajustarFiltrosEntreSi();
        });
        _carregarLista();
      },
    );

    final planoItens = <_FiltroPlanoPainel>[
      _FiltroPlanoPainel.todos,
      if (temPlanoSimples) _FiltroPlanoPainel.somenteSimples,
      if (temPlanoPadrao) _FiltroPlanoPainel.somentePadrao,
    ];

    final planoDd = DropdownButtonFormField<_FiltroPlanoPainel>(
      key: ValueKey<String>(
          'pl_${_filtroTipo?.name}_${_filtroStatus?.name}_${_filtroProjetoId}_${_filtroEstrategico.name}_$temPlanoSimples$temPlanoPadrao'),
      style: _filtroDropdownValor,
      decoration: fieldDeco.copyWith(labelText: 'Modo do plano'),
      initialValue: _filtroPlano,
      items: [
        for (final e in planoItens)
          DropdownMenuItem(
            value: e,
            child: Text(e.labelPt),
          ),
      ],
      onChanged: (v) {
        if (v == null) return;
        setState(() {
          _filtroPlano = v;
          _ajustarFiltrosEntreSi();
        });
        _carregarLista();
      },
    );

    final aplicar = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: SesProjetosTheme.sidebarBg,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: _loadingLista ? null : _carregarLista,
      icon: const Icon(Icons.refresh, size: 20),
      label: const Text('Atualizar lista'),
    );

    const gap = 16.0;
    final barraLista = _loadingLista
        ? const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(minHeight: 2),
          )
        : null;

    final ajuda = _linhaAjudaFiltros();

    if (contentW >= 1100) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 32, child: projetoTile),
              const SizedBox(width: 16),
              Expanded(flex: 12, child: tipoDd),
              const SizedBox(width: 16),
              Expanded(flex: 14, child: statusDd),
              const SizedBox(width: 16),
              Expanded(flex: 16, child: estDd),
              const SizedBox(width: 16),
              Expanded(flex: 14, child: planoDd),
              const SizedBox(width: 16),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: aplicar,
              ),
            ],
          ),
          ajuda,
          if (barraLista != null) barraLista,
        ],
      );
    }

    if (contentW >= 560) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: gap,
            runSpacing: 14,
            crossAxisAlignment: WrapCrossAlignment.start,
            children: [
              SizedBox(
                width: contentW >= 720 ? 340 : contentW,
                child: projetoTile,
              ),
              SizedBox(width: 168, child: tipoDd),
              SizedBox(width: 188, child: statusDd),
              SizedBox(width: 212, child: estDd),
              SizedBox(width: 200, child: planoDd),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: aplicar,
              ),
            ],
          ),
          ajuda,
          if (barraLista != null) barraLista,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        projetoTile,
        const SizedBox(height: 12),
        tipoDd,
        const SizedBox(height: 12),
        statusDd,
        const SizedBox(height: 12),
        estDd,
        const SizedBox(height: 12),
        planoDd,
        const SizedBox(height: 12),
        aplicar,
        ajuda,
        if (barraLista != null) barraLista,
      ],
    );
  }

  Widget _listaProjetosResponsiva(double maxW) {
    const gap = 12.0;
    final twoCol = maxW >= 920;
    if (!twoCol) {
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _lista.length,
        separatorBuilder: (_, __) => const SizedBox(height: gap),
        itemBuilder: (context, i) => _projetoListCard(context, _lista[i]),
      );
    }
    final w = (maxW - gap) / 2;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final p in _lista)
          SizedBox(
            width: w,
            child: _projetoListCard(context, p),
          ),
      ],
    );
  }

  /// KPIs em [Wrap]: altura intrínseca por card (evita overflow do [GridView]).
  Widget _kpiWrap({
    required double maxWidth,
    required int totalPortf,
    required int emExec,
    required ({int total, int concluidas}) agg,
    required double? pctPortfolio,
    required double? mediaExec,
    required int nRisco,
  }) {
    const gap = 12.0;
    final cols = maxWidth > 900 ? 4 : (maxWidth > 520 ? 2 : 1);
    final cardW = cols <= 1 ? maxWidth : (maxWidth - (cols - 1) * gap) / cols;
    Widget cell(Widget child) => SizedBox(width: cardW, child: child);
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        cell(
          _metricCard(
            icon: Icons.folder_special_outlined,
            accent: const Color(0xFF3949AB),
            titulo: 'Projetos no portfólio',
            valor: '$totalPortf',
            subtitulo: 'Ativos (exclui rascunhos) · $emExec em execução',
          ),
        ),
        cell(
          _metricCard(
            icon: Icons.task_alt_outlined,
            accent: const Color(0xFF00838F),
            titulo: 'Tarefas concluídas',
            valor:
                agg.total == 0 ? '—' : '${pctPortfolio!.toStringAsFixed(0)}%',
            subtitulo: agg.total == 0
                ? 'Cadastre o TAP para acompanhar o progresso'
                : '${agg.concluidas} de ${agg.total} tarefas no portfólio',
            progress: pctPortfolio == null ? null : pctPortfolio / 100.0,
          ),
        ),
        cell(
          _metricCard(
            icon: Icons.speed_outlined,
            accent: const Color(0xFF6A1B9A),
            titulo: 'Média em execução',
            valor: mediaExec == null ? '—' : '${mediaExec.toStringAsFixed(0)}%',
            subtitulo: mediaExec == null
                ? 'Sem tarefas em projetos em execução'
                : 'Progresso médio (tarefas) nos projetos em execução',
          ),
        ),
        cell(
          _metricCard(
            icon: Icons.warning_amber_rounded,
            accent:
                nRisco > 0 ? SesProjetosTheme.danger : SesProjetosTheme.success,
            titulo: 'Risco de atraso (projeção)',
            valor: '$nRisco',
            subtitulo: nRisco == 0
                ? 'Nenhum projeto em execução com projeção após o prazo'
                : 'Projeto(s) em execução com término projetado após a data fim',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _todos.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    // Mesmo conjunto da lista filtrada: KPIs e gráficos acompanham os filtros.
    final projetosVisao = _lista;
    final idsVisao = projetosVisao.map((p) => p.id).toSet();
    final arvoresVisao = <String, ProjectTree>{
      for (final id in idsVisao)
        if (_arvores.containsKey(id)) id: _arvores[id]!,
    };

    final totalPortf = projetosVisao
        .where((p) => p.status != StatusProjetoPublico.rascunho)
        .length;
    final emExec = projetosVisao
        .where((p) => p.status == StatusProjetoPublico.emExecucao)
        .length;
    final aprov = projetosVisao
        .where((p) => p.status == StatusProjetoPublico.aprovado)
        .length;
    final rasc = projetosVisao
        .where((p) => p.status == StatusProjetoPublico.rascunho)
        .length;
    final agg = agregarTarefasPortfolio(arvoresVisao.values);
    final pctPortfolio =
        agg.total == 0 ? null : 100.0 * agg.concluidas / agg.total;
    final mediaExec =
        mediaPercentualEmExecucaoComTarefas(projetosVisao, arvoresVisao);
    final nRisco =
        contarProjetosProjecaoAposPrazo(projetosVisao, arvoresVisao);
    final statusMap = _contagemPorStatus(projetosVisao);
    final kanbanPorColuna =
        contarTarefasKanbanConsolidado(arvoresVisao.values);
    final totalTarefasKanban =
        kanbanPorColuna.values.fold<int>(0, (a, b) => a + b);
    final nProjetosComTarefas = arvoresVisao.values
        .where((t) => t.totalTarefas > 0)
        .length;

    return LayoutBuilder(
      builder: (context, c) {
        const padH = 20.0;
        final contentW = (c.maxWidth - padH * 2).clamp(0.0, 1480.0);
        final wideInsight = contentW >= 900;
        final kpiStrip = _kpiWrap(
          maxWidth: contentW,
          totalPortf: totalPortf,
          emExec: emExec,
          agg: agg,
          pctPortfolio: pctPortfolio,
          mediaExec: mediaExec,
          nRisco: nRisco,
        );

        return RefreshIndicator(
          onRefresh: _refreshTudo,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dashboard',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Visão geral do portfólio de projetos SES-MT.',
                                style: TextStyle(
                                    color: Colors.grey.shade700, fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          onPressed: _refreshTudo,
                          icon: const Icon(Icons.refresh),
                          tooltip: 'Atualizar painel',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (wideInsight)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 12,
                            child: LayoutBuilder(
                              builder: (ctx, bc) => _kpiWrap(
                                maxWidth: bc.maxWidth,
                                totalPortf: totalPortf,
                                emExec: emExec,
                                agg: agg,
                                pctPortfolio: pctPortfolio,
                                mediaExec: mediaExec,
                                nRisco: nRisco,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 7,
                            child: LayoutBuilder(
                              builder: (ctx, bc) {
                                final chartsEmLinha = bc.maxWidth >= 560;
                                final statusCard = _distribuicaoStatusCard(
                                  context,
                                  statusMap,
                                  aprov,
                                  rasc,
                                  sideBySideKpis: chartsEmLinha,
                                );
                                final kanbanCard = _kanbanConsolidadoCard(
                                  context,
                                  kanbanPorColuna,
                                  totalTarefasKanban: totalTarefasKanban,
                                  nProjetosComTarefas: nProjetosComTarefas,
                                  sideBySideKpis: chartsEmLinha,
                                );
                                if (chartsEmLinha) {
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: statusCard),
                                      const SizedBox(width: 12),
                                      Expanded(child: kanbanCard),
                                    ],
                                  );
                                }
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    statusCard,
                                    const SizedBox(height: 12),
                                    kanbanCard,
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      )
                    else ...[
                      kpiStrip,
                      const SizedBox(height: 12),
                      _distribuicaoStatusCard(
                        context,
                        statusMap,
                        aprov,
                        rasc,
                        sideBySideKpis: false,
                      ),
                      const SizedBox(height: 12),
                      _kanbanConsolidadoCard(
                        context,
                        kanbanPorColuna,
                        totalTarefasKanban: totalTarefasKanban,
                        nProjetosComTarefas: nProjetosComTarefas,
                        sideBySideKpis: false,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _resumoPipeline(context, aprov, rasc),
                    const SizedBox(height: 20),
                    Text(
                      'Projetos',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Os filtros são combinados: as opções de cada lista refletem apenas projetos compatíveis com os demais critérios. '
                      'Use projeto (com busca), tipo, status, prioridade estratégica ou modo do plano; abra o workspace pelo card. '
                      'Rascunhos e “em análise” podem ser excluídos (ícone da lixeira).',
                      style:
                          TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                    const SizedBox(height: 14),
                    _painelFiltrosPortfolio(contentW),
                    const SizedBox(height: 16),
                    if (_erroLista != null)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(_erroLista!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      )
                    else if (_lista.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.folder_off_outlined,
                                  size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              Text(
                                'Nenhum projeto encontrado com os filtros atuais.',
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      _listaProjetosResponsiva(contentW),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _metricCard({
    required IconData icon,
    required Color accent,
    required String titulo,
    required String valor,
    required String subtitulo,
    double? progress,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            SesProjetosTheme.cardWhite,
            Color(0xFFF8FAFC),
          ],
        ),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.07),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accent, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              valor,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.05,
                color: Color(0xFF0F172A),
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              titulo,
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: Color(0xFF334155)),
            ),
            const SizedBox(height: 2),
            Text(
              subtitulo,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 10.5, height: 1.3, color: Colors.grey.shade600),
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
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
      ),
    );
  }

  Widget _wrapPainelInsight(Widget child) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: SesProjetosTheme.cardWhite,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: child,
    );
  }

  Color _corColunaKanban(TaskStatusProjeto s) {
    switch (s) {
      case TaskStatusProjeto.aberta:
        return const Color(0xFF2E7D32);
      case TaskStatusProjeto.emAndamento:
        return const Color(0xFFF9A825);
      case TaskStatusProjeto.impedida:
        return const Color(0xFFC62828);
      case TaskStatusProjeto.revisao:
        return const Color(0xFF78909C);
      case TaskStatusProjeto.concluida:
        return const Color(0xFF1565C0);
    }
  }

  Widget _distribuicaoStatusCard(
    BuildContext context,
    Map<StatusProjetoPublico, int> map,
    int aprov,
    int rasc, {
    required bool sideBySideKpis,
  }) {
    final entries = map.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    const colors = [
      Color(0xFF3949AB),
      Color(0xFF00897B),
      Color(0xFF6A1B9A),
      Color(0xFFEF6C00),
      Color(0xFF5D4037),
      Color(0xFFC62828),
      Color(0xFF546E7A),
    ];
    final pieSize = sideBySideKpis ? 118.0 : 140.0;
    final pie = SizedBox(
      width: pieSize,
      height: pieSize,
      child: PieChart(
        PieChartData(
          sectionsSpace: 1,
          centerSpaceRadius: sideBySideKpis ? 22 : 26,
          sections: [
            for (var i = 0; i < entries.length; i++)
              PieChartSectionData(
                color: colors[i % colors.length],
                value: entries[i].value.toDouble(),
                title: '${entries[i].value}',
                radius: sideBySideKpis ? 34 : 38,
                titleStyle: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      ),
    );
    final legend = Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (var i = 0; i < entries.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: colors[i % colors.length],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '${StatusProjetoPublico.labelPt(entries[i].key)} (${entries[i].value})',
                style: TextStyle(fontSize: 9.5, color: Colors.grey.shade800),
              ),
            ],
          ),
      ],
    );
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Status do portfólio',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
        ),
        const SizedBox(height: 2),
        Text(
          '$aprov aprovados · $rasc rascunhos',
          style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
        ),
      ],
    );
    Widget body;
    if (entries.isEmpty) {
      body = const Center(child: Text('Sem projetos'));
    } else if (sideBySideKpis) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              pie,
              const SizedBox(width: 10),
              Expanded(child: legend),
            ],
          ),
        ],
      );
    } else {
      body = LayoutBuilder(
        builder: (ctx, bc) {
          final useRow = bc.maxWidth >= 400;
          if (useRow) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                pie,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      header,
                      const SizedBox(height: 8),
                      legend,
                    ],
                  ),
                ),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              header,
              const SizedBox(height: 8),
              Center(child: pie),
              const SizedBox(height: 8),
              legend,
            ],
          );
        },
      );
    }
    return _wrapPainelInsight(body);
  }

  /// Tarefas do Kanban somadas nos projetos cujo TAP foi carregado no painel.
  Widget _kanbanConsolidadoCard(
    BuildContext context,
    Map<TaskStatusProjeto, int> map, {
    required int totalTarefasKanban,
    required int nProjetosComTarefas,
    required bool sideBySideKpis,
  }) {
    final entries = <({TaskStatusProjeto status, int n})>[];
    for (final s in TaskStatusProjeto.values) {
      final n = map[s] ?? 0;
      if (n > 0) entries.add((status: s, n: n));
    }
    final pieSize = sideBySideKpis ? 118.0 : 140.0;
    final pie = SizedBox(
      width: pieSize,
      height: pieSize,
      child: PieChart(
        PieChartData(
          sectionsSpace: 1,
          centerSpaceRadius: sideBySideKpis ? 22 : 26,
          sections: [
            for (var i = 0; i < entries.length; i++)
              PieChartSectionData(
                color: _corColunaKanban(entries[i].status),
                value: entries[i].n.toDouble(),
                title: '${entries[i].n}',
                radius: sideBySideKpis ? 34 : 38,
                titleStyle: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      ),
    );
    final legend = Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (var i = 0; i < entries.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: _corColunaKanban(entries[i].status),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '${labelColunaKanbanPt(entries[i].status)} (${entries[i].n})',
                style: TextStyle(fontSize: 9.5, color: Colors.grey.shade800),
              ),
            ],
          ),
      ],
    );
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Kanban consolidado',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
        ),
        const SizedBox(height: 2),
        Text(
          totalTarefasKanban == 0
              ? 'Nenhuma tarefa nos TAPs carregados'
              : '$totalTarefasKanban tarefas · '
                  '$nProjetosComTarefas projeto(s) com plano',
          style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
        ),
      ],
    );
    Widget body;
    if (entries.isEmpty) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          const SizedBox(height: 12),
          Center(
            child: Text(
              'Sem tarefas para exibir',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
        ],
      );
    } else if (sideBySideKpis) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              pie,
              const SizedBox(width: 10),
              Expanded(child: legend),
            ],
          ),
        ],
      );
    } else {
      body = LayoutBuilder(
        builder: (ctx, bc) {
          final useRow = bc.maxWidth >= 400;
          if (useRow) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                pie,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      header,
                      const SizedBox(height: 8),
                      legend,
                    ],
                  ),
                ),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              header,
              const SizedBox(height: 8),
              Center(child: pie),
              const SizedBox(height: 8),
              legend,
            ],
          );
        },
      );
    }
    return _wrapPainelInsight(body);
  }

  Widget _resumoPipeline(BuildContext context, int aprov, int rasc) {
    final text = Text(
      'Aprovados aguardando início da execução: $aprov · Rascunhos em elaboração: $rasc. '
      'Percentuais e projeção usam tarefas concluídas vs. total e ritmo linear desde o início do projeto. '
      'KPIs e gráficos acompanham os filtros da seção Projetos (abaixo). '
      'Cada filtro só mostra valores que existem no cruzamento dos outros.',
      style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade800),
    );
    return LayoutBuilder(
      builder: (ctx, bc) {
        final row = bc.maxWidth >= 520;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: const Color(0xFFEEF2FF),
            border: Border.all(color: const Color(0xFFC7D2FE)),
          ),
          child: row
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.insights_outlined,
                        color: SesProjetosTheme.sidebarBg, size: 22),
                    const SizedBox(width: 12),
                    Expanded(child: text),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.insights_outlined,
                        color: SesProjetosTheme.sidebarBg, size: 22),
                    const SizedBox(height: 8),
                    text,
                  ],
                ),
        );
      },
    );
  }

  Widget _badgeMencoesComentarioNaoLida(int n) {
    if (n <= 0) return const SizedBox.shrink();
    return Tooltip(
      message:
          'Você tem menção(ões) não lidas nos comentários deste projeto. Abra o projeto e a aba Comentários.',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFEDE7F6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFF7E57C2).withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.alternate_email,
                size: 14, color: Color(0xFF6A1B9A)),
            const SizedBox(width: 4),
            Text(
              '$n',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: Color(0xFF6A1B9A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _projetoListCard(BuildContext context, ProjectModel p) {
    final tree = _arvores[p.id];
    final mencoesN = _mencoesNaoLidasPorProjeto[p.id] ?? 0;
    final pct = percentualTarefasConcluidas(tree);
    final proj = dataProjecaoFimPorRitmo(p, tree);
    final df = DateFormat('dd/MM/y');
    final fimP = df.format(p.dataFim);
    final atr = projecaoAposPrazoPlanejado(p, tree);
    final iniS = df.format(p.dataInicio);
    String linhaProjecao;
    if (tree == null || tree.totalTarefas == 0) {
      linhaProjecao =
          'Progresso: cadastre tarefas no TAP para ver % e projeção de entrega';
    } else if (pct != null && pct >= 100) {
      linhaProjecao = 'Progresso: concluído · Prazo planejado $fimP';
    } else if (proj == null) {
      linhaProjecao =
          'Progresso: ${pct!.toStringAsFixed(0)}% · Conclua tarefas para estimar a projeção de término';
    } else {
      final ps = df.format(proj);
      linhaProjecao = atr
          ? 'Progresso: ${pct!.toStringAsFixed(0)}% · Projeção $ps (após prazo $fimP)'
          : 'Progresso: ${pct!.toStringAsFixed(0)}% · Projeção de término $ps · Prazo $fimP';
    }

    return Material(
      color: SesProjetosTheme.cardWhite,
      elevation: 0,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.of(context)
              .push<void>(
            MaterialPageRoute<void>(
              builder: (ctx) => ProjetoWorkspaceScreen(
                projetoId: p.id,
                usuarioLogado: widget.usuarioLogado,
              ),
            ),
          )
              .then((_) {
            if (mounted) _carregarIndicadoresMencoes();
          });
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (ctx, bc) {
              final narrow = bc.maxWidth < 560;
              final badge = pct != null && tree != null && tree.totalTarefas > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: (atr
                                ? SesProjetosTheme.accentOrange
                                : SesProjetosTheme.sidebarBg)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${pct.round()}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: atr
                              ? const Color(0xFFE65100)
                              : SesProjetosTheme.sidebarBg,
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(Icons.pie_chart_outline,
                          size: 32, color: Colors.grey.shade400),
                    );
              final acoes = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_membroAltaGestao && p.archivedAt == null)
                    IconButton(
                      icon: Icon(Icons.inventory_2_outlined,
                          color: SesProjetosTheme.sidebarBg),
                      tooltip: 'Arquivar projeto',
                      onPressed: () => _confirmarArquivarProjeto(p),
                    ),
                  if (_podeExcluirNoPainel(p))
                    IconButton(
                      icon: Icon(Icons.delete_outline,
                          color: Theme.of(context).colorScheme.error),
                      tooltip: 'Excluir projeto',
                      onPressed: () => _confirmarExcluirProjeto(p),
                    ),
                  if (_podeExcluirNoPainel(p))
                    const SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: Colors.grey.shade400),
                ],
              );
              final detalhes = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$iniS → $fimP · ${_tipoLabel(p.tipoProjeto)}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  if (tree != null && tree.totalTarefas > 0) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ((pct ?? 0) / 100).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: Colors.grey.shade200,
                        color: atr
                            ? SesProjetosTheme.accentOrange
                            : SesProjetosTheme.sidebarBg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${tree.tarefasConcluidas}/${tree.totalTarefas} tarefas concluídas',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    linhaProjecao,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: atr
                          ? SesProjetosTheme.danger
                          : const Color(0xFF475569),
                      fontWeight: atr ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              );
              return Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                child: narrow
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              badge,
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  p.nome,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15),
                                ),
                              ),
                              acoes,
                            ],
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _statusChip(p.status),
                                if (p.projetoEstrategico)
                                  _chipProjetoEstrategico(),
                                if (p.planoSimples) _chipPlanoSimples(),
                                if (mencoesN > 0)
                                  _badgeMencoesComentarioNaoLida(mencoesN),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          detalhes,
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 12, top: 4),
                            child: badge,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        p.nome,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15),
                                      ),
                                    ),
                                    if (p.projetoEstrategico) ...[
                                      const SizedBox(width: 8),
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: _chipProjetoEstrategico(),
                                      ),
                                    ],
                                    if (p.planoSimples) ...[
                                      const SizedBox(width: 8),
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: _chipPlanoSimples(),
                                      ),
                                    ],
                                    const SizedBox(width: 8),
                                    _statusChip(p.status),
                                    if (mencoesN > 0) ...[
                                      const SizedBox(width: 8),
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: _badgeMencoesComentarioNaoLida(
                                            mencoesN),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 6),
                                detalhes,
                              ],
                            ),
                          ),
                          acoes,
                        ],
                      ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _chipProjetoEstrategico() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFEDE7F6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: const Color(0xFF7E57C2).withValues(alpha: 0.4),
        ),
      ),
      child: const Text(
        'Estratégico',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: Color(0xFF4527A0),
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _chipPlanoSimples() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.45),
        ),
      ),
      child: const Text(
        'Plano simples',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: SesProjetosTheme.sidebarBg,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _statusChip(StatusProjetoPublico s) {
    Color bg;
    const fg = Colors.white;
    switch (s) {
      case StatusProjetoPublico.emExecucao:
        bg = const Color(0xFF1565C0);
        break;
      case StatusProjetoPublico.encerrado:
      case StatusProjetoPublico.aprovado:
        bg = SesProjetosTheme.success;
        break;
      case StatusProjetoPublico.suspenso:
        bg = SesProjetosTheme.accentOrange;
        break;
      case StatusProjetoPublico.emAnalise:
        bg = const Color(0xFF5C6BC0);
        break;
      case StatusProjetoPublico.cancelado:
        bg = SesProjetosTheme.danger;
        break;
      default:
        bg = Colors.grey.shade600;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        StatusProjetoPublico.labelPt(s),
        style: const TextStyle(
            color: fg, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Diálogo com busca por nome; retorna `''` para “todos”, `id` para um projeto, `null` se cancelar.
class _DialogSelecionarProjetoComBusca extends StatefulWidget {
  const _DialogSelecionarProjetoComBusca({
    required this.projetos,
    this.selecionadoId,
  });

  final List<ProjectModel> projetos;
  final String? selecionadoId;

  @override
  State<_DialogSelecionarProjetoComBusca> createState() =>
      _DialogSelecionarProjetoComBuscaState();
}

class _DialogSelecionarProjetoComBuscaState
    extends State<_DialogSelecionarProjetoComBusca> {
  final _busca = TextEditingController();

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _busca.text.trim().toLowerCase();
    final filtrados = q.isEmpty
        ? widget.projetos
        : widget.projetos
            .where((p) => p.nome.toLowerCase().contains(q))
            .toList();
    final w = MediaQuery.sizeOf(context).width;
    final dialogW = w >= 520 ? 440.0 : (w - 32).clamp(280.0, 440.0);

    return AlertDialog(
      title: const Text('Filtrar por projeto'),
      content: SizedBox(
        width: dialogW,
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _busca,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Buscar por nome',
                hintText: 'Digite para filtrar a lista',
                prefixIcon: const Icon(Icons.search, size: 22),
                border: const OutlineInputBorder(),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.shade400),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(
                    color: SesProjetosTheme.sidebarBg,
                    width: 2,
                  ),
                ),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Scrollbar(
                thumbVisibility: true,
                child: ListView(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.layers_outlined),
                      title: const Text('Todos os projetos'),
                      selected: widget.selecionadoId == null,
                      selectedTileColor:
                          SesProjetosTheme.sidebarBg.withValues(alpha: 0.08),
                      onTap: () => Navigator.pop(context, ''),
                    ),
                    const Divider(height: 1),
                    if (filtrados.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Nenhum projeto com este texto.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      )
                    else
                      for (final p in filtrados)
                        ListTile(
                          title: Text(
                            p.nome,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: p.projetoEstrategico
                              ? Text(
                                  'Estratégico · ${_tipoLabelStatic(p.tipoProjeto)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade700,
                                  ),
                                )
                              : Text(
                                  _tipoLabelStatic(p.tipoProjeto),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                          selected: p.id == widget.selecionadoId,
                          selectedTileColor:
                              SesProjetosTheme.sidebarBg.withValues(alpha: 0.08),
                          onTap: () => Navigator.pop(context, p.id),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}

String _tipoLabelStatic(String? t) {
  final e = TipoProjetoPublico.fromDb(t);
  return e == null ? (t ?? '—') : TipoProjetoPublico.label(e);
}
