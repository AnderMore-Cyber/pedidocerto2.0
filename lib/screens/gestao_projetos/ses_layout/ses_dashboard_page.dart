import 'package:flutter/material.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import 'projeto_workspace_screen.dart';
import 'ses_projetos_theme.dart';

/// Painel: KPIs no topo e listagem de projetos abaixo (filtros + tabela).
class SesDashboardPage extends StatefulWidget {
  const SesDashboardPage({super.key});

  @override
  State<SesDashboardPage> createState() => _SesDashboardPageState();
}

class _SesDashboardPageState extends State<SesDashboardPage> {
  final _repo = GestaoProjetosRepository();
  final _busca = TextEditingController();

  List<ProjectModel> _todos = [];
  List<ProjectModel> _lista = [];
  bool _loading = true;
  bool _loadingLista = false;
  String? _erroLista;

  TipoProjetoPublico? _filtroTipo;
  StatusProjetoPublico? _filtroStatus;

  @override
  void initState() {
    super.initState();
    _refreshTudo();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _refreshTudo() async {
    setState(() {
      _loading = true;
      _erroLista = null;
    });
    try {
      final all = await _repo.listarProjetos();
      if (!mounted) return;
      setState(() => _todos = all);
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

  Future<void> _carregarLista() async {
    setState(() {
      _loadingLista = true;
      _erroLista = null;
    });
    try {
      final list = await _repo.listarProjetos(
        tipoProjeto: _filtroTipo?.dbValue,
        status: _filtroStatus,
        buscaNome: _busca.text.trim().isEmpty ? null : _busca.text.trim(),
      );
      if (mounted) {
        setState(() {
          _lista = list;
          _loadingLista = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erroLista = e.toString();
          _loadingLista = false;
        });
      }
    }
  }

  String _tipoLabel(String? t) {
    final e = TipoProjetoPublico.fromDb(t);
    return e == null ? (t ?? '—') : TipoProjetoPublico.label(e);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _todos.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final totalPortf = _todos.where((p) => p.status != StatusProjetoPublico.rascunho).length;
    final emExec = _todos.where((p) => p.status == StatusProjetoPublico.emExecucao).length;
    final aprov = _todos.where((p) => p.status == StatusProjetoPublico.aprovado).length;
    final rasc = _todos.where((p) => p.status == StatusProjetoPublico.rascunho).length;

    return LayoutBuilder(
      builder: (context, c) {
        final cross = c.maxWidth > 900 ? 4 : (c.maxWidth > 600 ? 2 : 1);
        return RefreshIndicator(
          onRefresh: _refreshTudo,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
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
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Visão geral do portfólio de projetos SES-MT.',
                                style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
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
                    GridView.count(
                      crossAxisCount: cross,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.55,
                      children: [
                        _kpi(Icons.folder_open, 'Projetos', '$totalPortf', 'No portfólio (sem rascunhos)'),
                        _kpi(Icons.play_circle_outline, 'Em execução', '$emExec', 'Status operacional'),
                        _kpi(Icons.check_circle_outline, 'Aprovados', '$aprov', 'Prontos para planejar'),
                        _kpi(Icons.edit_note, 'Rascunhos', '$rasc', 'Em elaboração'),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'Projetos',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Filtre por nome, tipo ou status e abra o workspace. '
                      'Projetos em rascunho ou em análise podem ser excluídos (ícone da lixeira).',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 220,
                          child: TextField(
                            controller: _busca,
                            decoration: InputDecoration(
                              labelText: 'Nome',
                              prefixIcon: const Icon(Icons.search, size: 20),
                              filled: true,
                              fillColor: SesProjetosTheme.cardWhite,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                            ),
                            onSubmitted: (_) => _carregarLista(),
                          ),
                        ),
                        SizedBox(
                          width: 170,
                          child: DropdownButtonFormField<TipoProjetoPublico?>(
                            decoration: InputDecoration(
                              labelText: 'Tipo',
                              filled: true,
                              fillColor: SesProjetosTheme.cardWhite,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                            ),
                            initialValue: _filtroTipo,
                            items: [
                              const DropdownMenuItem<TipoProjetoPublico?>(
                                value: null,
                                child: Text('Todos'),
                              ),
                              ...TipoProjetoPublico.values.map(
                                (t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(TipoProjetoPublico.label(t)),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              setState(() => _filtroTipo = v);
                              _carregarLista();
                            },
                          ),
                        ),
                        SizedBox(
                          width: 190,
                          child: DropdownButtonFormField<StatusProjetoPublico?>(
                            decoration: InputDecoration(
                              labelText: 'Status',
                              filled: true,
                              fillColor: SesProjetosTheme.cardWhite,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                            ),
                            initialValue: _filtroStatus,
                            items: [
                              const DropdownMenuItem<StatusProjetoPublico?>(
                                value: null,
                                child: Text('Todos'),
                              ),
                              ...StatusProjetoPublico.values.map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(StatusProjetoPublico.labelPt(s)),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              setState(() => _filtroStatus = v);
                              _carregarLista();
                            },
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: SesProjetosTheme.sidebarBg,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                          ),
                          onPressed: _loadingLista ? null : _carregarLista,
                          icon: const Icon(Icons.filter_alt_outlined, size: 18),
                          label: const Text('Aplicar'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_erroLista != null)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(_erroLista!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      )
                    else if (_lista.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.folder_off_outlined, size: 48, color: Colors.grey.shade400),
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
                      Material(
                        color: SesProjetosTheme.cardWhite,
                        elevation: 0,
                        shadowColor: Colors.black12,
                        borderRadius: BorderRadius.circular(14),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _lista.length,
                            separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade200),
                            itemBuilder: (context, i) {
                              final p = _lista[i];
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                title: Text(
                                  p.nome,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  '${p.dataInicio.toIso8601String().split('T').first} → '
                                  '${p.dataFim.toIso8601String().split('T').first} · '
                                  '${StatusProjetoPublico.labelPt(p.status)} · ${_tipoLabel(p.tipoProjeto)}',
                                  maxLines: 2,
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_podeExcluirNoPainel(p))
                                      IconButton(
                                        icon: Icon(
                                          Icons.delete_outline,
                                          color: Theme.of(context).colorScheme.error,
                                        ),
                                        tooltip: 'Excluir projeto',
                                        onPressed: () => _confirmarExcluirProjeto(p),
                                      ),
                                    Icon(Icons.chevron_right, color: Colors.grey.shade400),
                                  ],
                                ),
                                onTap: () {
                                  Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (ctx) => ProjetoWorkspaceScreen(projetoId: p.id),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _kpi(IconData icon, String titulo, String valor, String sub) {
    return Material(
      color: SesProjetosTheme.cardWhite,
      elevation: 0,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: SesProjetosTheme.sidebarBg, size: 26),
              const Spacer(),
              Text(
                valor,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.1),
              ),
              const SizedBox(height: 2),
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              Text(sub, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ],
          ),
        ),
      ),
    );
  }
}
