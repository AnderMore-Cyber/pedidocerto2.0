import 'dart:async';

import 'package:flutter/material.dart';

import 'fluxo_models.dart';
import 'fluxo_setor_pasta_repository.dart';

class FluxoPastaForDropdown {
  FluxoPastaForDropdown({required this.id, required this.rotulo});
  final String id;
  final String rotulo;
}

/// Diálogo «Editar nó»: sigla, rótulo, forma, descrição (texto ou checklist), pasta.
Future<bool> showFluxoNodoEditDialog(
  BuildContext context, {
  required FluxoNodo n,
  required FluxoSetorPastaRepository setorPasta,
  VoidCallback? onQuererGerirPastas,
}) async {
  final out = await showDialog<bool>(
    context: context,
    builder: (ctx) => _FluxoNodoEditContent(
      n: n,
      setorPasta: setorPasta,
      onQuererGerirPastas: onQuererGerirPastas,
    ),
  );
  return out == true;
}

class _FluxoNodoEditContent extends StatefulWidget {
  const _FluxoNodoEditContent({
    required this.n,
    required this.setorPasta,
    this.onQuererGerirPastas,
  });

  final FluxoNodo n;
  final FluxoSetorPastaRepository setorPasta;
  final VoidCallback? onQuererGerirPastas;

  @override
  State<_FluxoNodoEditContent> createState() => _FluxoNodoEditContentState();
}

class _FluxoNodoEditContentState extends State<_FluxoNodoEditContent> {
  late final TextEditingController _sigla;
  late final TextEditingController _rotulo;
  late final TextEditingController _descTexto;
  late FluxoNodoForma _forma;
  late FluxoDescricaoModo _descModo;
  final List<FluxoCheckItem> _checkItens = [];
  final List<TextEditingController> _checkCtrl = [];
  String? _pastaId;
  bool _loadPastas = true;
  List<FluxoPastaForDropdown> _opcoesPasta = [];

  @override
  void initState() {
    super.initState();
    final n0 = widget.n;
    _sigla = TextEditingController(text: n0.sigla);
    _rotulo = TextEditingController(text: n0.rotulo ?? '');
    _descTexto = TextEditingController(text: n0.descricaoTexto ?? '');
    _forma = n0.forma;
    _descModo = n0.descricaoModo;
    _pastaId = n0.pastaRefId;
    for (final c in n0.checklist) {
      _checkItens.add(FluxoCheckItem(texto: c.texto, concluido: c.concluido));
      _checkCtrl.add(TextEditingController(text: c.texto));
    }
    if (_checkItens.isEmpty && _descModo == FluxoDescricaoModo.checklist) {
      _incluirLinhaCheck();
      _incluirLinhaCheck();
    }
    unawaited(_carregarPastas());
  }

  void _incluirLinhaCheck() {
    _checkItens.add(FluxoCheckItem());
    _checkCtrl.add(TextEditingController());
  }

  void _removerLinhaCheck(int i) {
    if (i < 0 || i >= _checkItens.length) return;
    _checkCtrl[i].dispose();
    _checkCtrl.removeAt(i);
    _checkItens.removeAt(i);
  }

  Future<void> _carregarPastas() async {
    if (!mounted) return;
    setState(() => _loadPastas = true);
    final setores = await widget.setorPasta.listarSetores();
    final op = <FluxoPastaForDropdown>[];
    for (final s in setores) {
      final pastas = await widget.setorPasta.listarPastasDoSetor(s.id);
      for (final p in pastas) {
        op.add(
            FluxoPastaForDropdown(id: p.id, rotulo: '${s.nome} / ${p.nome}'));
      }
    }
    if (mounted) {
      setState(() {
        _opcoesPasta = op;
        _loadPastas = false;
      });
    }
  }

  @override
  void dispose() {
    _sigla.dispose();
    _rotulo.dispose();
    _descTexto.dispose();
    for (final c in _checkCtrl) {
      c.dispose();
    }
    super.dispose();
  }

  void _aplicarNoNodo() {
    final n = widget.n;
    n.sigla = _sigla.text.trim().isEmpty ? '—' : _sigla.text.trim();
    n.rotulo = _rotulo.text.trim().isEmpty ? null : _rotulo.text.trim();
    n.forma = _forma;
    n.descricaoModo = _descModo;
    n.descricaoTexto =
        _descModo == FluxoDescricaoModo.textoLivre ? _descTexto.text : null;
    n.pastaRefId = _forma == FluxoNodoForma.pasta ? _pastaId : null;
    n.checklist.clear();
    if (_descModo == FluxoDescricaoModo.checklist) {
      for (var i = 0; i < _checkItens.length; i++) {
        final t = _checkCtrl[i].text.trim();
        if (t.isEmpty) continue;
        n.checklist
            .add(FluxoCheckItem(texto: t, concluido: _checkItens[i].concluido));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar nó'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<FluxoNodoForma>(
                initialValue: _forma,
                decoration: const InputDecoration(
                  labelText: 'Tipo do nó',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                      value: FluxoNodoForma.retangulo,
                      child: Text('Retângulo (caixa)')),
                  DropdownMenuItem(
                      value: FluxoNodoForma.inicio,
                      child: Text('Início — bola verde')),
                  DropdownMenuItem(
                      value: FluxoNodoForma.fim,
                      child: Text('Fim — bola vermelha')),
                  DropdownMenuItem(
                    value: FluxoNodoForma.decisao,
                    child: Text('Decisão — losango (use ligações Sim / Não)'),
                  ),
                  DropdownMenuItem(
                      value: FluxoNodoForma.pasta,
                      child: Text('Pasta (referência guardada no banco)')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _forma = v);
                },
              ),
              const SizedBox(height: 10),
              if (_forma == FluxoNodoForma.pasta) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _loadPastas
                          ? const Padding(
                              padding: EdgeInsets.all(8),
                              child: LinearProgressIndicator(),
                            )
                          : DropdownButtonFormField<String?>(
                              initialValue: _pastaId,
                              decoration: const InputDecoration(
                                labelText: 'Pasta cadastrada',
                                border: OutlineInputBorder(),
                              ),
                              isExpanded: true,
                              items: [
                                const DropdownMenuItem<String?>(
                                    value: null, child: Text('— nenhum —')),
                                for (final o in _opcoesPasta)
                                  DropdownMenuItem<String?>(
                                    value: o.id,
                                    child: Text(o.rotulo,
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 2),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _pastaId = v),
                            ),
                    ),
                    if (widget.onQuererGerirPastas != null)
                      IconButton(
                        tooltip: 'Cadastrar setores e pastas',
                        onPressed: () {
                          widget.onQuererGerirPastas?.call();
                          unawaited(_carregarPastas());
                        },
                        icon: const Icon(Icons.folder_shared_outlined),
                      ),
                  ],
                ),
                if (_opcoesPasta.isEmpty && !_loadPastas)
                  Text(
                    'Ainda sem pastas. No menu do fluxo (ícone de pastas) cadastre setores e pastas.',
                    style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.outline),
                  ),
                const SizedBox(height: 8),
              ],
              TextField(
                controller: _sigla,
                decoration: const InputDecoration(
                    labelText: 'Sigla', border: OutlineInputBorder()),
                maxLength: 8,
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _rotulo,
                decoration: const InputDecoration(
                  labelText: 'Rótulo (opcional, acima do nó)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              const Text('Descrição',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              RadioListTile<FluxoDescricaoModo>(
                title: const Text('Sem descrição extra'),
                value: FluxoDescricaoModo.nenhum,
                groupValue: _descModo,
                onChanged: (v) {
                  if (v != null) setState(() => _descModo = v);
                },
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
              RadioListTile<FluxoDescricaoModo>(
                title: const Text('Texto longo'),
                value: FluxoDescricaoModo.textoLivre,
                groupValue: _descModo,
                onChanged: (v) {
                  if (v != null) setState(() => _descModo = v);
                },
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
              RadioListTile<FluxoDescricaoModo>(
                title: const Text('Enumeração com itens a marcar'),
                value: FluxoDescricaoModo.checklist,
                groupValue: _descModo,
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _descModo = v;
                    if (_descModo == FluxoDescricaoModo.checklist &&
                        _checkItens.isEmpty) {
                      _incluirLinhaCheck();
                      _incluirLinhaCheck();
                    }
                  });
                },
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
              if (_descModo == FluxoDescricaoModo.textoLivre) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _descTexto,
                  minLines: 3,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Texto longo',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              if (_descModo == FluxoDescricaoModo.checklist) ...[
                const SizedBox(height: 8),
                for (var i = 0; i < _checkItens.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Checkbox(
                          value: _checkItens[i].concluido,
                          onChanged: (v) {
                            setState(
                                () => _checkItens[i].concluido = v ?? false);
                          },
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _checkCtrl[i],
                          decoration: const InputDecoration(
                            labelText: 'Item',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline, size: 20),
                        onPressed: _checkItens.length <= 1
                            ? null
                            : () {
                                setState(() => _removerLinhaCheck(i));
                              },
                      ),
                    ],
                  ),
                ],
                TextButton.icon(
                  onPressed: () {
                    setState(_incluirLinhaCheck);
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Item'),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            _aplicarNoNodo();
            Navigator.pop(context, true);
          },
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
