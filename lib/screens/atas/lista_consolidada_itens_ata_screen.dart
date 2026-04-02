import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/atas/ata_credor_catalogo.dart';
import '../../modules/catmed/models/catmed_opcao_model.dart';

/// Lista única com todos os itens da ata (todos os fornecedores), ordenada pelo número na ata.
class ListaConsolidadaItensAtaScreen extends StatelessWidget {
  const ListaConsolidadaItensAtaScreen({
    super.key,
    required this.tituloAta,
    required this.credoresComItens,
  });

  final String tituloAta;
  final List<Map<String, dynamic>> credoresComItens;

  static List<Map<String, dynamic>> montarListaOrdenada(
      List<Map<String, dynamic>> credoresComItens) {
    final out = <Map<String, dynamic>>[];
    for (final c in credoresComItens) {
      final razaoBase = c['razaoSocial']?.toString() ?? '—';
      final razao = credorEhCatalogoPlaceholder(c)
          ? 'Catálogo (sem fornecedor vinculado)'
          : razaoBase;
      final itens = c['itens'] as List<dynamic>? ?? [];
      for (final raw in itens) {
        if (raw is! Map) continue;
        final i = Map<String, dynamic>.from(raw);
        i['_fornecedorRazao'] = razao;
        out.add(i);
      }
    }
    out.sort((a, b) {
      final na = a['numeroItem'] is int
          ? a['numeroItem'] as int
          : int.tryParse(a['numeroItem']?.toString() ?? '') ?? 0;
      final nb = b['numeroItem'] is int
          ? b['numeroItem'] as int
          : int.tryParse(b['numeroItem']?.toString() ?? '') ?? 0;
      return na.compareTo(nb);
    });
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final nf = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final lista = montarListaOrdenada(credoresComItens);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Itens consolidados da ata'),
      ),
      body: lista.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Nenhum item nesta ata.',
                  style: Theme.of(context).textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: lista.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      tituloAta,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  );
                }
                final item = lista[index - 1];
                final n = item['numeroItem'] is int
                    ? item['numeroItem'] as int
                    : int.tryParse(item['numeroItem']?.toString() ?? '') ?? 0;
                final desc = item['descricao']?.toString() ??
                    item['nomeItem']?.toString() ??
                    '—';
                final fornecedor =
                    item['_fornecedorRazao']?.toString() ?? '—';
                final qtd = (item['quantidade'] as num?)?.toDouble() ?? 0;
                final vUnit =
                    (item['valorUnitario'] as num?)?.toDouble() ?? 0;
                final vTotal = (item['valorTotal'] as num?)?.toDouble() ?? 0;
                final cons = item['catmedConservacaoLabel']?.toString();
                final aten = item['catmedAtencaoEspecialLabel']?.toString();
                final classe = item['catmedClasseTerapeuticaLabel']?.toString();
                final temClassif = (cons != null && cons.isNotEmpty) ||
                    (aten != null && aten.isNotEmpty) ||
                    (classe != null && classe.isNotEmpty);

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor:
                                  Theme.of(context).colorScheme.primaryContainer,
                              child: Text(
                                '$n',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    desc,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Fornecedor: $fornecedor',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Qtd: $qtd · Unit: ${nf.format(vUnit)} · Total: ${nf.format(vTotal)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (temClassif) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.teal.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.teal.shade100),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Classificações externas',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        color: Colors.teal.shade800,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(height: 6),
                                if (cons != null && cons.isNotEmpty)
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Conservação: $cons',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      if (catmedConservacaoEhTermolabil(cons))
                                        Tooltip(
                                          message: 'Termolábil',
                                          child: Icon(Icons.ac_unit,
                                              size: 16,
                                              color:
                                                  Colors.lightBlue.shade700),
                                        ),
                                    ],
                                  ),
                                if (aten != null && aten.isNotEmpty)
                                  Text(
                                    'Atenção especial: $aten',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                if (classe != null && classe.isNotEmpty)
                                  Text(
                                    'Classe terapêutica: $classe',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
