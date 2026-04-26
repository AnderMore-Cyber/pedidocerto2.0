import 'dart:async';

import 'package:flutter/material.dart';

import 'fluxo_setor_pasta_repository.dart';

/// Painel: setores com pastas; criar e apagar.
class FluxoSetorPastaGerirSheet extends StatefulWidget {
  const FluxoSetorPastaGerirSheet({super.key, required this.repo});

  final FluxoSetorPastaRepository repo;

  @override
  State<FluxoSetorPastaGerirSheet> createState() => _FluxoSetorPastaGerirSheetState();
}

class _FluxoSetorPastaGerirSheetState extends State<FluxoSetorPastaGerirSheet> {
  bool _carga = true;
  String? _erro;
  List<FluxoSetorRow> _setores = [];
  final Map<String, List<FluxoPastaRow>> _pastasPorSetor = {};

  @override
  void initState() {
    super.initState();
    unawaited(_recarregar());
  }

  Future<void> _recarregar() async {
    setState(() {
      _carga = true;
      _erro = null;
    });
    try {
      final s = await widget.repo.listarSetores();
      _pastasPorSetor.clear();
      for (final st in s) {
        _pastasPorSetor[st.id] = await widget.repo.listarPastasDoSetor(st.id);
      }
      if (mounted) {
        setState(() {
          _setores = s;
          _carga = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carga = false;
        });
      }
    }
  }

  Future<void> _novoSetor() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Novo setor'),
        content: TextField(
          controller: c,
          decoration: const InputDecoration(
            labelText: 'Nome do setor',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Criar')),
        ],
      ),
    );
    if (ok != true || !mounted) {
      c.dispose();
      return;
    }
    final nome = c.text.trim();
    c.dispose();
    if (nome.isEmpty) return;
    try {
      await widget.repo.criarSetor(nome);
      await _recarregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Setor criado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  Future<void> _novaPasta(FluxoSetorRow s) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Pasta em «${s.nome}»'),
        content: TextField(
          controller: c,
          decoration: const InputDecoration(
            labelText: 'Nome da pasta',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Criar')),
        ],
      ),
    );
    if (ok != true || !mounted) {
      c.dispose();
      return;
    }
    final nome = c.text.trim();
    c.dispose();
    if (nome.isEmpty) return;
    try {
      await widget.repo.criarPasta(setorId: s.id, nome: nome);
      await _recarregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  Future<void> _apagarSetor(FluxoSetorRow s) async {
    final cfm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Apagar setor?'),
        content: const Text('Todas as pastas deste setor serão apagadas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (cfm == true) {
      await widget.repo.excluirSetor(s.id);
      await _recarregar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Setores e pastas'),
                subtitle: const Text('Nós «Pasta» do diagrama podem referir estas entradas'),
                trailing: FilledButton.tonalIcon(
                  onPressed: _carga ? null : _novoSetor,
                  icon: const Icon(Icons.add),
                  label: const Text('Setor'),
                ),
              ),
              if (_carga) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
              if (_erro != null) Text(_erro!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              if (!_carga && _erro == null && _setores.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: Text('Nenhum setor. Crie um para adicionar pastas.')),
                ),
              if (!_carga && _erro == null)
                for (final s in _setores) ...[
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.account_tree_outlined, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  s.nome,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Nova pasta',
                                icon: const Icon(Icons.create_new_folder_outlined),
                                onPressed: () => _novaPasta(s),
                              ),
                              IconButton(
                                tooltip: 'Excluir setor',
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => _apagarSetor(s),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          for (final p in (_pastasPorSetor[s.id] ?? []))
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.folder_outlined, size: 20),
                              title: Text(p.nome),
                              trailing: IconButton(
                                icon: const Icon(Icons.close, size: 20),
                                onPressed: () async {
                                  final cfm = await showDialog<bool>(
                                    context: context,
                                    builder: (c) => AlertDialog(
                                      title: const Text('Apagar pasta?'),
                                      content: const Text('Nós do diagrama que a referem perdem a ligação (ref).'),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Não')),
                                        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Apagar')),
                                      ],
                                    ),
                                  );
                                  if (cfm == true) {
                                    await widget.repo.excluirPasta(p.id);
                                    await _recarregar();
                                  }
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Fechar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
