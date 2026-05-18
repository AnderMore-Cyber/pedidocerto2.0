import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import 'projeto_workspace_screen.dart';
import 'ses_projetos_theme.dart';

/// Projetos arquivados pela Alta Gestão — auditoria e desarquivamento.
class SesArquivadosPage extends StatefulWidget {
  const SesArquivadosPage({super.key, this.usuarioLogado});

  final UsuarioModel? usuarioLogado;

  @override
  State<SesArquivadosPage> createState() => _SesArquivadosPageState();
}

class _SesArquivadosPageState extends State<SesArquivadosPage> {
  final _repo = GestaoProjetosRepository();
  List<ProjectModel> _lista = [];
  bool _loading = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _loading = true;
      _erro = null;
    });
    try {
      final list = await _repo.listarProjetos(
        arquivamento: ProjetoArquivamentoFiltro.apenasArquivados,
      );
      if (!mounted) return;
      setState(() {
        _lista = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _confirmarDesarquivar(ProjectModel p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Desarquivar projeto?'),
        content: Text(
          '«${p.nome}» voltará a aparecer no painel e nos fluxos normais.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desarquivar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repo.desarquivarProjeto(p.id);
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Projeto desarquivado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível desarquivar: $e')),
        );
      }
    }
  }

  String _linhaArquivamento(ProjectModel p) {
    final df = DateFormat("dd/MM/yyyy 'às' HH:mm");
    final em = p.archivedAt?.toLocal();
    final dataTxt = em != null ? df.format(em) : '—';
    final quem = (p.archivedByNome ?? '').trim();
    if (quem.isEmpty) return 'Arquivado em $dataTxt';
    return 'Arquivado por $quem · $dataTxt';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_erro!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _carregar,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _carregar,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: SesProjetosTheme.cardWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline,
                        color: SesProjetosTheme.sidebarBg, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Somente membros do time «Alta Gestão» arquivam projetos. '
                        'Aqui ficam fora do painel principal até serem desarquivados.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_lista.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Nenhum projeto arquivado.',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
              sliver: SliverList.separated(
                itemCount: _lista.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (ctx, i) {
                  final p = _lista[i];
                  final df = DateFormat('dd/MM/y');
                  return Material(
                    color: SesProjetosTheme.cardWhite,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.of(context)
                            .push<void>(
                              MaterialPageRoute<void>(
                                builder: (c) => ProjetoWorkspaceScreen(
                                  projetoId: p.id,
                                  usuarioLogado: widget.usuarioLogado,
                                ),
                              ),
                            )
                            .then((_) => _carregar());
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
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
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Desarquivar',
                                  icon: const Icon(
                                    Icons.unarchive_outlined,
                                    color: SesProjetosTheme.sidebarBg,
                                  ),
                                  onPressed: () => _confirmarDesarquivar(p),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${df.format(p.dataInicio)} → ${df.format(p.dataFim)} · '
                              '${StatusProjetoPublico.labelPt(p.status)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _linhaArquivamento(p),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  height: 1.35,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF334155),
                                ),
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
        ],
      ),
    );
  }
}
