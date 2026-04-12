import 'package:flutter/material.dart';

import '../../domain/liminar_comarca_vara_tjmt.dart';

/// Abre lista pesquisável de varas TJMT com linhas alternadas (zebra).
///
/// A pesquisa usa **E lógico** entre palavras: todas devem aparecer em qualquer
/// parte do [LiminarVaraTjmt.nome] (ignora maiúsculas).
Future<LiminarVaraTjmt?> showLiminarVaraTjmtPickerDialog(
  BuildContext context, {
  required List<LiminarVaraTjmt> varas,
  String? selectedId,
}) {
  return showDialog<LiminarVaraTjmt>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _LiminarVaraTjmtPickerDialog(
      varas: varas,
      selectedId: selectedId,
    ),
  );
}

bool _nomeMatchesQuery(String nome, String query) {
  final tokens = query
      .toLowerCase()
      .trim()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty);
  if (tokens.isEmpty) return true;
  final hay = nome.toLowerCase();
  for (final t in tokens) {
    if (!hay.contains(t)) return false;
  }
  return true;
}

class _LiminarVaraTjmtPickerDialog extends StatefulWidget {
  const _LiminarVaraTjmtPickerDialog({
    required this.varas,
    this.selectedId,
  });

  final List<LiminarVaraTjmt> varas;
  final String? selectedId;

  @override
  State<_LiminarVaraTjmtPickerDialog> createState() =>
      _LiminarVaraTjmtPickerDialogState();
}

class _LiminarVaraTjmtPickerDialogState
    extends State<_LiminarVaraTjmtPickerDialog> {
  late final TextEditingController _query;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _query = TextEditingController();
    _query.addListener(() => setState(() => _q = _query.text));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<LiminarVaraTjmt> get _filtered => [
        for (final v in widget.varas)
          if (_nomeMatchesQuery(v.nome, _q)) v,
      ];

  Color _stripeColor(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    return index.isEven ? scheme.surface : scheme.surfaceContainerLow;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final maxH = MediaQuery.sizeOf(context).height * 0.72;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: maxH,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: Theme.of(context)
                  .colorScheme
                  .primaryContainer
                  .withValues(alpha: 0.35),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Row(
                  children: [
                    Icon(Icons.gavel_outlined,
                        color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Selecionar vara',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _query,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: 'Pesquisa',
                      hintText: 'Unidade, juiz, ato, portaria…',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _q.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpar',
                              onPressed: () {
                                _query.clear();
                                setState(() => _q = '');
                              },
                              icon: const Icon(Icons.clear),
                            ),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Várias palavras refinam a busca (todas precisam constar no texto).',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _q.trim().isEmpty
                              ? 'Nenhuma vara disponível.'
                              : 'Nenhuma unidade corresponde à pesquisa.',
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                      ),
                    )
                  : Scrollbar(
                      thumbVisibility: true,
                      child: ListView.builder(
                        padding: const EdgeInsets.only(bottom: 12),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final v = filtered[index];
                          final selected = v.id == widget.selectedId;
                          return Material(
                            color: _stripeColor(context, index),
                            child: InkWell(
                              onTap: () => Navigator.pop(context, v),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (selected)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                            right: 8, top: 2),
                                        child: Icon(
                                          Icons.check_circle,
                                          size: 20,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      ),
                                    Expanded(
                                      child: Text(
                                        v.nome,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              height: 1.35,
                                              fontWeight: selected
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                '${filtered.length} de ${widget.varas.length} unidades',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
