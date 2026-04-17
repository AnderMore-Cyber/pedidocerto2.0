import 'package:flutter/material.dart';

import '../../data/liminares_repository.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_atendimento_item.dart';
import '../../domain/liminar_models.dart';
import 'liminar_home_care_form_dialog.dart';
import 'liminar_inclusao_itens_aux.dart';
import 'liminar_insumo_manual_dialog.dart';

/// Seção do formulário de liminar: itens agrupados por pasta de assessoramento (1–5).
class LiminarAtendimentoItensEditor extends StatefulWidget {
  const LiminarAtendimentoItensEditor({
    super.key,
    required this.itens,
    required this.onChanged,
    required this.setores,
    this.operadorId,
    /// Quando não nula, o modal Consulta usa esta faixa e o dropdown fica bloqueado.
    this.faixaConsultaTravada,
    /// Repositório para padronização global de insumos (tela acessível pelo fluxo de insumo).
    this.repo,
  });

  final List<LiminarAtendimentoItem> itens;
  final ValueChanged<List<LiminarAtendimentoItem>> onChanged;
  final List<LiminarSetor> setores;
  final String? operadorId;
  final FaixaEtariaConsulta? faixaConsultaTravada;
  final LiminaresRepository? repo;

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

  void _adicionarItemSeNaoDuplicado(LiminarAtendimentoItem item) {
    switch (item.tipo) {
      case LiminarAtendimentoTipo.medicamentoCatmed:
        final dup = _local.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.medicamentoCatmed &&
              (i.catmedCodigoSiag ?? '') == item.catmedCodigoSiag,
        );
        if (!dup) _local.add(item);
        break;
      case LiminarAtendimentoTipo.medicamentoSigtap:
        final dup = _local.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.medicamentoSigtap &&
              (i.coProcedimento ?? '') == item.coProcedimento,
        );
        if (!dup) _local.add(item);
        break;
      case LiminarAtendimentoTipo.medicamentoManualRevisao:
        final desc = (item.catmedDescritivo ?? '').trim().toLowerCase();
        final dup = _local.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.medicamentoManualRevisao &&
              (i.catmedDescritivo ?? '').trim().toLowerCase() == desc,
        );
        if (!dup) _local.add(item);
        break;
      case LiminarAtendimentoTipo.procedimentoSigtap:
        final dup = _local.any(
          (i) =>
              i.tipo == LiminarAtendimentoTipo.procedimentoSigtap &&
              (i.coProcedimento ?? '') == item.coProcedimento,
        );
        if (!dup) _local.add(item);
        break;
      case LiminarAtendimentoTipo.insumoCatmat:
        final dup = _local.any((i) => liminarItensInsumoMesmaChave(i, item));
        if (!dup) _local.add(item);
        break;
      default:
        _local.add(item);
    }
  }

  Future<void> _processarOpcaoInclusao(String op) async {
    switch (op) {
      case 'sigtap':
        final item = await showLiminarProcedimentoSigtapInclusaoDialog(context);
        if (item != null && mounted) {
          setState(() => _adicionarItemSeNaoDuplicado(item));
          _notify();
        }
        break;
      case 'medicamento_unificado':
        final item = await showLiminarMedicamentoItemInclusaoUnificada(context);
        if (item != null && mounted) {
          setState(() => _adicionarItemSeNaoDuplicado(item));
          _notify();
        }
        break;
      case 'insumo_manual':
        final extras = _local
            .where((i) => i.tipo == LiminarAtendimentoTipo.insumoCatmat)
            .map((i) => i.catmatDescricaoItem ?? '')
            .where((s) => s.trim().isNotEmpty)
            .toList();
        final item = await showLiminarInsumoManualDialog(
          context,
          descricoesNestaLiminar: extras,
          repoParaPadronizacao: widget.repo,
        );
        if (item != null && mounted) {
          setState(() => _adicionarItemSeNaoDuplicado(item));
          _notify();
        }
        break;
      case 'home_care':
        final form = await showLiminarHomeCareFormDialog(context);
        if (form != null && mounted) {
          setState(() => _local.add(LiminarAtendimentoItem.homeCareForm(form)));
          _notify();
        }
        break;
      case 'consulta':
        final item = await showLiminarConsultaItemInclusaoDialog(
          context,
          faixaConsultaTravada: widget.faixaConsultaTravada,
        );
        if (item != null && mounted) {
          setState(() => _local.add(item));
          _notify();
        }
        break;
      case 'cirurgia':
        final item = await showLiminarCirurgiaItemInclusaoDialog(context);
        if (item != null && mounted) {
          setState(() => _local.add(item));
          _notify();
        }
        break;
      case 'custom':
        final item = await showLiminarProcedimentoCustomItemInclusaoDialog(
          context,
          operadorId: widget.operadorId,
        );
        if (item != null && mounted) {
          setState(() => _local.add(item));
          _notify();
        }
        break;
    }
  }

  Future<void> _abrirInclusaoParaPasta(PastaAssessoramento pasta) async {
    assert(pasta != PastaAssessoramento.pasta4);
    final op = await showLiminarInclusaoTipoMenuBottomSheetForPasta(context, pasta);
    if (!mounted || op == null) return;
    await _processarOpcaoInclusao(op);
  }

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
          'Use «Adicionar» nas pastas 1–3 e 5. Acolhimento (Pasta 4) só pelo chip «Acolhimento» acima.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 12),
        for (final pasta in PastaAssessoramento.values) ...[
          _PastaAssessoramentoCard(
            pasta: pasta,
            setorResolvido: pasta.setorEncaminhamentoResolvido(widget.setores),
            itens: _itensDaPasta(pasta),
            onAdicionar: pasta == PastaAssessoramento.pasta4
                ? null
                : () => _abrirInclusaoParaPasta(pasta),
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
    this.onAdicionar,
    required this.onRemover,
  });

  final PastaAssessoramento pasta;
  final String setorResolvido;
  final List<LiminarAtendimentoItem> itens;
  /// Ausente na Pasta 4 (acolhimento só via chip no formulário).
  final VoidCallback? onAdicionar;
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
        padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                    ],
                  ),
                ),
                if (onAdicionar != null)
                  TextButton.icon(
                    onPressed: onAdicionar,
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    label: const Text('Adicionar'),
                  ),
              ],
            ),
            if (itens.isEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 4, bottom: 2),
                child: Text(
                  pasta == PastaAssessoramento.pasta4
                      ? 'Nenhum item. Marque o chip «Acolhimento» acima e use «Editar itens de Acolhimento» para incluir subitens.'
                      : 'Nenhum item nesta pasta.',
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
