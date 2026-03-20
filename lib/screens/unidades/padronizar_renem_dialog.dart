import 'package:flutter/material.dart';

import '../../modules/renem/models/renem_model.dart';
import '../../modules/renem/repositories/renem_repository.dart';

/// Diálogo para escolher o item oficial da tabela RENEM (padronização manual / em lote).
Future<RenemModel?> showPadronizarRenemDialog(
  BuildContext context, {
  String? titulo,
}) {
  return showDialog<RenemModel>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _PadronizarRenemDialog(titulo: titulo),
  );
}

class _PadronizarRenemDialog extends StatefulWidget {
  const _PadronizarRenemDialog({this.titulo});

  final String? titulo;

  @override
  State<_PadronizarRenemDialog> createState() => _PadronizarRenemDialogState();
}

class _PadronizarRenemDialogState extends State<_PadronizarRenemDialog> {
  final _repo = RenemRepository();
  final _busca = TextEditingController();
  List<RenemModel> _resultados = [];
  bool _carregando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await _repo.getEquipamentos(
        termoBusca: _busca.text.trim().isEmpty ? null : _busca.text.trim(),
        limite: 80,
      );
      if (mounted) {
        setState(() {
          _resultados = list;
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titulo ?? 'Escolher item RENEM (padrão)'),
      content: SizedBox(
        width: 520,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _busca,
              decoration: InputDecoration(
                hintText: 'Código, nome ou termo da tabela RENEM…',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: _buscar,
                ),
              ),
              onSubmitted: (_) => _buscar(),
            ),
            const SizedBox(height: 8),
            if (_erro != null)
              Text(_erro!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
            Expanded(
              child: _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _resultados.isEmpty
                      ? const Center(
                          child: Text(
                            'Nenhum resultado. Ajuste a busca.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.separated(
                          itemCount: _resultados.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final r = _resultados[i];
                            final sub = [
                              if (r.definicao != null && r.definicao!.trim().isNotEmpty)
                                r.definicao!,
                              if (r.classificacao != null && r.classificacao!.trim().isNotEmpty)
                                r.classificacao!,
                            ].join(' · ');
                            return ListTile(
                              dense: true,
                              title: Text(
                                r.item ?? r.codItem,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                sub.isEmpty ? 'Cód. ${r.codItem}' : '${r.codItem} — $sub',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onTap: () => Navigator.of(context).pop(r),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
