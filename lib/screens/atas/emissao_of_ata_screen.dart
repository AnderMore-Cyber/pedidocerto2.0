import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/atas/models/ata_model.dart';
import '../../modules/atas/models/ordem_fornecimento_model.dart';
import '../../modules/atas/repositories/ata_repository.dart';
import '../../modules/atas/repositories/ordem_fornecimento_repository.dart';
import '../../modules/atas/services/arp_of_regras_service.dart';

class EmissaoOfAtaScreen extends StatefulWidget {
  const EmissaoOfAtaScreen({super.key, required this.ata});

  final AtaModel ata;

  @override
  State<EmissaoOfAtaScreen> createState() => _EmissaoOfAtaScreenState();
}

class _EmissaoOfAtaScreenState extends State<EmissaoOfAtaScreen> {
  final _ataRepo = AtaRepository();
  final _ofRepo = OrdemFornecimentoRepository();
  final _numeroController = TextEditingController();
  final _empenhoController = TextEditingController();
  final _fmtMoeda =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 2);

  bool _carregando = true;
  DateTime? _dataLimite;
  String? _credorSelecionadoId;
  List<Map<String, dynamic>> _credores = [];
  Map<String, double> _qtdJaEntreguePorItem = {};
  final Map<String, TextEditingController> _qtdControllerPorItem = {};

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _numeroController.dispose();
    _empenhoController.dispose();
    for (final c in _qtdControllerPorItem.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    final ataId = widget.ata.id;
    if (ataId == null) return;
    final credores = await _ataRepo.getCredoresComItens(ataId);
    final entregue = await _ofRepo.getQuantidadeJaEntreguePorProdutoAta(ataId);
    if (!mounted) return;
    setState(() {
      _credores = credores;
      _qtdJaEntreguePorItem = entregue;
      _credorSelecionadoId =
          credores.isNotEmpty ? credores.first['id'] as String? : null;
      _carregando = false;
    });
  }

  List<Map<String, dynamic>> get _itensCredorSelecionado {
    final credor = _credores.firstWhere(
      (c) => c['id'] == _credorSelecionadoId,
      orElse: () => <String, dynamic>{},
    );
    final itens = (credor['itens'] as List?) ?? const [];
    return itens
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  Future<void> _emitir() async {
    final ataId = widget.ata.id;
    if (ataId == null) return;
    if (_numeroController.text.trim().isEmpty) {
      _snack('Informe o número da OF.');
      return;
    }
    final itensSelecionados = <OrdemFornecimentoItemModel>[];
    for (final item in _itensCredorSelecionado) {
      final itemId = item['id']?.toString();
      if (itemId == null || itemId.isEmpty) continue;
      final qtdAta = (item['quantidade'] as num?)?.toDouble() ?? 0.0;
      final vUnit = (item['valorUnitario'] as num?)?.toDouble() ?? 0.0;
      final controller = _qtdControllerPorItem.putIfAbsent(
        itemId,
        () => TextEditingController(),
      );
      final qtdSolicitada =
          double.tryParse(controller.text.replaceAll(',', '.')) ?? 0.0;
      if (qtdSolicitada <= 0) continue;
      final qtdJaEntregue = _qtdJaEntreguePorItem[itemId] ?? 0.0;
      final divSaldo = ArpOfRegrasService.validarSaldoAta(
        quantidadeAta: qtdAta,
        quantidadeJaEntregue: qtdJaEntregue,
        quantidadeSolicitadaNova: qtdSolicitada,
      );
      if (divSaldo != null && divSaldo.bloqueante) {
        _snack('Item ${item['numeroItem'] ?? '-'}: ${divSaldo.mensagem}');
        return;
      }
      itensSelecionados.add(
        OrdemFornecimentoItemModel(
          idProdutoAta: itemId,
          quantidadeSolicitada: qtdSolicitada,
          valorUnitarioAta: vUnit,
          saldoRemanescenteAtaSnapshot: (qtdAta - qtdJaEntregue).clamp(0, double.infinity),
          unidadeMedidaAta: item['unidadeMedidaId']?.toString(),
        ),
      );
    }
    if (itensSelecionados.isEmpty) {
      _snack('Informe quantidade em pelo menos um item.');
      return;
    }

    final of = OrdemFornecimentoModel(
      idAtaVinculada: ataId,
      numeroOf: _numeroController.text.trim(),
      idEmpenho: _empenhoController.text.trim().isEmpty
          ? null
          : _empenhoController.text.trim(),
      status: StatusOrdemFornecimento.enviada,
      dataEmissao: DateTime.now(),
      dataLimiteEntrega: _dataLimite,
      itens: itensSelecionados,
    );
    await _ofRepo.criarOrdem(of);
    if (!mounted) return;
    _snack('OF emitida com sucesso.');
    Navigator.of(context).pop(true);
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emitir Ordem de Fornecimento')),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _numeroController,
                    decoration: const InputDecoration(
                      labelText: 'Número da OF *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _empenhoController,
                    decoration: const InputDecoration(
                      labelText: 'ID/Número do Empenho',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _credorSelecionadoId,
                    decoration: const InputDecoration(
                      labelText: 'Credor',
                      border: OutlineInputBorder(),
                    ),
                    items: _credores
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c['id'] as String?,
                            child: Text(c['razaoSocial']?.toString() ?? 'Credor'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _credorSelecionadoId = v),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          firstDate: DateTime.now().subtract(const Duration(days: 1)),
                          lastDate: DateTime.now().add(const Duration(days: 3650)),
                          initialDate: _dataLimite ?? DateTime.now(),
                        );
                        if (picked != null && mounted) {
                          setState(() => _dataLimite = picked);
                        }
                      },
                      icon: const Icon(Icons.event),
                      label: Text(
                        _dataLimite == null
                            ? 'Data limite de entrega'
                            : 'Data limite: ${DateFormat('dd/MM/yyyy').format(_dataLimite!)}',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      children: _itensCredorSelecionado.map((item) {
                        final itemId = item['id']?.toString() ?? '';
                        final numeroItem = item['numeroItem']?.toString() ?? '-';
                        final nome =
                            item['nomeItem']?.toString() ?? item['descricao']?.toString() ?? 'Item';
                        final qtdAta = (item['quantidade'] as num?)?.toDouble() ?? 0;
                        final entregue = _qtdJaEntreguePorItem[itemId] ?? 0.0;
                        final saldo = (qtdAta - entregue).clamp(0, double.infinity);
                        final vUnit = (item['valorUnitario'] as num?)?.toDouble() ?? 0.0;
                        final c = _qtdControllerPorItem.putIfAbsent(
                          itemId,
                          () => TextEditingController(),
                        );
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Item $numeroItem - $nome',
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                                const SizedBox(height: 4),
                                Text(
                                  'Ata: $qtdAta | Já entregue: $entregue | Saldo: $saldo | Unit.: ${_fmtMoeda.format(vUnit)}',
                                ),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: c,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Quantidade solicitada na OF',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _emitir,
                      icon: const Icon(Icons.send),
                      label: const Text('Emitir OF'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
