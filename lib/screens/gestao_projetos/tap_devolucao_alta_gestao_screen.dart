import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../modules/gestao_projetos/services/tap_hierarquia_codigo.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../widgets/expandable_multiline_field.dart';
import 'projetos_form_dialogs.dart';

/// Fluxo ao devolver TAP com solicitação de mudança: escopo em duas frentes, “chat” e inclusões no plano.
class TapDevolucaoAltaGestaoScreen extends StatefulWidget {
  const TapDevolucaoAltaGestaoScreen({
    super.key,
    required this.projeto,
    this.usuarioLogado,
  });

  final ProjectModel projeto;
  final UsuarioModel? usuarioLogado;

  @override
  State<TapDevolucaoAltaGestaoScreen> createState() =>
      _TapDevolucaoAltaGestaoScreenState();
}

class _CitacaoOpt {
  _CitacaoOpt({required this.codigo, required this.rotulo});
  final String codigo;
  final String rotulo;
}

class _TapDevolucaoAltaGestaoScreenState extends State<TapDevolucaoAltaGestaoScreen> {
  final _repo = GestaoProjetosRepository();
  final _usuarioRepo = UsuarioRepository();
  final _escopoInclui = TextEditingController();
  final _escopoExclui = TextEditingController();
  final _msg = TextEditingController();
  final _citacoesSelecionadas = <String>{};

  List<TeamModel> _times = [];
  Set<String> _membrosTimesIds = {};
  ProjectTree? _tree;
  bool _carregando = true;
  String? _erro;

  final _mensagensLocais = <TapSolicitacaoAltaGestaoEntry>[];
  final _uuid = const Uuid();

  static final _fmtDataHora =
      DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');

  @override
  void initState() {
    super.initState();
    final p = widget.projeto;
    final legado = (p.escopo ?? '').trim();
    final inc = (p.escopoInclui ?? '').trim();
    final exc = (p.escopoExclui ?? '').trim();
    _escopoInclui.text = inc.isNotEmpty ? p.escopoInclui! : legado;
    _escopoExclui.text = exc.isNotEmpty ? p.escopoExclui! : '';
    _carregar();
  }

  @override
  void dispose() {
    _escopoInclui.dispose();
    _escopoExclui.dispose();
    _msg.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final t = await _repo.listarTimes();
      final ids = await _repo.listarUsuarioIdsMembrosDeAlgumTime();
      final arvore = await _repo.carregarArvoreProjeto(widget.projeto.id);
      if (mounted) {
        setState(() {
          _times = t;
          _membrosTimesIds = ids;
          _tree = arvore;
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  List<_CitacaoOpt> _citacoesDisponiveis() {
    final tree = _tree;
    if (tree == null) return [];
    final simples = widget.projeto.planoSimples;
    final out = <_CitacaoOpt>[];
    if (simples) {
      if (tree.areas.isEmpty) return out;
      final at = tree.areas.first;
      const ie = 1;
      final ce = TapHierarquiaCodigo.etapa(ie);
      out.add(_CitacaoOpt(
        codigo: ce,
        rotulo: 'Etapa $ce · ${at.area.nome}',
      ));
      for (var di = 0; di < at.demands.length; di++) {
        final dt = at.demands[di];
        final cd = TapHierarquiaCodigo.entrega(ie, di + 1);
        out.add(_CitacaoOpt(
          codigo: cd,
          rotulo: 'Entrega $cd · ${dt.demand.nome}',
        ));
        for (var ti = 0; ti < dt.tasks.length; ti++) {
          final tk = dt.tasks[ti];
          final ct = TapHierarquiaCodigo.tarefa(ie, di + 1, ti + 1);
          out.add(_CitacaoOpt(
            codigo: ct,
            rotulo: 'Tarefa $ct · ${tk.titulo}',
          ));
        }
      }
      return out;
    }
    for (var ai = 0; ai < tree.areas.length; ai++) {
      final at = tree.areas[ai];
      final ce = TapHierarquiaCodigo.etapa(ai + 1);
      out.add(_CitacaoOpt(
        codigo: ce,
        rotulo: 'Etapa $ce · ${at.area.nome}',
      ));
      for (var di = 0; di < at.demands.length; di++) {
        final dt = at.demands[di];
        final cd = TapHierarquiaCodigo.entrega(ai + 1, di + 1);
        out.add(_CitacaoOpt(
          codigo: cd,
          rotulo: 'Entrega $cd · ${dt.demand.nome}',
        ));
        for (var ti = 0; ti < dt.tasks.length; ti++) {
          final tk = dt.tasks[ti];
          final ct = TapHierarquiaCodigo.tarefa(ai + 1, di + 1, ti + 1);
          out.add(_CitacaoOpt(
            codigo: ct,
            rotulo: 'Tarefa $ct · ${tk.titulo}',
          ));
        }
      }
    }
    return out;
  }

  Future<void> _toggleCitacao() async {
    final opts = _citacoesDisponiveis();
    if (opts.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não há itens no plano para citar. Salve o TAP com plano ou inclua itens abaixo.',
            ),
          ),
        );
      }
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: StatefulBuilder(
            builder: (ctx, setModal) {
              return ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Citar etapa, entrega ou tarefa (código TAP)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  for (final o in opts)
                    CheckboxListTile(
                      value: _citacoesSelecionadas.contains(o.codigo),
                      title: Text(o.rotulo,
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        o.codigo,
                        style:
                            TextStyle(color: Colors.grey.shade600, fontSize: 12),
                      ),
                      onChanged: (v) {
                        setModal(() {
                          if (v == true) {
                            _citacoesSelecionadas.add(o.codigo);
                          } else {
                            _citacoesSelecionadas.remove(o.codigo);
                          }
                        });
                        setState(() {});
                      },
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  void _adicionarMensagemAoRegistro() {
    final texto = _msg.text.trim();
    if (texto.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Digite o texto da solicitação.')),
      );
      return;
    }
    final u = widget.usuarioLogado;
    final entry = TapSolicitacaoAltaGestaoEntry(
      id: _uuid.v4(),
      autorNome: (u?.nome ?? 'Alta Gestão').trim().isEmpty
          ? 'Alta Gestão'
          : u!.nome.trim(),
      autorUsuarioId: u?.id,
      emUtc: DateTime.now().toUtc(),
      texto: texto,
      citacoesCodigoTap: _citacoesSelecionadas.toList()..sort(),
    );
    setState(() {
      _mensagensLocais.add(entry);
      _msg.clear();
      _citacoesSelecionadas.clear();
    });
  }

  Future<String?> _escolherTimeId() async {
    if (_times.isEmpty) return null;
    String? tid = _times.first.id;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Time de execução'),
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

  Future<void> _garantirAreaPlanoSimples() async {
    final tree = _tree;
    if (tree != null && tree.areas.isNotEmpty) return;
    final teamId = await _escolherTimeId();
    if (teamId == null || teamId.isEmpty) return;
    final p = widget.projeto;
    final a = ProjectAreaModel(
      id: '',
      projectId: p.id,
      teamId: teamId,
      nome: 'Cronograma',
      dataInicio: p.dataInicio,
      dataFim: p.dataFim,
      incluidoAltaGestao: true,
    );
    final newId = await _repo.criarArea(a);
    await _repo.marcarInclusaoAltaGestaoArea(newId, true);
    await _carregar();
  }

  Future<void> _novaEtapaMarcada() async {
    if (_times.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cadastre um time em Gestão de times.')),
      );
      return;
    }
    final m = await showAreaFormDialog(
      context,
      projeto: widget.projeto,
      times: _times,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      usuarioRepo: _usuarioRepo,
      arvorePlano: _tree,
    );
    if (m == null) return;
    try {
      final id = await _repo.criarArea(
        ProjectAreaModel(
          id: m.id,
          projectId: m.projectId,
          teamId: m.teamId,
          nome: m.nome,
          dataInicio: m.dataInicio,
          dataFim: m.dataFim,
          responsavelId: m.responsavelId,
          responsavelNome: m.responsavelNome,
          dependsOnDemandId: m.dependsOnDemandId,
          marcoDeConclusao: m.marcoDeConclusao,
          incluidoAltaGestao: true,
          arquivadoAt: m.arquivadoAt,
          justificativa: m.justificativa,
          objetivos: m.objetivos,
          escopoInclui: m.escopoInclui,
          escopoExclui: m.escopoExclui,
          alinhamentoEstrategico: m.alinhamentoEstrategico,
        ),
      );
      await _repo.marcarInclusaoAltaGestaoArea(id, true);
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Etapa incluída e marcada pela Alta Gestão.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _novaEntregaMarcada(ProjectAreaModel area) async {
    final d = await showDemandaFormDialog(
      context,
      area: area,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      usuarioRepo: _usuarioRepo,
      arvorePlano: _tree,
    );
    if (d == null) return;
    try {
      final id = await _repo.criarDemanda(
        ProjectDemandModel(
          id: d.id,
          areaId: d.areaId,
          nome: d.nome,
          descricao: d.descricao,
          tipoRito: d.tipoRito,
          dataInicio: d.dataInicio,
          dataFim: d.dataFim,
          responsavelId: d.responsavelId,
          responsavelNome: d.responsavelNome,
          dependsOnDemandId: d.dependsOnDemandId,
          incluidoAltaGestao: true,
        ),
      );
      await _repo.marcarInclusaoAltaGestaoDemanda(id, true);
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Entrega incluída e marcada pela Alta Gestão.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _escolherAreaParaNovaEntrega() async {
    final tree = _tree;
    if (tree == null || tree.areas.isEmpty) {
      if (widget.projeto.planoSimples) {
        await _garantirAreaPlanoSimples();
      }
      if (_tree == null || _tree!.areas.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Inclua uma etapa antes ou use o plano simples com time.'),
            ),
          );
        }
        return;
      }
    }
    final areas = _tree!.areas;
    if (widget.projeto.planoSimples) {
      await _novaEntregaMarcada(areas.first.area);
      return;
    }
    if (areas.length == 1) {
      await _novaEntregaMarcada(areas.first.area);
      return;
    }
    if (!mounted) return;
    final escolha = await showDialog<ProjectAreaModel>(
      context: context,
      builder: (ctx) {
        return SimpleDialog(
          title: const Text('Em qual etapa?'),
          children: [
            for (final at in areas)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, at.area),
                child: Text(at.area.nome, maxLines: 2),
              ),
          ],
        );
      },
    );
    if (escolha != null) await _novaEntregaMarcada(escolha);
  }

  Future<void> _novaTarefaMarcada() async {
    final tree = _tree;
    if (tree == null || tree.areas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não há entregas para vincular a tarefa.')),
      );
      return;
    }
    ProjectDemandModel? demanda;
    if (widget.projeto.planoSimples) {
      final a = tree.areas.first;
      if (a.demands.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Crie uma entrega antes da tarefa.')),
        );
        return;
      }
      if (a.demands.length == 1) {
        demanda = a.demands.first.demand;
      } else {
        demanda = await showDialog<ProjectDemandModel>(
          context: context,
          builder: (ctx) {
            return SimpleDialog(
              title: const Text('Em qual entrega?'),
              children: [
                for (final dt in a.demands)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, dt.demand),
                    child: Text(dt.demand.nome, maxLines: 2),
                  ),
              ],
            );
          },
        );
      }
    } else {
      final pares = <(ProjectDemandModel, String)>[];
      for (var ai = 0; ai < tree.areas.length; ai++) {
        final at = tree.areas[ai];
        for (var di = 0; di < at.demands.length; di++) {
          final d = at.demands[di].demand;
          final cd = TapHierarquiaCodigo.entrega(ai + 1, di + 1);
          pares.add((d, cd));
        }
      }
      if (pares.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não há entregas no plano.')),
        );
        return;
      }
      if (pares.length == 1) {
        demanda = pares.first.$1;
      } else {
        demanda = await showDialog<ProjectDemandModel>(
          context: context,
          builder: (ctx) {
            return SimpleDialog(
              title: const Text('Em qual entrega?'),
              children: [
                for (final q in pares)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, q.$1),
                    child: Text('${q.$2} · ${q.$1.nome}', maxLines: 2),
                  ),
              ],
            );
          },
        );
      }
    }
    if (demanda == null) return;
    if (!mounted) return;
    await fluxoNovaTarefaComOpcaoRepetir(
      context: context,
      demanda: demanda,
      usuarioIdsMembrosDeTimes: _membrosTimesIds,
      usuarioRepo: _usuarioRepo,
      persistir: (tk) async {
        final id = await _repo.criarTarefa(
          TaskProjetoModel(
            id: tk.id,
            demandId: tk.demandId,
            titulo: tk.titulo,
            descricao: tk.descricao,
            porQue: tk.porQue,
            onde: tk.onde,
            como: tk.como,
            quanto: tk.quanto,
            status: tk.status,
            dataInicio: tk.dataInicio,
            dataFim: tk.dataFim,
            responsavelId: tk.responsavelId,
            responsavelNome: tk.responsavelNome,
            dependsOnDemandId: tk.dependsOnDemandId,
            incluidoAltaGestao: true,
          ),
        );
        await _repo.marcarInclusaoAltaGestaoTarefa(id, true);
        await _carregar();
      },
      onErro: (e) async {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
      },
      arvorePlano: _tree,
    );
  }

  Future<void> _confirmarDevolucao() async {
    try {
      await _repo.devolverTapAoRascunhoComSolicitacaoAltaGestao(
        projectId: widget.projeto.id,
        novasMensagens: _mensagensLocais,
        escopoInclui: _escopoInclui.text,
        escopoExclui: _escopoExclui.text,
      );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao devolver: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.projeto;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Solicitação de mudança — Alta Gestão'),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(child: SelectableText(_erro!))
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            p.nome,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Itens novos incluídos no plano por aqui são gravados na hora no TAP '
                            '(marcados como incluídos pela Alta Gestão). Ao finalizar, o TAP volta ao rascunho.',
                            style: TextStyle(
                              color: Colors.grey.shade800,
                              height: 1.4,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ExpandableMultilineField(
                            label: 'Escopo — o que será incluído',
                            controller: _escopoInclui,
                          ),
                          const SizedBox(height: 16),
                          ExpandableMultilineField(
                            label: 'Escopo — o que não será incluído',
                            controller: _escopoExclui,
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Solicitações (registro para o TAP)',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          if (_mensagensLocais.isEmpty)
                            Text(
                              'Nenhuma mensagem nesta sessão. Use o campo abaixo.',
                              style: TextStyle(color: Colors.grey.shade700),
                            )
                          else
                            ..._mensagensLocais.map((m) {
                              final cit = m.citacoesCodigoTap.isEmpty
                                  ? ''
                                  : '\nCódigos citados: ${m.citacoesCodigoTap.join(', ')}';
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${m.autorNome} · ${_fmtDataHora.format(m.emUtc.toLocal())}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(m.texto),
                                      if (cit.isNotEmpty)
                                        Text(
                                          cit,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _msg,
                            minLines: 3,
                            maxLines: 6,
                            decoration: const InputDecoration(
                              labelText:
                                  'Descreva a mudança necessária (projeto simples: entrega/tarefa em texto)',
                              border: OutlineInputBorder(),
                              alignLabelWithHint: true,
                            ),
                          ),
                          if (_citacoesSelecionadas.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final c in _citacoesSelecionadas)
                                  Chip(
                                    label: Text(c),
                                    visualDensity: VisualDensity.compact,
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _toggleCitacao,
                                icon: const Icon(Icons.tag, size: 18),
                                label: const Text('Citar plano'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: _adicionarMensagemAoRegistro,
                                icon: const Icon(Icons.add_comment_outlined, size: 18),
                                label: const Text('Adicionar ao registro'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Incluir no plano (Alta Gestão)',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (!p.planoSimples)
                                OutlinedButton.icon(
                                  onPressed: _novaEtapaMarcada,
                                  icon: const Icon(Icons.view_timeline_outlined, size: 18),
                                  label: const Text('Nova etapa'),
                                ),
                              OutlinedButton.icon(
                                onPressed: _escolherAreaParaNovaEntrega,
                                icon: const Icon(Icons.inventory_2_outlined, size: 18),
                                label: const Text('Nova entrega'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _novaTarefaMarcada,
                                icon: const Icon(Icons.task_alt, size: 18),
                                label: const Text('Nova tarefa'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _carregando ? null : _confirmarDevolucao,
                  child: const Text('Devolver ao rascunho com este registro'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
