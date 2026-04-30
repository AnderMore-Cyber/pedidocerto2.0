import 'package:flutter/material.dart';

import '../../domain/liminar_acolhimento_catalog.dart';

/// Normaliza texto para busca (minúsculas, sem acentos comuns em PT-BR).
String _normalizarBuscaAcolhimento(String raw) {
  var s = raw.toLowerCase().trim();
  const map = <String, String>{
    'á': 'a', 'à': 'a', 'ã': 'a', 'â': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'õ': 'o', 'ô': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };
  for (final e in map.entries) {
    s = s.replaceAll(e.key, e.value);
  }
  return s;
}

List<String> _tokensBusca(String query) {
  final n = _normalizarBuscaAcolhimento(query);
  if (n.isEmpty) return const [];
  return n.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
}

bool _textoContemTodosTokens(String texto, List<String> tokens) {
  if (tokens.isEmpty) return true;
  final hay = _normalizarBuscaAcolhimento(texto);
  return tokens.every(hay.contains);
}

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
  late final Map<String, ExpansibleController> _expansionControllers;
  final TextEditingController _buscaCtrl = TextEditingController();
  final FocusNode _buscaFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _sel = {};
    _expansionControllers = {
      for (final a in kLiminarAcolhimentoCatalog)
        a.titulo: ExpansibleController(),
    };
    for (final area in kLiminarAcolhimentoCatalog) {
      final prev = widget.initialSelecoes[area.titulo];
      _sel[area.titulo] = prev != null ? Set<String>.from(prev) : <String>{};
    }
    _buscaCtrl.addListener(_aoMudarBusca);
  }

  @override
  void dispose() {
    _buscaCtrl.removeListener(_aoMudarBusca);
    _buscaCtrl.dispose();
    _buscaFocus.dispose();
    for (final c in _expansionControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _aoMudarBusca() {
    setState(() {});
    final tokens = _tokensBusca(_buscaCtrl.text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (tokens.isEmpty) {
        for (final c in _expansionControllers.values) {
          c.collapse();
        }
        return;
      }
      for (final area in kLiminarAcolhimentoCatalog) {
        final c = _expansionControllers[area.titulo];
        if (c == null) continue;
        if (_areaTemCorrespondencia(area, tokens)) {
          c.expand();
        } else {
          c.collapse();
        }
      }
    });
  }

  bool _areaTemCorrespondencia(LiminarAcolhimentoArea area, List<String> tokens) {
    if (tokens.isEmpty) return true;
    if (_textoContemTodosTokens(area.titulo, tokens)) return true;
    return area.itens.any((it) => _textoContemTodosTokens(it, tokens));
  }

  List<String> _itensVisiveis(LiminarAcolhimentoArea area, List<String> tokens) {
    if (tokens.isEmpty) return area.itens;
    if (_textoContemTodosTokens(area.titulo, tokens)) return area.itens;
    return area.itens
        .where((it) => _textoContemTodosTokens(it, tokens))
        .toList();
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
    final tokens = _tokensBusca(_buscaCtrl.text);
    final areasOrdenadas = kLiminarAcolhimentoCatalog
        .where((a) => _areaTemCorrespondencia(a, tokens))
        .toList();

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
              TextField(
                controller: _buscaCtrl,
                focusNode: _buscaFocus,
                decoration: InputDecoration(
                  isDense: true,
                  hintText:
                      'Buscar por área ou subitem (ignora acentos; várias palavras reduzem o resultado)',
                  prefixIcon: const Icon(Icons.search, size: 22),
                  suffixIcon: _buscaCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpar busca',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _buscaCtrl.clear();
                            _buscaFocus.requestFocus();
                          },
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  filled: true,
                  fillColor:
                      theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.45,
                  ),
                ),
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
              ),
              if (tokens.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  areasOrdenadas.isEmpty
                      ? 'Nenhuma área ou subitem corresponde à busca. Tente termos mais amplos ou menos palavras ao mesmo tempo.'
                      : '${areasOrdenadas.length} área(s) com correspondência — abaixo só aparecem os subitens que batem com a busca (ou todos, se o título da área bater).',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: areasOrdenadas.isEmpty
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (areasOrdenadas.isEmpty && tokens.isNotEmpty)
                const SizedBox.shrink()
              else
                for (final area in areasOrdenadas)
                  _cartaoArea(area, tokens, theme),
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
          onPressed: () =>
              Navigator.of(context).pop<Map<String, Set<String>>?>(null),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _concluir,
          child: const Text('Concluir'),
        ),
      ],
    );
  }

  Widget _cartaoArea(
    LiminarAcolhimentoArea area,
    List<String> tokens,
    ThemeData theme,
  ) {
    final itens = _itensVisiveis(area, tokens);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        controller: _expansionControllers[area.titulo],
        key: PageStorageKey<String>('acol_${area.titulo}'),
        title: Text(
          area.titulo,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          tokens.isEmpty
              ? '${_sel[area.titulo]?.length ?? 0} selecionado(s)'
              : '${_sel[area.titulo]?.length ?? 0} selecionado(s) · '
                  '${itens.length} subitem(ns) correspondente(s)',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        children: [
          for (final item in itens)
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
    );
  }
}
