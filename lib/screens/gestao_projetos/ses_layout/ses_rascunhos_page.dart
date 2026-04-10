import 'package:flutter/material.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import '../projeto_cadastro_screen.dart';
import 'ses_projetos_theme.dart';

/// TAPs em rascunho criados pelo usuário (retomar edição depois).
class SesRascunhosPage extends StatefulWidget {
  const SesRascunhosPage({super.key, this.usuarioLogado});

  final UsuarioModel? usuarioLogado;

  @override
  State<SesRascunhosPage> createState() => _SesRascunhosPageState();
}

class _SesRascunhosPageState extends State<SesRascunhosPage> {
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
      final uid = widget.usuarioLogado?.id;
      if (uid == null || uid.isEmpty) {
        if (mounted) {
          setState(() {
            _lista = [];
            _loading = false;
          });
        }
        return;
      }
      final list = await _repo.listarProjetos(
        status: StatusProjetoPublico.rascunho,
        createdBy: uid,
      );
      if (mounted) {
        setState(() {
          _lista = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _loading = false;
        });
      }
    }
  }

  String _tipoLabel(String? t) {
    final e = TipoProjetoPublico.fromDb(t);
    return e == null ? (t ?? '—') : TipoProjetoPublico.label(e);
  }

  Future<void> _abrirRascunho(ProjectModel p) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => ProjetoCadastroScreen(
          projetoExistente: p,
          usuarioLogado: widget.usuarioLogado,
          createdBy: widget.usuarioLogado?.id,
          embedded: false,
        ),
      ),
    );
    if (mounted) await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final uid = widget.usuarioLogado?.id;
    if (uid == null || uid.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Entre com um usuário autenticado para ver seus rascunhos.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ),
      );
    }
    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_erro!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _carregar,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Meus rascunhos',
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
                            'TAPs salvos como rascunho. Toque para continuar a edição.',
                            style: TextStyle(
                                color: Colors.grey.shade700, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: _carregar,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Atualizar',
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (_lista.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Column(
                      children: [
                        Icon(Icons.edit_note_outlined,
                            size: 56, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        Text(
                          'Nenhum rascunho seu ainda.',
                          style: TextStyle(
                              color: Colors.grey.shade700, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Use o menu TAP, preencha o termo e use Salvar como rascunho ou Salvar.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.grey.shade600, fontSize: 13),
                        ),
                      ],
                    ),
                  )
                else
                  Material(
                    color: SesProjetosTheme.cardWhite,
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
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: Colors.grey.shade200),
                        itemBuilder: (context, i) {
                          final p = _lista[i];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            leading: CircleAvatar(
                              backgroundColor: SesProjetosTheme.sidebarBg
                                  .withValues(alpha: 0.12),
                              child: const Icon(Icons.description_outlined,
                                  color: SesProjetosTheme.sidebarBg),
                            ),
                            title: Text(
                              p.nome.isEmpty ? '(Sem nome)' : p.nome,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${p.dataInicio.toIso8601String().split('T').first} → '
                              '${p.dataFim.toIso8601String().split('T').first} · ${_tipoLabel(p.tipoProjeto)}',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade700),
                            ),
                            trailing: Icon(Icons.chevron_right,
                                color: Colors.grey.shade400),
                            onTap: () => _abrirRascunho(p),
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
  }
}
