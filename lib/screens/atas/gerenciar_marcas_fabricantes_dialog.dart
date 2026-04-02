import 'package:flutter/material.dart';

import '../../modules/marcas_fabricantes/models/marca_fabricante_model.dart';
import '../../modules/marcas_fabricantes/repositories/marca_fabricante_repository.dart';

/// Lista marcas cadastradas com exclusão; se houver itens vinculados, exige migração.
Future<void> showGerenciarMarcasFabricantesDialog(
  BuildContext context, {
  required MarcaFabricanteRepository repo,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _GerenciarMarcasBody(repo: repo),
  );
}

class _GerenciarMarcasBody extends StatefulWidget {
  const _GerenciarMarcasBody({required this.repo});

  final MarcaFabricanteRepository repo;

  @override
  State<_GerenciarMarcasBody> createState() => _GerenciarMarcasBodyState();
}

class _GerenciarMarcasBodyState extends State<_GerenciarMarcasBody> {
  List<MarcaFabricanteModel> _lista = [];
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
      final todas = await widget.repo.getAll();
      todas.sort(
          (a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
      if (mounted) {
        setState(() {
          _lista = todas;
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

  Future<void> _excluir(MarcaFabricanteModel m) async {
    final id = m.id;
    if (id == null) return;
    final n = await widget.repo.contarItensComMarca(id);
    if (!mounted) return;

    if (n == 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c2) => AlertDialog(
          title: const Text('Excluir marca/fabricante'),
          content: Text(
            'Excluir permanentemente "${m.nome}"?',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c2, false),
                child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(c2, true),
              child: const Text('Excluir'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      try {
        await widget.repo.excluirPorId(id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Marca excluída.')),
          );
          await _carregar();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
          );
        }
      }
      return;
    }

    final outras =
        _lista.where((x) => x.id != null && x.id != id).toList();
    if (outras.isEmpty) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c2) => AlertDialog(
          title: const Text('Não é possível migrar'),
          content: Text(
            'Existem $n item(ns) de ata usando esta marca. '
            'Cadastre outra marca antes de excluir esta.',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c2), child: const Text('OK')),
          ],
        ),
      );
      return;
    }

    String? destinoId = outras.first.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c2) => StatefulBuilder(
        builder: (context, setSt) {
          return AlertDialog(
            title: const Text('Migrar e excluir'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Há $n item(ns) de ata vinculado(s) a "${m.nome}". '
                    'Escolha a marca padronizada para migrar esses vínculos antes de excluir.',
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey(destinoId),
                    initialValue: destinoId,
                    decoration: const InputDecoration(
                      labelText: 'Migrar vínculos para',
                      border: OutlineInputBorder(),
                    ),
                    items: outras
                        .where((x) => x.id != null)
                        .map(
                          (x) => DropdownMenuItem(
                            value: x.id,
                            child: Text(x.nome),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setSt(() => destinoId = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c2, false),
                  child: const Text('Cancelar')),
              FilledButton(
                onPressed: () => Navigator.pop(c2, true),
                child: const Text('Migrar e excluir'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || destinoId == null || !mounted) return;
    final destino = destinoId!;
    if (destino == id) return;
    try {
      await widget.repo.migrarReferenciasParaMarca(id, destino);
      await widget.repo.excluirPorId(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vínculos migrados e marca excluída.'),
            backgroundColor: Colors.green,
          ),
        );
        await _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Marcas e fabricantes'),
      content: SizedBox(
        width: double.maxFinite,
        height: 380,
        child: _carregando
            ? const Center(child: CircularProgressIndicator())
            : _erro != null
                ? Text(_erro!, style: const TextStyle(color: Colors.red))
                : _lista.isEmpty
                    ? const Text('Nenhuma marca cadastrada.')
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: _lista.length,
                        itemBuilder: (context, i) {
                          final m = _lista[i];
                          return ListTile(
                            title: Text(m.nome),
                            trailing: IconButton(
                              icon: Icon(Icons.delete_outline,
                                  color: Colors.red.shade700),
                              tooltip: 'Excluir ou migrar',
                              onPressed: () => _excluir(m),
                            ),
                          );
                        },
                      ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
