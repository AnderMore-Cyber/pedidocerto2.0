import 'package:flutter/material.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../widgets/constrained_content.dart';
import 'ses_layout/projeto_workspace_screen.dart';

/// Listagem de projetos com filtros (tipo, status, nome).
class ProjetosListagemScreen extends StatefulWidget {
  const ProjetosListagemScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<ProjetosListagemScreen> createState() => _ProjetosListagemScreenState();
}

class _ProjetosListagemScreenState extends State<ProjetosListagemScreen> {
  final _repo = GestaoProjetosRepository();
  final _busca = TextEditingController();

  List<ProjectModel> _lista = [];
  bool _carregando = true;
  String? _erro;

  TipoProjetoPublico? _filtroTipo;
  StatusProjetoPublico? _filtroStatus;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await _repo.listarProjetos(
        tipoProjeto: _filtroTipo?.dbValue,
        status: _filtroStatus,
        buscaNome: _busca.text.trim().isEmpty ? null : _busca.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _lista = list;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.toString();
        _carregando = false;
      });
    }
  }

  String _tipoLabel(String? t) {
    final e = TipoProjetoPublico.fromDb(t);
    return e == null ? (t ?? '—') : TipoProjetoPublico.label(e);
  }

  @override
  Widget build(BuildContext context) {
    final conteudo = Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: ConstrainedContent(
              maxWidth: 900,
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    child: TextField(
                      controller: _busca,
                      decoration: const InputDecoration(
                        labelText: 'Nome',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _carregar(),
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: DropdownButtonFormField<TipoProjetoPublico?>(
                      decoration: const InputDecoration(
                        labelText: 'Tipo',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      initialValue: _filtroTipo,
                      items: [
                        const DropdownMenuItem<TipoProjetoPublico?>(value: null, child: Text('Todos')),
                        ...TipoProjetoPublico.values.map(
                          (t) => DropdownMenuItem(value: t, child: Text(TipoProjetoPublico.label(t))),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _filtroTipo = v);
                        _carregar();
                      },
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<StatusProjetoPublico?>(
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      initialValue: _filtroStatus,
                      items: [
                        const DropdownMenuItem<StatusProjetoPublico?>(value: null, child: Text('Todos')),
                        ...StatusProjetoPublico.values.map(
                          (s) =>
                              DropdownMenuItem(value: s, child: Text(StatusProjetoPublico.labelPt(s))),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _filtroStatus = v);
                        _carregar();
                      },
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _carregar,
                    icon: const Icon(Icons.filter_alt_outlined, size: 18),
                    label: const Text('Aplicar'),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _carregando
                ? const Center(child: CircularProgressIndicator())
                : _erro != null
                    ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_erro!)))
                    : _lista.isEmpty
                        ? const Center(child: Text('Nenhum projeto encontrado.'))
                        : ConstrainedContent(
                            maxWidth: 900,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                              itemCount: _lista.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, i) {
                                final p = _lista[i];
                                return ListTile(
                                  title: Text(p.nome, overflow: TextOverflow.ellipsis),
                                  subtitle: Text(
                                    '${p.dataInicio.toIso8601String().split('T').first} → '
                                    '${p.dataFim.toIso8601String().split('T').first} · '
                                    '${StatusProjetoPublico.labelPt(p.status)} · ${_tipoLabel(p.tipoProjeto)}',
                                    maxLines: 2,
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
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
      );

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    onPressed: _carregar,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Atualizar',
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: conteudo),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Projetos (lista)'),
        actions: [
          IconButton(onPressed: _carregar, icon: const Icon(Icons.refresh), tooltip: 'Atualizar'),
        ],
      ),
      body: conteudo,
    );
  }
}
