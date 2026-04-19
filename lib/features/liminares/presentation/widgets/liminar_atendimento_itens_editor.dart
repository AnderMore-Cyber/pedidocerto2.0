import 'package:flutter/material.dart';

import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_atendimento_item.dart';
import '../../domain/liminar_models.dart';

/// Seção do formulário de liminar: itens agrupados por pasta de assessoramento (1–5).
class LiminarAtendimentoItensEditor extends StatefulWidget {
  const LiminarAtendimentoItensEditor({
    super.key,
    required this.itens,
    required this.onChanged,
    required this.setores,
  });

  final List<LiminarAtendimentoItem> itens;
  final ValueChanged<List<LiminarAtendimentoItem>> onChanged;
  final List<LiminarSetor> setores;

  @override
  State<LiminarAtendimentoItensEditor> createState() => _LiminarAtendimentoItensEditorState();
}

class _LiminarAtendimentoItensEditorState extends State<LiminarAtendimentoItensEditor> {
  late List<LiminarAtendimentoItem> _local;

  /// O pai pode mutar a mesma instância de lista (ex.: chip «Procedimento» + SIGTAP).
  /// Comparar só a referência falha; alinhamos por ordem e [LiminarAtendimentoItem.id].
  static bool _mesmaSequenciaItens(
    List<LiminarAtendimentoItem> a,
    List<LiminarAtendimentoItem> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _local = List.from(widget.itens);
  }

  @override
  void didUpdateWidget(covariant LiminarAtendimentoItensEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_mesmaSequenciaItens(_local, widget.itens)) {
      _local = List.from(widget.itens);
    }
  }

  void _notify() => widget.onChanged(List.from(_local));

  List<LiminarAtendimentoItem> _itensDaPasta(PastaAssessoramento pasta) {
    final list = _local.where((i) => pastaAssessoramentoDoItem(i) == pasta).toList();
    list.sort((a, b) {
      final oa = ordemCategoriaLiminarItem(a);
      final ob = ordemCategoriaLiminarItem(b);
      if (oa != ob) return oa.compareTo(ob);
      return detalheDescricaoLiminarItem(a).compareTo(detalheDescricaoLiminarItem(b));
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pedidos por pasta de assessoramento *',
          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Cada pasta corresponde ao setor de referência no encaminhamento. '
          'Inclua itens pelos chips da seção «O que se pede na liminar» acima (Medicamento, Procedimento, Busca por leito, '
          'Transferência hospitalar, Home Care, Especialidade Médica). Acolhimento (Pasta 4): chip «Acolhimento» e «Editar itens de Acolhimento».',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 12),
        for (final pasta in PastaAssessoramento.values) ...[
          _PastaAssessoramentoCard(
            pasta: pasta,
            setorResolvido: pasta.setorEncaminhamentoResolvido(widget.setores),
            itens: _itensDaPasta(pasta),
            onRemover: (i) {
              setState(() => _local.remove(i));
              _notify();
            },
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _PastaAssessoramentoCard extends StatelessWidget {
  const _PastaAssessoramentoCard({
    required this.pasta,
    required this.setorResolvido,
    required this.itens,
    required this.onRemover,
  });

  final PastaAssessoramento pasta;
  final String setorResolvido;
  final List<LiminarAtendimentoItem> itens;
  final void Function(LiminarAtendimentoItem) onRemover;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final borda = Colors.grey.shade400;

    return Material(
      color: Colors.grey.shade50,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: borda),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pasta ${pasta.numero} · ${pasta.tituloAmigavel}',
              style: tema.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Ref. encaminhamento: $setorResolvido',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade800),
            ),
            if (itens.isEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 8, bottom: 2),
                child: Text(
                  pasta == PastaAssessoramento.pasta4
                      ? 'Nenhum item. Marque o chip «Acolhimento» acima e use «Editar itens de Acolhimento» para incluir subitens.'
                      : 'Nenhum item nesta pasta. Inclua pelos chips de categoria na seção acima.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              )
            else
              ...itens.map(
                (i) => ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(
                    detalheDescricaoLiminarItem(i),
                    style: TextStyle(fontSize: 13, height: 1.35, color: Colors.grey.shade900),
                  ),
                  subtitle: Text(
                    categoriaExibicaoLiminarItem(i),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Remover',
                    icon: const Icon(Icons.close, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onRemover(i),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
