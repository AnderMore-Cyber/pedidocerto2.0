import 'package:flutter/material.dart';

/// Linha com [TextField] multilinha compacto e ação para abrir edição em tela cheia.
class ExpandableMultilineField extends StatelessWidget {
  const ExpandableMultilineField({
    super.key,
    required this.label,
    required this.controller,
    this.readOnly = false,
    this.maxLinesCompact = 4,
    this.dense = false,
  });

  final String label;
  final TextEditingController controller;
  final bool readOnly;
  final int maxLinesCompact;
  final bool dense;

  static Future<void> abrirEditorAmpliado(
    BuildContext context, {
    required String title,
    required TextEditingController controller,
    bool readOnly = false,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 560,
            height: 360,
            child: TextField(
              controller: controller,
              readOnly: readOnly,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(readOnly ? 'Fechar' : 'Concluir'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton.icon(
              onPressed: () => abrirEditorAmpliado(
                    context,
                    title: label,
                    controller: controller,
                    readOnly: readOnly,
                  ),
              icon: const Icon(Icons.open_in_full, size: 18),
              label: Text(readOnly ? 'Ampliar leitura' : 'Expandir'),
            ),
          ],
        ),
        SizedBox(height: dense ? 6 : 8),
        TextField(
          controller: controller,
          readOnly: readOnly,
          maxLines: maxLinesCompact,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            isDense: dense,
          ),
        ),
      ],
    );
  }
}
