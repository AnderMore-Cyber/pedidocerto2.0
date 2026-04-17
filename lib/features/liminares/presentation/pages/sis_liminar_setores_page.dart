import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/liminares_repository.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';

/// Lista e edição de `liminar_setores` (sigla, descrição, competências).
class SisLiminarSetoresPage extends StatefulWidget {
  const SisLiminarSetoresPage({super.key, required this.repo});

  final LiminaresRepository repo;

  @override
  State<SisLiminarSetoresPage> createState() => _SisLiminarSetoresPageState();
}

class _SisLiminarSetoresPageState extends State<SisLiminarSetoresPage> {
  Future<List<LiminarSetor>>? _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repo.listarSetoresLiminar(apenasAtivos: false);
  }

  Future<void> _recarregar() async {
    final f = widget.repo.listarSetoresLiminar(apenasAtivos: false);
    setState(() => _future = f);
    await f;
  }

  Future<void> _abrirEditor({LiminarSetor? existente}) async {
    final sigla = TextEditingController(text: existente?.sigla ?? '');
    final desc = TextEditingController(text: existente?.descricao ?? '');
    final comp = TextEditingController(text: existente?.competencias ?? '');
    final cat = TextEditingController(text: existente?.categoria ?? '');
    final ord = TextEditingController(
      text: existente != null ? '${existente.sortOrder}' : '0',
    );
    var ativo = existente?.ativo ?? true;
    int? pastaAssessor = existente?.assessoramentoPasta;
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existente == null ? 'Novo setor' : 'Editar setor'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: sigla,
                    decoration: const InputDecoration(
                      labelText: 'Sigla',
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.characters,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Informe a sigla.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: desc,
                    decoration: const InputDecoration(
                      labelText: 'Descrição',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Informe a descrição.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: comp,
                    decoration: const InputDecoration(
                      labelText: 'Competências',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                    maxLines: 5,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Descreva as competências (pode ser resumido).';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: cat,
                    decoration: const InputDecoration(
                      labelText: 'Categoria (opcional)',
                      border: OutlineInputBorder(),
                      hintText: 'juridico, saude_mt, interno…',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: ord,
                    decoration: const InputDecoration(
                      labelText: 'Ordem de exibição',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Informe um número.';
                      }
                      if (int.tryParse(v.trim()) == null) {
                        return 'Número inválido.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int?>(
                    initialValue: pastaAssessor,
                    decoration: const InputDecoration(
                      labelText: 'Pasta de assessoramento (opcional)',
                      helperText:
                          'Um setor por pasta (1–5). Usado nos alertas e no texto de encaminhamento.',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Nenhuma'),
                      ),
                      DropdownMenuItem(value: 1, child: Text('Pasta 1 — Medicamentos e Insumos')),
                      DropdownMenuItem(value: 2, child: Text('Pasta 2 — Procedimento')),
                      DropdownMenuItem(value: 3, child: Text('Pasta 3 — Home Care')),
                      DropdownMenuItem(value: 4, child: Text('Pasta 4 — Acolhimento')),
                      DropdownMenuItem(value: 5, child: Text('Pasta 5 — Especialidade Médica')),
                    ],
                    onChanged: (v) => setLocal(() => pastaAssessor = v),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ativo'),
                    subtitle: const Text(
                      'Setores inativos não aparecem na nova liminar.',
                    ),
                    value: ativo,
                    onChanged: (b) => setLocal(() => ativo = b),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() != true) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) {
      sigla.dispose();
      desc.dispose();
      comp.dispose();
      cat.dispose();
      ord.dispose();
      return;
    }
    try {
      final sortOrder = int.parse(ord.text.trim());
      if (existente == null) {
        await widget.repo.criarLiminarSetor(
          sigla: sigla.text,
          descricao: desc.text,
          competencias: comp.text,
          categoria: cat.text.trim().isEmpty ? null : cat.text.trim(),
          ativo: ativo,
          sortOrder: sortOrder,
          assessoramentoPasta: pastaAssessor,
        );
      } else {
        await widget.repo.atualizarLiminarSetor(
          LiminarSetor(
            id: existente.id,
            sigla: sigla.text.trim(),
            descricao: desc.text.trim(),
            competencias: comp.text.trim(),
            categoria: cat.text.trim().isEmpty ? null : cat.text.trim(),
            ativo: ativo,
            sortOrder: sortOrder,
            assessoramentoPasta: pastaAssessor,
          ),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Setor salvo.')),
        );
        _recarregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar: $e')),
        );
      }
    } finally {
      sigla.dispose();
      desc.dispose();
      comp.dispose();
      cat.dispose();
      ord.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Setores competentes'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirEditor(),
        backgroundColor: SisLiminarTheme.sidebarBg,
        icon: const Icon(Icons.add),
        label: const Text('Novo setor'),
      ),
      body: FutureBuilder<List<LiminarSetor>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Não foi possível carregar: ${snap.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final list = snap.data ?? [];
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Nenhum setor retornado. Rode a migração Supabase '
                      '(`liminar_setores`) ou cadastre pelo botão abaixo.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _abrirEditor(),
                      icon: const Icon(Icons.add),
                      label: const Text('Cadastrar setor'),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _recarregar,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final s = list[i];
                return Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    title: Text(
                      s.sigla,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: s.ativo ? null : Colors.grey,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(s.descricao),
                        if (s.categoria != null && s.categoria!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Chip(
                              label: Text(
                                s.categoria!,
                                style: const TextStyle(fontSize: 11),
                              ),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                            ),
                          ),
                        if (s.assessoramentoPasta != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Chip(
                              label: Text(
                                'Pasta ${s.assessoramentoPasta}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                              backgroundColor: Colors.indigo.shade50,
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                            ),
                          ),
                        if (!s.ativo)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'Inativo',
                              style: TextStyle(
                                color: Colors.orange.shade800,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.info_outline),
                      tooltip: 'Descrição e competências',
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          showDragHandle: true,
                          builder: (ctx) => Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.sigla,
                                    style:
                                        Theme.of(ctx).textTheme.titleLarge?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    s.descricao,
                                    style: const TextStyle(height: 1.4),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Competências',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    s.competencias.isEmpty
                                        ? '—'
                                        : s.competencias,
                                    style: const TextStyle(height: 1.45),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    onTap: () => _abrirEditor(existente: s),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
