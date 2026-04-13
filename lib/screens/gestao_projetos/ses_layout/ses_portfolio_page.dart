import 'package:flutter/material.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/gestao_projetos/services/projeto_visibilidade_ses.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import '../projeto_cadastro_screen.dart';
import 'projeto_workspace_screen.dart';
import 'ses_projetos_theme.dart';

/// Lista / cartões de projetos (estilo portfólio).
class SesPortfolioPage extends StatefulWidget {
  const SesPortfolioPage({super.key, this.usuarioLogado});

  final UsuarioModel? usuarioLogado;

  @override
  State<SesPortfolioPage> createState() => _SesPortfolioPageState();
}

class _SesPortfolioPageState extends State<SesPortfolioPage> {
  final _repo = GestaoProjetosRepository();
  final _busca = TextEditingController();
  List<ProjectModel> _lista = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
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
      final all = await _repo.listarProjetos(
        buscaNome: _busca.text.trim().isEmpty ? null : _busca.text.trim(),
      );
      final filtrada = alta
          ? all
          : all
              .where(
                (p) => projetoVisivelParaUsuarioSes(
                      projeto: p,
                      usuarioId: uid.isEmpty ? null : uid,
                      membroAltaGestao: alta,
                      idsProjetosComVinculo: vinc,
                    ),
              )
              .toList();
      if (mounted) setState(() => _lista = filtrada);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _tipo(String? t) {
    final e = TipoProjetoPublico.fromDb(t);
    return e == null ? (t ?? '—') : TipoProjetoPublico.label(e);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth > 520;
              final busca = TextField(
                controller: _busca,
                decoration: InputDecoration(
                  hintText: 'Buscar projetos, tarefas…',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onSubmitted: (_) => _load(),
              );
              final btn = FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: SesProjetosTheme.sidebarBg,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (ctx) => ProjetoCadastroScreen(
                        usuarioLogado: widget.usuarioLogado,
                        createdBy: widget.usuarioLogado?.id,
                      ),
                    ),
                  ).then((_) => _load());
                },
                icon: const Icon(Icons.add),
                label: const Text('Novo projeto'),
              );
              if (wide) {
                return Row(
                  children: [
                    Expanded(child: busca),
                    const SizedBox(width: 12),
                    btn,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  busca,
                  const SizedBox(height: 12),
                  btn,
                ],
              );
            },
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _lista.isEmpty
                  ? const Center(child: Text('Nenhum projeto.'))
                  : LayoutBuilder(
                      builder: (context, c) {
                        final pad = c.maxWidth > 700 ? 20.0 : 12.0;
                        return ListView.builder(
                          padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
                          itemCount: _lista.length,
                          itemBuilder: (context, i) {
                            final p = _lista[i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Material(
                                color: SesProjetosTheme.cardWhite,
                                elevation: 1,
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (ctx) => ProjetoWorkspaceScreen(
                                          projetoId: p.id,
                                          usuarioLogado: widget.usuarioLogado,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.08),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: const Icon(Icons.folder_special, color: SesProjetosTheme.sidebarBg),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                p.nome,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '${p.dataInicio.toString().split(' ').first} → ${p.dataFim.toString().split(' ').first} · ${_tipo(p.tipoProjeto)}',
                                                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                                              ),
                                            ],
                                          ),
                                        ),
                                        _statusChip(p.status),
                                        const Icon(Icons.chevron_right),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _statusChip(StatusProjetoPublico s) {
    Color bg;
    Color fg = Colors.white;
    switch (s) {
      case StatusProjetoPublico.emExecucao:
        bg = Colors.blue.shade700;
        break;
      case StatusProjetoPublico.encerrado:
      case StatusProjetoPublico.aprovado:
        bg = SesProjetosTheme.success;
        break;
      case StatusProjetoPublico.cancelado:
        bg = SesProjetosTheme.danger;
        break;
      default:
        bg = Colors.grey.shade600;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        StatusProjetoPublico.labelPt(s),
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
