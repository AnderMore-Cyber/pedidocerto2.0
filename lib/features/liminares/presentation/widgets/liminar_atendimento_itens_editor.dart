import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_atendimento_item.dart';
import '../../domain/liminar_models.dart';

/// Seção do formulário de liminar: itens agrupados por pasta de assessoramento.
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

  List<LiminarAtendimentoItem> _itensDaPasta(PastaAssessoramentoRef pasta) {
    final list = _local.where((i) => pastaAssessoramentoDoItem(i) == pasta).toList();
    list.sort((a, b) {
      final oa = ordemCategoriaLiminarItem(a);
      final ob = ordemCategoriaLiminarItem(b);
      if (oa != ob) return oa.compareTo(ob);
      return detalheDescricaoLiminarItem(a).compareTo(detalheDescricaoLiminarItem(b));
    });
    return list;
  }

  Future<void> _incluirPedidoLivre(BuildContext context, int pastaNumero) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pedido nesta pasta'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Descrição do pedido',
            hintText: 'Ex.: insumo institucional, serviço específico…',
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Incluir')),
        ],
      ),
    );
    final txt = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || txt.isEmpty || !context.mounted) return;
    setState(() {
      _local.add(
        LiminarAtendimentoItem(
          id: const Uuid().v4(),
          tipo: LiminarAtendimentoTipo.procedimentoCustom,
          competenciaAtiva: true,
          pastaCompetenciaNumero: pastaNumero,
          customProcedimentoNome: txt,
        ),
      );
    });
    _notify();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final pastas = LiminarPastasCatalog.todasOrdenadas();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pedidos por pasta de assessoramento *',
          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'As cinco primeiras pastas seguem os chips de «O que se pede na liminar». '
          'Pastas adicionais (Configurações) permitem incluir pedidos por texto neste bloco.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 12),
        for (final pasta in pastas) ...[
          _PastaAssessoramentoCard(
            pasta: pasta,
            setores: widget.setores,
            setorResolvido: pasta.setorEncaminhamentoResolvido(widget.setores),
            itens: _itensDaPasta(pasta),
            onRemover: (i) {
              setState(() => _local.remove(i));
              _notify();
            },
            onIncluirPedidoLivre: pasta.numero >= 6
                ? () => _incluirPedidoLivre(context, pasta.numero)
                : null,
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
    required this.setores,
    required this.setorResolvido,
    required this.itens,
    required this.onRemover,
    this.onIncluirPedidoLivre,
  });

  final PastaAssessoramentoRef pasta;
  final List<LiminarSetor> setores;
  final String setorResolvido;
  final List<LiminarAtendimentoItem> itens;
  final void Function(LiminarAtendimentoItem) onRemover;
  final VoidCallback? onIncluirPedidoLivre;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final borda = Colors.grey.shade400;
    final isAcolhimento = pasta.numero == 4;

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
              'Pasta ${pasta.numero} · ${pasta.tituloParaExibicao(setores)}',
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
            if (onIncluirPedidoLivre != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onIncluirPedidoLivre,
                  icon: const Icon(Icons.add_circle_outline, size: 20),
                  label: const Text('Incluir pedido (texto livre) nesta pasta'),
                ),
              ),
            ],
            if (itens.isEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 8, bottom: 2),
                child: Text(
                  isAcolhimento
                      ? 'Nenhum item. Marque o chip «Acolhimento» acima e use «Editar itens de Acolhimento» para incluir subitens.'
                      : 'Nenhum item nesta pasta. Inclua pelos chips de categoria na seção acima'
                          '${onIncluirPedidoLivre != null ? ' ou pelo botão «Incluir pedido».' : '.'}',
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
