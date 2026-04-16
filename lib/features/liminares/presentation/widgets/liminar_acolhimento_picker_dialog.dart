import 'package:flutter/material.dart';

import '../../domain/liminar_acolhimento_catalog.dart';

/// Seleção hierárquica: área de acolhimento → múltiplos subitens (várias áreas permitidas).
Future<Map<String, Set<String>>?> showLiminarAcolhimentoPickerDialog(
  BuildContext context, {
  Map<String, Set<String>> initialSelecoes = const {},
}) {
  return showDialog<Map<String, Set<String>>>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _LiminarAcolhimentoPickerDialog(
      initialSelecoes: initialSelecoes,
    ),
  );
}

class _LiminarAcolhimentoPickerDialog extends StatefulWidget {
  const _LiminarAcolhimentoPickerDialog({
    required this.initialSelecoes,
  });

  final Map<String, Set<String>> initialSelecoes;

  @override
  State<_LiminarAcolhimentoPickerDialog> createState() =>
      _LiminarAcolhimentoPickerDialogState();
}

class _LiminarAcolhimentoPickerDialogState
    extends State<_LiminarAcolhimentoPickerDialog> {
  late Map<String, Set<String>> _sel;

  @override
  void initState() {
    super.initState();
    _sel = {};
    for (final area in kLiminarAcolhimentoCatalog) {
      final prev = widget.initialSelecoes[area.titulo];
      _sel[area.titulo] = prev != null ? Set<String>.from(prev) : <String>{};
    }
  }

  void _limparTudo() {
    setState(() {
      for (final k in _sel.keys.toList()) {
        _sel[k] = {};
      }
    });
  }

  void _toggle(String areaTitulo, String item, bool? v) {
    if (v != true) {
      setState(() => _sel[areaTitulo]?.remove(item));
    } else {
      setState(() {
        _sel.putIfAbsent(areaTitulo, () => <String>{});
        _sel[areaTitulo]!.add(item);
      });
    }
  }

  void _concluir() {
    final n = contarItensAcolhimento(_sel);
    if (n == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Marque ao menos um subitem em uma ou mais áreas de Acolhimento.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pop(
      _sel.map((k, v) => MapEntry(k, Set<String>.from(v))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      titlePadding: EdgeInsets.zero,
      title: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
        child: Text(
          'Acolhimento',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.onPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Expanda cada área e marque os itens aplicáveis. Você pode combinar '
                'várias áreas e vários itens.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
              ),
              const SizedBox(height: 12),
              for (final area in kLiminarAcolhimentoCatalog)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    key: PageStorageKey<String>(area.titulo),
                    title: Text(
                      area.titulo,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${_sel[area.titulo]?.length ?? 0} selecionado(s)',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                    children: [
                      for (final item in area.itens)
                        CheckboxListTile(
                          dense: true,
                          value: _sel[area.titulo]?.contains(item) ?? false,
                          onChanged: (v) => _toggle(area.titulo, item, v),
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            item,
                            style: const TextStyle(fontSize: 13, height: 1.35),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _limparTudo,
          child: const Text('Limpar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop<Map<String, Set<String>>?>(null),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _concluir,
          child: const Text('Concluir'),
        ),
      ],
    );
  }
}
