import 'package:flutter/material.dart';

import '../../data/liminares_repository.dart';
import '../../domain/liminar_atendimento_item.dart';
import 'liminar_insumo_manual_dialog.dart';
import 'liminar_home_care_form_dialog.dart';
import 'liminar_inclusao_itens_aux.dart';

/// Seção do formulário de liminar: múltiplos itens (SIGTAP, consulta, cirurgia, fora SIGTAP).
class LiminarAtendimentoItensEditor extends StatefulWidget {
  const LiminarAtendimentoItensEditor({
    super.key,
    required this.itens,
    required this.onChanged,
    this.operadorId,
    /// Quando não nula, o modal Consulta usa esta faixa e o dropdown fica bloqueado.
    this.faixaConsultaTravada,
    /// Repositório para padronização global de insumos (tela acessível pelo fluxo de insumo).
    this.repo,
  });

  final List<LiminarAtendimentoItem> itens;
  final ValueChanged<List<LiminarAtendimentoItem>> onChanged;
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

  Future<void> _abrirMenuAdicionar() async {
    final op = await showLiminarInclusaoTipoMenuBottomSheet(context);
    if (!mounted || op == null) return;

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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Itens solicitados *',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _abrirMenuAdicionar,
              icon: const Icon(Icons.add_circle_outline, size: 20),
              label: const Text('Adicionar'),
            ),
          ],
        ),
        Text(
          'Inclua quantos forem necessários (SIGTAP, CATMED, consultas, cirurgias, acolhimento…). '
          'A tabela abaixo lista tudo em ordem de categoria (Medicamento, Procedimento, Acolhimento, etc.).',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 8),
        Container(
          constraints: _local.isEmpty
              ? null
              : const BoxConstraints(minHeight: 56, maxHeight: 400),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade400),
            borderRadius: BorderRadius.circular(8),
            color: Colors.grey.shade100,
          ),
          alignment: _local.isEmpty ? Alignment.centerLeft : Alignment.topLeft,
          child: _local.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Text(
                    'Nenhum item. Toque em Adicionar.',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final sorted = List<LiminarAtendimentoItem>.from(_local)
                      ..sort((a, b) {
                        final oa = ordemCategoriaLiminarItem(a);
                        final ob = ordemCategoriaLiminarItem(b);
                        if (oa != ob) return oa.compareTo(ob);
                        return detalheDescricaoLiminarItem(a)
                            .compareTo(detalheDescricaoLiminarItem(b));
                      });
                    final minW = constraints.maxWidth >= 480
                        ? constraints.maxWidth
                        : 480.0;
                    return Scrollbar(
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: minW),
                            child: Table(
                              border: TableBorder.all(
                                color: Colors.grey.shade400,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              columnWidths: const {
                                0: FlexColumnWidth(1.05),
                                1: FlexColumnWidth(3.2),
                                2: FixedColumnWidth(48),
                              },
                              defaultVerticalAlignment:
                                  TableCellVerticalAlignment.middle,
                              children: [
                                TableRow(
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                  ),
                                  children: [
                                    _tabelaCabecalhoCelula('Categoria'),
                                    _tabelaCabecalhoCelula('Descrição'),
                                    _tabelaCabecalhoCelula(''),
                                  ],
                                ),
                                for (final i in sorted)
                                  TableRow(
                                    children: [
                                      _tabelaCorpoCelula(
                                        Text(
                                          categoriaExibicaoLiminarItem(i),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                      _tabelaCorpoCelula(
                                        Text(
                                          detalheDescricaoLiminarItem(i),
                                          style: TextStyle(
                                            fontSize: 13,
                                            height: 1.4,
                                            color: Colors.grey.shade900,
                                          ),
                                        ),
                                      ),
                                      TableCell(
                                        child: IconButton(
                                          tooltip: 'Remover',
                                          icon: const Icon(Icons.close, size: 20),
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () {
                                            setState(() => _local.remove(i));
                                            _notify();
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  static Widget _tabelaCabecalhoCelula(String texto) {
    return TableCell(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Text(
          texto,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
            color: Colors.grey.shade900,
          ),
        ),
      ),
    );
  }

  static Widget _tabelaCorpoCelula(Widget child) {
    return TableCell(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: child,
      ),
    );
  }
}
