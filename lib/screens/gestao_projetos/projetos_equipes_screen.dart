import 'package:flutter/material.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../widgets/constrained_content.dart';
import 'ses_layout/ses_projetos_theme.dart';

/// Administrador: times e vínculo de usuários (tabela `usuarios`).
class ProjetosEquipesScreen extends StatefulWidget {
  const ProjetosEquipesScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<ProjetosEquipesScreen> createState() => _ProjetosEquipesScreenState();
}

class _ProjetosEquipesScreenState extends State<ProjetosEquipesScreen> {
  final _repo = GestaoProjetosRepository();
  final _usuariosRepo = UsuarioRepository();
  List<TeamModel> _times = [];
  List<UsuarioModel> _usuarios = [];
  final Map<String, List<TeamMemberModel>> _membros = {};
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
      final times = await _repo.listarTimes();
      final usuarios = await _usuariosRepo.getUsuarios();
      final map = <String, List<TeamMemberModel>>{};
      for (final t in times) {
        map[t.id] = await _repo.membrosDoTime(t.id);
      }
      if (!mounted) return;
      setState(() {
        _times = times;
        _usuarios = usuarios..sort((a, b) => a.nome.compareTo(b.nome));
        _membros
          ..clear()
          ..addAll(map);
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

  Future<void> _novoTime() async {
    final nome = TextEditingController();
    final cat = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Novo time'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nome,
              decoration: const InputDecoration(labelText: 'Nome do time'),
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: cat,
              decoration: const InputDecoration(
                labelText: 'Categoria (opcional)',
                hintText: 'TI, Obras, Aquisições…',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    if (ok != true || nome.text.trim().isEmpty) return;
    try {
      await _repo.criarTime(
        TeamModel(
          id: '',
          nome: nome.text.trim(),
          categoria: cat.text.trim().isEmpty ? null : cat.text.trim(),
        ),
      );
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time criado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _excluirTime(TeamModel t) async {
    final c = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir time'),
        content: Text(
          'Excluir "${t.nome}"? Áreas que usam este time precisarão ser '
          'reassociadas antes, ou a exclusão falhará.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (c != true) return;
    try {
      await _repo.excluirTime(t.id);
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time excluído.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Set<String> _idsMembros(String teamId) =>
      _membros[teamId]?.map((m) => m.usuarioId).toSet() ?? {};

  Future<void> _adicionarMembro(TeamModel t) async {
    final ja = _idsMembros(t.id);
    final candidatos =
        _usuarios.where((u) => u.id != null && !ja.contains(u.id)).toList();
    if (candidatos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não há usuários disponíveis para adicionar.')),
      );
      return;
    }
    UsuarioModel? escolhido;
    final busca = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) {
          final q = busca.text.trim().toLowerCase();
          final filtrados = q.isEmpty
              ? candidatos
              : candidatos
                  .where(
                    (u) =>
                        u.nome.toLowerCase().contains(q) ||
                        (u.email ?? '').toLowerCase().contains(q),
                  )
                  .toList();
          return AlertDialog(
            title: const Text('Adicionar ao time'),
            content: SizedBox(
              width: 360,
              height: 380,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: busca,
                    decoration: const InputDecoration(
                      labelText: 'Buscar',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setSt(() {}),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtrados.length,
                      itemBuilder: (_, i) {
                        final u = filtrados[i];
                        return ListTile(
                          selected: escolhido?.id == u.id,
                          title: Text(u.nome),
                          subtitle: Text(u.email ?? ''),
                          onTap: () => setSt(() => escolhido = u),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              FilledButton(
                onPressed: escolhido?.id == null
                    ? null
                    : () => Navigator.pop(ctx),
                child: const Text('Adicionar'),
              ),
            ],
          );
        },
      ),
    );
    final id = escolhido?.id;
    if (id == null) return;
    try {
      await _repo.adicionarMembro(t.id, id);
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Membro adicionado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _removerMembro(String teamId, String usuarioId) async {
    try {
      await _repo.removerMembro(teamId, usuarioId);
      await _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  String? _nomeUsuario(String id) {
    for (final u in _usuarios) {
      if (u.id == id) return u.nome;
    }
    return id;
  }

  String _inicialNome(String s) {
    final t = s.trim();
    if (t.isEmpty) return '?';
    return t[0].toUpperCase();
  }

  Widget _corpo() {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_erro != null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_erro!)));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
      child: ConstrainedContent(
        maxWidth: 920,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    SesProjetosTheme.sidebarBg.withValues(alpha: 0.08),
                    SesProjetosTheme.cardWhite,
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.15)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.info_outline, color: Color(0xFF0F172A), size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Times e áreas de projeto',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Os usuários vêm da tabela de perfis. Cada time pode ser definido como '
                            'responsável por áreas na hierarquia do projeto (áreas → demandas → tarefas).',
                            style: TextStyle(
                              color: Colors.grey.shade800,
                              height: 1.45,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (_times.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    children: [
                      Icon(Icons.groups_2_outlined, size: 72, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text(
                        'Nenhum time cadastrado',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: Colors.grey.shade800,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Crie um time para associar colaboradores e vinculá-lo às áreas dos projetos.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600, height: 1.4),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: SesProjetosTheme.sidebarBg,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        ),
                        onPressed: _novoTime,
                        icon: const Icon(Icons.group_add_outlined),
                        label: const Text('Criar primeiro time'),
                      ),
                    ],
                  ),
                ),
              )
            else
              ..._times.map((t) {
                final mems = _membros[t.id] ?? [];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: SesProjetosTheme.cardWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border(
                        left: BorderSide(color: SesProjetosTheme.sidebarBg, width: 5),
                        top: BorderSide(color: Colors.grey.shade200),
                        right: BorderSide(color: Colors.grey.shade200),
                        bottom: BorderSide(color: Colors.grey.shade200),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.06),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.nome,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 17,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        if (t.categoria != null && t.categoria!.isNotEmpty)
                                          Chip(
                                            label: Text(t.categoria!),
                                            visualDensity: VisualDensity.compact,
                                            padding: EdgeInsets.zero,
                                            labelStyle: const TextStyle(fontSize: 12),
                                          ),
                                        Chip(
                                          label: Text('${mems.length} membro(s)'),
                                          visualDensity: VisualDensity.compact,
                                          avatar: Icon(
                                            Icons.people_outline,
                                            size: 16,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton.filledTonal(
                                tooltip: 'Adicionar membro',
                                onPressed: () => _adicionarMembro(t),
                                icon: const Icon(Icons.person_add_alt_outlined),
                              ),
                              IconButton(
                                tooltip: 'Excluir time',
                                onPressed: () => _excluirTime(t),
                                icon: Icon(Icons.delete_outline, color: Colors.red.shade400),
                              ),
                            ],
                          ),
                          if (mems.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Divider(height: 1, color: Colors.grey.shade200),
                            const SizedBox(height: 8),
                            ...mems.map(
                              (m) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 18,
                                  backgroundColor: SesProjetosTheme.sidebarBg.withValues(alpha: 0.12),
                                  child: Text(
                                    _inicialNome(_nomeUsuario(m.usuarioId) ?? m.usuarioId),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                title: Text(
                                  _nomeUsuario(m.usuarioId) ?? m.usuarioId,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text('Papel: ${m.papel}'),
                                trailing: IconButton(
                                  icon: Icon(Icons.remove_circle_outline, color: Colors.grey.shade600),
                                  onPressed: () => _removerMembro(t.id, m.usuarioId),
                                  tooltip: 'Remover',
                                ),
                              ),
                            ),
                          ] else
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'Nenhum membro ainda — use o botão + para convidar.',
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lista = _corpo();

    if (widget.embedded) {
      return Stack(
        fit: StackFit.expand,
        children: [
          lista,
          if (_times.isNotEmpty)
            Positioned(
              top: 4,
              right: 8,
              child: IconButton.filledTonal(
                onPressed: _carregar,
                icon: const Icon(Icons.refresh),
                tooltip: 'Atualizar',
              ),
            ),
          if (_times.isNotEmpty)
            Positioned(
              bottom: 16,
              right: 16,
              child: FloatingActionButton.extended(
                onPressed: _novoTime,
                icon: const Icon(Icons.group_add_outlined),
                label: const Text('Novo time'),
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestão de times'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _carregar),
        ],
      ),
      floatingActionButton: _times.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _novoTime,
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Novo time'),
            ),
      body: lista,
    );
  }
}
