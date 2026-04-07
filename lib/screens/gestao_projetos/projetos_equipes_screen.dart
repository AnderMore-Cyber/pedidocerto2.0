import 'package:flutter/material.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../widgets/constrained_content.dart';

/// Administrador: times e vínculo de usuários (tabela `usuarios`).
class ProjetosEquipesScreen extends StatefulWidget {
  const ProjetosEquipesScreen({super.key});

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
              decoration: const InputDecoration(labelText: 'Nome'),
              autofocus: true,
            ),
            TextField(
              controller: cat,
              decoration: const InputDecoration(
                labelText: 'Categoria (opcional)',
                hintText: 'TI, Obras…',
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
          'reassociadas no banco antes, ou a exclusão falhará por FK.',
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestão de times'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _carregar),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _novoTime,
        icon: const Icon(Icons.group_add_outlined),
        label: const Text('Novo time'),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_erro!)))
              : ConstrainedContent(
                  maxWidth: 720,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                    children: [
                      Text(
                        'Usuários vêm da tabela de perfis existente; aqui você apenas '
                        'organiza times para responsabilizar áreas de projeto.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.grey.shade700,
                              height: 1.35,
                            ),
                      ),
                      const SizedBox(height: 16),
                      ..._times.map((t) {
                        final mems = _membros[t.id] ?? [];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ExpansionTile(
                            leading: const Icon(Icons.groups_outlined),
                            title: Row(
                              children: [
                                Expanded(child: Text(t.nome)),
                                PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'add') _adicionarMembro(t);
                                    if (v == 'del') _excluirTime(t);
                                  },
                                  itemBuilder: (ctx) => const [
                                    PopupMenuItem(
                                      value: 'add',
                                      child: Text('Adicionar membro'),
                                    ),
                                    PopupMenuItem(
                                      value: 'del',
                                      child: Text('Excluir time'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            subtitle: Text(
                              [
                                if (t.categoria != null) t.categoria!,
                                '${mems.length} membro(s)',
                              ].join(' · '),
                            ),
                            children: [
                              if (mems.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Text(
                                    'Sem membros.',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                )
                              else
                                ...mems.map(
                                  (m) => ListTile(
                                    dense: true,
                                    title: Text(_nomeUsuario(m.usuarioId) ?? m.usuarioId),
                                    subtitle: Text('Papel: ${m.papel}'),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.remove_circle_outline),
                                      onPressed: () => _removerMembro(t.id, m.usuarioId),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                      if (_times.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('Nenhum time cadastrado.'),
                        ),
                    ],
                  ),
                ),
    );
  }
}
