import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import 'projeto_workspace_screen.dart';
import 'ses_projetos_theme.dart';

/// Tarefas atribuídas ao usuário logado (layout tipo mock "Meu Trabalho").
class SesMeuTrabalhoPage extends StatefulWidget {
  const SesMeuTrabalhoPage({super.key, this.usuarioLogado});

  final UsuarioModel? usuarioLogado;

  @override
  State<SesMeuTrabalhoPage> createState() => _SesMeuTrabalhoPageState();
}

class _SesMeuTrabalhoPageState extends State<SesMeuTrabalhoPage> {
  final _repo = GestaoProjetosRepository();
  List<TarefaComContexto> _itens = [];
  bool _loading = true;
  TaskStatusProjeto? _filtro;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = widget.usuarioLogado?.id;
    if (uid == null) {
      setState(() {
        _itens = [];
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    try {
      final list = await _repo.listarTarefasDoUsuario(uid);
      if (mounted) setState(() => _itens = list);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<TarefaComContexto> get _filtrados {
    if (_filtro == null) return _itens;
    return _itens.where((e) => e.task.status == _filtro).toList();
  }

  int _count(TaskStatusProjeto s) => _itens.where((e) => e.task.status == s).length;

  @override
  Widget build(BuildContext context) {
    final uid = widget.usuarioLogado?.id;
    if (uid == null) {
      return const Center(child: Text('Faça login para ver suas tarefas.'));
    }
    if (_loading) return const Center(child: CircularProgressIndicator());

    final total = _itens.length;
    final conc = _count(TaskStatusProjeto.concluida);
    final prog = total == 0 ? 0.0 : conc / total;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Meu Trabalho',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Tarefas atribuídas a você',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, c) {
              final n = c.maxWidth > 1100 ? 5 : (c.maxWidth > 700 ? 3 : 2);
              return GridView.count(
                crossAxisCount: n,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.75,
                children: [
                  _miniKpi(Icons.checklist, 'Total', '$total'),
                  _miniKpi(Icons.radio_button_unchecked, 'A fazer', '${_count(TaskStatusProjeto.aberta)}'),
                  _miniKpi(Icons.schedule, 'Em andamento', '${_count(TaskStatusProjeto.emAndamento)}'),
                  _miniKpi(Icons.rate_review_outlined, 'Revisão', '${_count(TaskStatusProjeto.revisao)}'),
                  _miniKpi(Icons.check_circle, 'Concluídas', '${_count(TaskStatusProjeto.concluida)}'),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Text('Progresso geral', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: prog),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: v,
                      minHeight: 10,
                      backgroundColor: Colors.grey.shade300,
                      color: SesProjetosTheme.sidebarBg,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${(v * 100).round()}% · $conc de $total tarefas concluídas',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chipFiltro(null, 'Todas ($total)'),
              _chipFiltro(TaskStatusProjeto.aberta, 'A fazer (${_count(TaskStatusProjeto.aberta)})'),
              _chipFiltro(TaskStatusProjeto.emAndamento, 'Em andamento (${_count(TaskStatusProjeto.emAndamento)})'),
              _chipFiltro(TaskStatusProjeto.revisao, 'Revisão (${_count(TaskStatusProjeto.revisao)})'),
              _chipFiltro(TaskStatusProjeto.concluida, 'Concluídas (${_count(TaskStatusProjeto.concluida)})'),
            ],
          ),
          const SizedBox(height: 16),
          ..._filtrados.map(_tileTarefa),
        ],
      ),
    );
  }

  Widget _miniKpi(IconData i, String t, String v) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(i, color: SesProjetosTheme.sidebarBg),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text(t, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipFiltro(TaskStatusProjeto? s, String label) {
    final sel = _filtro == s;
    return FilterChip(
      label: Text(label),
      selected: sel,
      onSelected: (_) => setState(() => _filtro = s),
      selectedColor: SesProjetosTheme.sidebarBg.withValues(alpha: 0.2),
      checkmarkColor: SesProjetosTheme.sidebarBg,
    );
  }

  Widget _tileTarefa(TarefaComContexto tc) {
    final t = tc.task;
    final df = DateFormat('dd MMM', 'pt_BR');
    final done = t.status == TaskStatusProjeto.concluida;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        elevation: 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (ctx) => ProjetoWorkspaceScreen(
                  projetoId: tc.projectId,
                  usuarioLogado: widget.usuarioLogado,
                  initialTab: 3,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(done ? Icons.check_circle : Icons.circle_outlined, color: done ? Colors.green : Colors.grey),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.titulo,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          decoration: done ? TextDecoration.lineThrough : null,
                          color: done ? Colors.grey : null,
                        ),
                      ),
                      if ((t.descricao ?? '').isNotEmpty)
                        Text(
                          t.descricao!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        tc.projectNome,
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(_statusLabel(t.status), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    Text(df.format(t.dataFim), style: TextStyle(fontSize: 12, color: Colors.red.shade700)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _statusLabel(TaskStatusProjeto s) {
    switch (s) {
      case TaskStatusProjeto.aberta:
        return 'A fazer';
      case TaskStatusProjeto.emAndamento:
        return 'Em andamento';
      case TaskStatusProjeto.impedida:
        return 'Impedido';
      case TaskStatusProjeto.revisao:
        return 'Em revisão';
      case TaskStatusProjeto.concluida:
        return 'Concluída';
    }
  }
}
