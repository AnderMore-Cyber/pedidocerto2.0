import 'package:flutter/material.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_nova_liminar_dialog.dart';
import '../sis_liminar_theme.dart';

class SisLiminarListaPage extends StatefulWidget {
  const SisLiminarListaPage({
    super.key,
    required this.repo,
    this.usuarioLogado,
    required this.onAbrirLiminar,
  });

  final LiminaresRepository repo;
  final UsuarioModel? usuarioLogado;
  final void Function(String liminarId) onAbrirLiminar;

  @override
  State<SisLiminarListaPage> createState() => _SisLiminarListaPageState();
}

class _SisLiminarListaPageState extends State<SisLiminarListaPage> {
  final _busca = TextEditingController();
  final Set<StatusLiminar> _statusSel = {};
  String? _comarca;
  String? _assessor;
  String? _prioridade;
  int _page = 0;
  final _pageSize = 50;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  FiltroLiminaresDto _filtro() {
    return FiltroLiminaresDto(
      status: _statusSel.isEmpty ? [] : _statusSel.toList(),
      comarcas: _comarca != null && _comarca!.isNotEmpty ? [_comarca!] : [],
      assessorId: _assessor,
      prioridades: _prioridade == null
          ? []
          : [
              PrioridadeLiminar.values.firstWhere(
                  (e) => e.dbValue == _prioridade,
                  orElse: () => PrioridadeLiminar.eletivo)
            ],
      buscaTexto: _busca.text,
      page: _page,
      pageSize: _pageSize,
      sortColumn: 'prazo',
      sortAsc: true,
    );
  }

  Future<void> _confirmarExcluirLiminar(Liminar l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir liminar'),
        content: Text(
          'Excluir permanentemente o processo ${l.processoSigadoc} (${l.nomePaciente})?\n\n'
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.repo.excluirLiminar(l.id);
      if (!mounted) return;
      final restante = widget.repo.getLiminares(_filtro());
      if (restante.items.isEmpty && _page > 0) {
        setState(() => _page--);
      } else {
        setState(() {});
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Liminar excluída.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao excluir: $e')),
      );
    }
  }

  Future<void> _abrirNovaLiminar() async {
    await showNovaLiminarDialog(
      context,
      repo: widget.repo,
      usuarioLogado: widget.usuarioLogado,
      onCadastrado: () {
        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Liminar cadastrada com sucesso.')),
        );
      },
      onAbrirLiminarExistente: widget.onAbrirLiminar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.repo.getLiminares(_filtro());
    final comarcas = widget.repo.comarcasDistintas;
    final assessores = widget.repo.assessoresDistintos;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            elevation: 1,
            child: ExpansionTile(
              title: const Text('Filtros avançados',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final s in StatusLiminar.values)
                            FilterChip(
                              label: Text(s.labelPt),
                              selected: _statusSel.contains(s),
                              onSelected: (v) => setState(() {
                                if (v) {
                                  _statusSel.add(s);
                                } else {
                                  _statusSel.remove(s);
                                }
                                _page = 0;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, c) {
                          return Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              SizedBox(
                                width: c.maxWidth > 500 ? 200 : double.infinity,
                                child: DropdownButtonFormField<String?>(
                                  initialValue: _comarca,
                                  decoration: const InputDecoration(
                                      labelText: 'Comarca',
                                      border: OutlineInputBorder()),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                        value: null, child: Text('Todas')),
                                    ...comarcas.map((e) =>
                                        DropdownMenuItem<String?>(
                                            value: e, child: Text(e))),
                                  ],
                                  onChanged: (v) => setState(() {
                                    _comarca = v;
                                    _page = 0;
                                  }),
                                ),
                              ),
                              SizedBox(
                                width: c.maxWidth > 500 ? 220 : double.infinity,
                                child: DropdownButtonFormField<String?>(
                                  initialValue: _assessor,
                                  decoration: const InputDecoration(
                                      labelText: 'Assessor',
                                      border: OutlineInputBorder()),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                        value: null, child: Text('Todos')),
                                    ...assessores.map((e) =>
                                        DropdownMenuItem<String?>(
                                            value: e.$1, child: Text(e.$2))),
                                  ],
                                  onChanged: (v) => setState(() {
                                    _assessor = v;
                                    _page = 0;
                                  }),
                                ),
                              ),
                              SizedBox(
                                width: c.maxWidth > 500 ? 180 : double.infinity,
                                child: DropdownButtonFormField<String?>(
                                  initialValue: _prioridade,
                                  decoration: const InputDecoration(
                                      labelText: 'Prioridade',
                                      border: OutlineInputBorder()),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                        value: null, child: Text('Todas')),
                                    ...PrioridadeLiminar.values.map(
                                      (p) => DropdownMenuItem<String?>(
                                          value: p.dbValue,
                                          child: Text(p.labelPt)),
                                    ),
                                  ],
                                  onChanged: (v) => setState(() {
                                    _prioridade = v;
                                    _page = 0;
                                  }),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _busca,
            decoration: InputDecoration(
              hintText: 'Buscar paciente, SIGADOC, processo judicial…',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  _busca.clear();
                  setState(() => _page = 0);
                },
              ),
            ),
            onSubmitted: (_) => setState(() => _page = 0),
            onChanged: (_) => setState(() => _page = 0),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth < 720) {
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: res.items.length,
                  itemBuilder: (context, i) {
                    final l = res.items[i];
                    return Card(
                      child: ListTile(
                        title: Text(l.processoSigadoc,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${l.nomePaciente}'
                          '${l.sexoPaciente == 'M' || l.sexoPaciente == 'F' ? ' · ${l.sexoPaciente == 'M' ? 'Masculino' : 'Feminino'}' : ''}'
                          '\n${l.comarca} · ${l.status.labelPt}',
                        ),
                        isThreeLine: true,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(Icons.delete_outline, color: Colors.red.shade700),
                              tooltip: 'Excluir',
                              onPressed: () => _confirmarExcluirLiminar(l),
                            ),
                            IconButton(
                              icon: const Icon(Icons.chevron_right),
                              tooltip: 'Abrir',
                              onPressed: () => widget.onAbrirLiminar(l.id),
                            ),
                          ],
                        ),
                        onTap: () => widget.onAbrirLiminar(l.id),
                      ),
                    );
                  },
                );
              }
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: c.maxWidth - 32),
                  child: DataTable(
                    headingRowColor:
                        WidgetStateProperty.all(Colors.grey.shade100),
                    columns: const [
                      DataColumn(label: Text('SIGADOC')),
                      DataColumn(label: Text('Paciente')),
                      DataColumn(label: Text('Comarca')),
                      DataColumn(label: Text('Prazo')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Assessor')),
                      DataColumn(label: Text('Ações')),
                    ],
                    rows: [
                      for (final l in res.items)
                        DataRow(
                          cells: [
                            DataCell(TextButton(
                                onPressed: () => widget.onAbrirLiminar(l.id),
                                child: Text(l.processoSigadoc))),
                            DataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(l.nomePaciente),
                                  if (l.sexoPaciente == 'M' || l.sexoPaciente == 'F')
                                    Text(
                                      l.sexoPaciente == 'M' ? 'Masculino' : 'Feminino',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            DataCell(Text(l.comarca)),
                            DataCell(Text(l.prazoFinal
                                    ?.toIso8601String()
                                    .split('T')
                                    .first ??
                                '—')),
                            DataCell(Text(l.status.labelPt)),
                            DataCell(Text(l.assessorJuridicoNome)),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.visibility, size: 20),
                                    tooltip: 'Abrir',
                                    onPressed: () => widget.onAbrirLiminar(l.id),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 20),
                                    tooltip: 'Editar',
                                    onPressed: () {},
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.delete_outline, size: 20, color: Colors.red.shade700),
                                    tooltip: 'Excluir',
                                    onPressed: () => _confirmarExcluirLiminar(l),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Text('Total: ${res.total} · Página ${_page + 1}'),
              const Spacer(),
              TextButton(
                onPressed: _page > 0 ? () => setState(() => _page--) : null,
                child: const Text('Anterior'),
              ),
              TextButton(
                onPressed: (_page + 1) * _pageSize < res.total
                    ? () => setState(() => _page++)
                    : null,
                child: const Text('Próxima'),
              ),
            ],
          ),
        ),
      ],
    ),
        ),
        Positioned(
          right: 20,
          bottom: 72,
          child: FloatingActionButton.extended(
            onPressed: _abrirNovaLiminar,
            backgroundColor: SisLiminarTheme.sidebarBg,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Nova liminar'),
          ),
        ),
      ],
    );
  }
}
