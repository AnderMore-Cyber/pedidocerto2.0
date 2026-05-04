import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/gestao_projetos/services/projeto_portfolio_metrics.dart';

/// Popup: histórico de movimentações/comentários do Kanban por tarefa e novo comentário.
class ProjetoKanbanTarefaComentariosDialog extends StatefulWidget {
  const ProjetoKanbanTarefaComentariosDialog({
    super.key,
    required this.tituloTarefa,
    required this.projectId,
    required this.taskId,
    required this.statusAtual,
    required this.podeInserir,
    required this.usuarioId,
  });

  final String tituloTarefa;
  final String projectId;
  final String taskId;
  final TaskStatusProjeto statusAtual;
  final bool podeInserir;
  final String usuarioId;

  @override
  State<ProjetoKanbanTarefaComentariosDialog> createState() =>
      _ProjetoKanbanTarefaComentariosDialogState();
}

class _ProjetoKanbanTarefaComentariosDialogState
    extends State<ProjetoKanbanTarefaComentariosDialog> {
  final GestaoProjetosRepository _repo = GestaoProjetosRepository();
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scrollLista = ScrollController();

  bool _loading = true;
  bool _saving = false;
  String? _erroLista;
  List<TaskKanbanMovimentacaoModel> _movs = [];

  static final DateFormat _df =
      DateFormat("dd/MM/yyyy 'às' HH:mm:ss", 'pt_BR');

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _loading = true;
      _erroLista = null;
    });
    try {
      final list = await _repo.listarMovimentacoesKanbanTarefa(
        projectId: widget.projectId,
        taskId: widget.taskId,
      );
      if (!mounted) return;
      setState(() {
        _movs = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erroLista = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _publicar() async {
    final texto = _ctrl.text.trim();
    if (texto.isEmpty) return;
    setState(() => _saving = true);
    try {
      await _repo.registrarComentarioKanbanTarefa(
        projectId: widget.projectId,
        taskId: widget.taskId,
        usuarioId: widget.usuarioId,
        statusAtual: widget.statusAtual,
        observacao: texto,
      );
      _ctrl.clear();
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Comentário publicado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível gravar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _rotuloTransicao(TaskKanbanMovimentacaoModel m) {
    if (m.statusDe != m.statusPara) {
      return '${labelColunaKanbanPt(m.statusDe)} → ${labelColunaKanbanPt(m.statusPara)}';
    }
    return 'Comentário (sem mudança de coluna)';
  }

  String _linhaMatricula(TaskKanbanMovimentacaoModel m) {
    final mat = m.usuarioMatricula?.trim();
    if (mat != null && mat.isNotEmpty) return 'Matrícula $mat';
    return 'Matrícula —';
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollLista.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.72;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 12, 0),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.forum_outlined, color: Colors.teal.shade700),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Comentários do Kanban',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.tituloTarefa,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Fechar',
            onPressed: () => Navigator.of(context).pop(false),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Registros vêm da tabela de movimentações do Kanban (inclui observações ao arrastar o cartão e comentários adicionados aqui).',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600, height: 1.35),
            ),
            const SizedBox(height: 12),
            if (widget.podeInserir) ...[
              TextField(
                controller: _ctrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Novo comentário',
                  hintText: 'Digite o texto e publique…',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _publicar,
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(_saving ? 'Gravando…' : 'Publicar'),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Text(
              'Histórico',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxH - 220),
              child: _corpoLista(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _corpoLista() {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (_erroLista != null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          'Erro ao carregar: $_erroLista',
          style: TextStyle(color: Colors.red.shade800, height: 1.35),
        ),
      );
    }
    if (_movs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Text(
          'Nenhum registro ainda para esta entrega.',
          style: TextStyle(color: Colors.grey.shade600, height: 1.35),
        ),
      );
    }
    return Scrollbar(
      controller: _scrollLista,
      thumbVisibility: true,
      child: ListView.separated(
        controller: _scrollLista,
        shrinkWrap: true,
        itemCount: _movs.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final m = _movs[i];
          final obs = m.observacao?.trim();
          return Material(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _rotuloTransicao(m),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: Colors.blueGrey.shade900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (obs != null && obs.isNotEmpty)
                    Text(
                      obs,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: Colors.grey.shade900,
                      ),
                    )
                  else
                    Text(
                      'Sem texto de observação neste registro.',
                      style: TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    m.usuarioNome,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _linhaMatricula(m),
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _df.format(m.createdAt),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.teal.shade800,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
