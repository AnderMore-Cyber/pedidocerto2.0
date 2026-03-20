import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../modules/renem/models/renem_model.dart';
import '../modules/renem/repositories/renem_repository.dart';

/// Expande termos de busca com sinônimos/relacionados para busca avançada RENEM.
String expandirTermosBuscaRenem(String texto) {
  if (texto.trim().isEmpty) return texto;
  final termos = texto.trim().toLowerCase().split(RegExp(r'\s+'));
  const sinonimos = {
    'fawler': ['hospitalar', 'elétrica', 'mecânica'],
    'hospitalar': ['fawler', 'leito'],
    'cama': ['leito'],
    'leito': ['cama', 'hospitalar'],
    'elétrica': ['fawler', 'elétrico'],
    'mecânica': ['fawler', 'mecânico'],
    'monitor': ['monitorização', 'cardíaco'],
    'ventilador': ['respirador', 'ventilação'],
    'bomba': ['infusão', 'seringa'],
  };
  final expandido = <String>{...termos};
  for (final t in termos) {
    final key = t.length > 2 ? t : null;
    if (key != null && sinonimos.containsKey(key)) {
      expandido.addAll(sinonimos[key]!);
    }
  }
  return [...termos, ...expandido.difference(termos.toSet())].join(' ');
}

/// Abre o diálogo de busca e retorna o equipamento RENEM selecionado ou null.
Future<RenemModel?> showRenemEquipamentoSearchDialog(
  BuildContext context, {
  required RenemRepository repo,
}) {
  return showDialog<RenemModel>(
    context: context,
    barrierDismissible: false,
    builder: (context) => RenemEquipamentoSearchDialog(
      repo: repo,
      onSelected: (r) => Navigator.of(context).pop(r),
      onCancel: () => Navigator.of(context).pop(),
    ),
  );
}

/// Diálogo para buscar e selecionar um equipamento RENEM.
class RenemEquipamentoSearchDialog extends StatefulWidget {
  const RenemEquipamentoSearchDialog({
    super.key,
    required this.repo,
    required this.onSelected,
    required this.onCancel,
  });

  final RenemRepository repo;
  final void Function(RenemModel) onSelected;
  final VoidCallback onCancel;

  @override
  State<RenemEquipamentoSearchDialog> createState() =>
      _RenemEquipamentoSearchDialogState();
}

class _RenemEquipamentoSearchDialogState
    extends State<RenemEquipamentoSearchDialog> {
  final _busca = TextEditingController();
  List<RenemModel> _resultados = [];
  bool _carregando = false;
  bool _jaBuscou = false;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final texto = _busca.text.trim();
    if (texto.isEmpty) {
      setState(() {
        _resultados = [];
        _carregando = false;
        _jaBuscou = false;
      });
      return;
    }
    setState(() => _carregando = true);
    try {
      final termoBusca = expandirTermosBuscaRenem(texto);
      final list = await widget.repo.getEquipamentos(
        termoBusca: termoBusca,
        limite: 50,
      );
      if (mounted) {
        setState(() {
          _resultados = list;
          _carregando = false;
          _jaBuscou = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _carregando = false;
          _jaBuscou = true;
          _resultados = [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final nf = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 500),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _busca,
                      decoration: const InputDecoration(
                        labelText: 'Buscar equipamento RENEM',
                        border: OutlineInputBorder(),
                        hintText:
                            'Ex.: cama fawler (busca cama hospitalar também)',
                        helperText: 'Busca avançada: inclui termos relacionados.',
                      ),
                      onSubmitted: (_) => _buscar(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.search),
                    onPressed: _carregando ? null : _buscar,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _resultados.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _jaBuscou
                                  ? 'Nenhum equipamento encontrado para "${_busca.text.trim()}".\nTente outro termo (ex.: cama, monitor, ventilador).'
                                  : 'Digite um termo e aguarde ou clique na lupa para buscar (ex.: cama, fawler).',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: _resultados.length,
                          itemBuilder: (context, i) {
                            final r = _resultados[i];
                            return ListTile(
                              title: Text(r.item ?? r.codItem),
                              subtitle: Text(
                                [
                                  r.codItem,
                                  if (r.valorSugerido != null)
                                    nf.format(r.valorSugerido!),
                                ].join(' · '),
                              ),
                              onTap: () => widget.onSelected(r),
                            );
                          },
                        ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextButton(
                onPressed: widget.onCancel,
                child: const Text('Cancelar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
