import 'package:flutter/material.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../modules/gestao_projetos/services/plano_dependencia_ui.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../widgets/constrained_content.dart';
import 'projeto_cadastro_screen.dart';
import 'projetos_form_dialogs.dart';

/// Árvore expansível: Projeto → Áreas → Demandas → Tarefas.
class ProjetosHierarquiaScreen extends StatefulWidget {
  const ProjetosHierarquiaScreen({
    super.key,
    required this.usuarioLogado,
    this.embedded = false,
  });

  final UsuarioModel? usuarioLogado;

  /// Sem AppBar próprio (ex.: dentro do [SesProjetosShell]).
  final bool embedded;

  @override
  State<ProjetosHierarquiaScreen> createState() => _ProjetosHierarquiaScreenState();
}

class _ProjetosHierarquiaScreenState extends State<ProjetosHierarquiaScreen> {
  final _repo = GestaoProjetosRepository();
  final _usuarioRepo = UsuarioRepository();
  List<ProjectTree> _arvore = [];
  List<TeamModel> _times = [];
  Set<String> _membrosTimesIds = {};
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final results = await Future.wait([
        _repo.carregarArvoreCompleta(),
        _repo.listarTimes(),
        _repo.listarUsuarioIdsMembrosDeAlgumTime(),
      ]);
      if (!mounted) return;
      setState(() {
        _arvore = results[0] as List<ProjectTree>;
        _times = results[1] as List<TeamModel>;
        _membrosTimesIds = results[2] as Set<String>;
        _carregando = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  Future<void> _snack(Object e) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Erro: $e')),
    );
  }

  ProjectTree? _arvoreDoProjeto(String projectId) {
    for (final t in _arvore) {
      if (t.project.id == projectId) return t;
    }
    return null;
  }

  ProjectTree? _arvoreDoProjetoDaDemanda(String demandId) {
    for (final t in _arvore) {
      for (final a in t.areas) {
        for (final dt in a.demands) {
          if (dt.demand.id == demandId) return t;
        }
      }
    }
    return null;
  }

  Map<String, String> _responsaveisRapidosParaDemanda(ProjectDemandModel d) =>
      responsaveisPlanoVisiveisParaTarefa(
        responsaveisUnicosDoPlano(_arvoreDoProjetoDaDemanda(d.id)),
        _membrosTimesIds,
      );

  Future<void> _novoProjeto() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => ProjetoCadastroScreen(
          usuarioLogado: widget.usuarioLogado,
          createdBy: widget.usuarioLogado?.id,
        ),
      ),
    );
    await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final corpo = _carregando
        ? const Center(child: CircularProgressIndicator())
        : _erro != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_erro!, textAlign: TextAlign.center),
                ),
              )
            : _arvore.isEmpty
                ? const Center(child: Text('Nenhum projeto cadastrado.'))
                : ConstrainedContent(
                    maxWidth: 920,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      children: _arvore.map(_tileProjeto).toList(),
                    ),
                  );

    if (widget.embedded) {
      return Stack(
        fit: StackFit.expand,
        children: [
          corpo,
          Positioned(
            top: 4,
            right: 8,
            child: IconButton.filledTonal(
              onPressed: _carregar,
              icon: const Icon(Icons.refresh),
              tooltip: 'Atualizar',
            ),
          ),
          Positioned(
            bottom: 16,
            right: 16,
            child: FloatingActionButton.extended(
              onPressed: _novoProjeto,
              icon: const Icon(Icons.add),
              label: const Text('Projeto'),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Projetos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregar,
            tooltip: 'Atualizar',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _novoProjeto,
        icon: const Icon(Icons.add),
        label: const Text('Projeto'),
      ),
      body: corpo,
    );
  }

  Widget _tileProjeto(ProjectTree t) {
    final p = t.project;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        leading: const Icon(Icons.folder_outlined),
        title: Row(
          children: [
            Expanded(child: Text(p.nome, overflow: TextOverflow.ellipsis)),
            PopupMenuButton<String>(
              tooltip: 'Ações',
              onSelected: (v) async {
                if (v == 'edit') {
                  await Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (ctx) => ProjetoCadastroScreen(
                        usuarioLogado: widget.usuarioLogado,
                        projetoExistente: p,
                        createdBy: p.createdBy,
                      ),
                    ),
                  );
                  await _carregar();
                } else if (v == 'area') {
                  if (_times.isEmpty) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Cadastre um time em Gestão de times antes de criar áreas.',
                          ),
                        ),
                      );
                    }
                    return;
                  }
                  if (_membrosTimesIds.isEmpty) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Não há usuários em times. Inclua membros em Gestão de times antes de definir responsáveis nas áreas.',
                          ),
                        ),
                      );
                    }
                    return;
                  }
                  final a = await showAreaFormDialog(
                    context,
                    projeto: p,
                    times: _times,
                    usuarioIdsMembrosDeTimes: _membrosTimesIds,
                    usuarioRepo: _usuarioRepo,
                    arvorePlano: _arvoreDoProjeto(p.id),
                  );
                  if (a == null) return;
                  try {
                    await _repo.criarArea(a);
                    await _carregar();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Área criada.')),
                      );
                    }
                  } catch (e) {
                    await _snack(e);
                  }
                }
              },
              itemBuilder: (ctx) => const [
                PopupMenuItem(value: 'edit', child: Text('Editar projeto')),
                PopupMenuItem(value: 'area', child: Text('Nova área')),
              ],
            ),
          ],
        ),
        subtitle: Text(
          '${_fmt(p.dataInicio)} — ${_fmt(p.dataFim)}'
          '${p.tipoProjeto != null ? ' · ${p.tipoProjeto}' : ''}',
        ),
        children: t.areas.isEmpty
            ? [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Sem áreas.', style: TextStyle(color: Colors.grey)),
                ),
              ]
            : t.areas.map((at) => _tileArea(p, at)).toList(),
      ),
    );
  }

  Widget _tileArea(ProjectModel projeto, ProjectAreaTree at) {
    final a = at.area;
    final tree = _arvoreDoProjeto(projeto.id);
    return ExpansionTile(
      leading: etapaContemPreRequisitoEntrega(at)
          ? const Badge(
              backgroundColor: Colors.deepOrange,
              smallSize: 7,
              child: Icon(Icons.grid_view_outlined),
            )
          : const Icon(Icons.grid_view_outlined),
      title: Row(
        children: [
          Expanded(child: Text(a.nome, overflow: TextOverflow.ellipsis)),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                final m = await showAreaFormDialog(
                  context,
                  projeto: projeto,
                  times: _times,
                  usuarioIdsMembrosDeTimes: _membrosTimesIds,
                  existente: a,
                  usuarioRepo: _usuarioRepo,
                  arvorePlano: _arvoreDoProjeto(projeto.id),
                );
                if (m == null) return;
                try {
                  await _repo.atualizarArea(m);
                  await _carregar();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Área atualizada.')),
                    );
                  }
                } catch (e) {
                  await _snack(e);
                }
              } else if (v == 'demand') {
                final d = await showDemandaFormDialog(
                  context,
                  area: a,
                  usuarioIdsMembrosDeTimes: _membrosTimesIds,
                  usuarioRepo: _usuarioRepo,
                  arvorePlano: _arvoreDoProjeto(a.projectId),
                );
                if (d == null) return;
                try {
                  await _repo.criarDemanda(d);
                  await _carregar();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Demanda criada.')),
                    );
                  }
                } catch (e) {
                  await _snack(e);
                }
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(value: 'edit', child: Text('Editar área')),
              PopupMenuItem(value: 'demand', child: Text('Nova demanda')),
            ],
          ),
        ],
      ),
      subtitle: tree == null
          ? Text(
              '${_fmt(a.dataInicio)} — ${_fmt(a.dataFim)}'
              '${a.teamNome != null ? ' · ${a.teamNome}' : ''}',
            )
          : subtituloComDependenciasEtapa(
              tree,
              at,
              linhaBase: Text(
                '${_fmt(a.dataInicio)} — ${_fmt(a.dataFim)}'
                '${a.teamNome != null ? ' · ${a.teamNome}' : ''}',
              ),
            ),
      childrenPadding: const EdgeInsetsDirectional.only(start: 8),
      children: at.demands.isEmpty
          ? [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Sem demandas.', style: TextStyle(color: Colors.grey)),
              ),
            ]
          : at.demands.map((dt) => _tileDemanda(a, dt)).toList(),
    );
  }

  Widget _tileDemanda(ProjectAreaModel area, ProjectDemandTree dt) {
    final d = dt.demand;
    final rito = d.tipoRito == DemandaTipoRito.agile ? 'Agile' : 'Obra';
    final tree = _arvoreDoProjeto(area.projectId);
    final cs = Theme.of(context).colorScheme;

    Future<void> editarDemanda() async {
      final m = await showDemandaFormDialog(
        context,
        area: area,
        usuarioIdsMembrosDeTimes: _membrosTimesIds,
        existente: d,
        usuarioRepo: _usuarioRepo,
        arvorePlano: _arvoreDoProjeto(area.projectId),
      );
      if (m == null) return;
      try {
        await _repo.atualizarDemanda(m);
        await _carregar();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Demanda atualizada.')),
          );
        }
      } catch (e) {
        await _snack(e);
      }
    }

    Future<void> novaTarefa() async {
      await fluxoNovaTarefaComOpcaoRepetir(
        context: context,
        demanda: d,
        usuarioIdsMembrosDeTimes: _membrosTimesIds,
        usuarioRepo: _usuarioRepo,
        persistir: (tk) async {
          await _repo.criarTarefa(tk);
          await _carregar();
        },
        onErro: _snack,
        responsaveisRapidosResolver: () => _responsaveisRapidosParaDemanda(d),
        arvorePlano: _arvoreDoProjeto(area.projectId),
      );
    }

    return ExpansionTile(
      leading: demandaOuTarefasComDependencia(dt)
          ? Badge(
              backgroundColor: Colors.deepOrange.shade700,
              smallSize: 6,
              child: Icon(
                d.tipoRito == DemandaTipoRito.agile
                    ? Icons.bolt_outlined
                    : Icons.architecture_outlined,
                size: 22,
              ),
            )
          : Icon(
              d.tipoRito == DemandaTipoRito.agile
                  ? Icons.bolt_outlined
                  : Icons.architecture_outlined,
              size: 22,
            ),
      title: Row(
        children: [
          Expanded(child: Text(d.nome, overflow: TextOverflow.ellipsis)),
          IconButton(
            tooltip: 'Nova tarefa',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.add_circle_outline, color: cs.primary, size: 22),
            onPressed: novaTarefa,
          ),
          IconButton(
            tooltip: 'Editar demanda',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.edit_outlined, color: cs.onSurfaceVariant, size: 21),
            onPressed: editarDemanda,
          ),
        ],
      ),
      subtitle: tree == null
          ? Text('$rito · ${_fmt(d.dataInicio)} — ${_fmt(d.dataFim)}')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$rito · ${_fmt(d.dataInicio)} — ${_fmt(d.dataFim)}'),
                preRequisitoEntregaBanner(tree, d.dependsOnDemandId),
                avisoDemandaIncluiTarefasComPreRequisito(dt),
              ],
            ),
      childrenPadding: const EdgeInsetsDirectional.only(start: 8),
      children: [
        ...dt.tasks.map((tk) => _linhaTarefa(d, tk)),
        if (dt.tasks.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Nenhuma tarefa — use o + ao lado do título da demanda.',
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ),
      ],
    );
  }

  Widget _linhaTarefa(ProjectDemandModel demanda, TaskProjetoModel tk) {
    final tree = _arvoreDoProjetoDaDemanda(demanda.id);
    return ListTile(
      dense: true,
      leading: (tk.dependsOnDemandId ?? '').isNotEmpty
          ? const Badge(
              backgroundColor: Colors.deepOrange,
              smallSize: 6,
              child: Icon(Icons.check_circle_outline, size: 20),
            )
          : const Icon(Icons.check_circle_outline, size: 20),
      title: Text(tk.titulo),
      subtitle: tree == null
          ? Text('${_fmt(tk.dataInicio)} — ${_fmt(tk.dataFim)}')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_fmt(tk.dataInicio)} — ${_fmt(tk.dataFim)}'),
                preRequisitoEntregaBanner(tree, tk.dependsOnDemandId, prefixo: 'Tarefa só após'),
              ],
            ),
      trailing: IconButton(
        icon: const Icon(Icons.edit_outlined, size: 20),
        onPressed: () async {
          final m = await showTarefaFormDialog(
            context,
            demanda: demanda,
            usuarioIdsMembrosDeTimes: _membrosTimesIds,
            existente: tk,
            usuarioRepo: _usuarioRepo,
            responsaveisRapidosDoPlano: _responsaveisRapidosParaDemanda(demanda),
            arvorePlano: _arvoreDoProjetoDaDemanda(demanda.id),
          );
          if (m == null) return;
          try {
            await _repo.atualizarTarefa(m);
            await _carregar();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Tarefa atualizada.')),
              );
            }
          } catch (e) {
            await _snack(e);
          }
        },
      ),
    );
  }

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}
