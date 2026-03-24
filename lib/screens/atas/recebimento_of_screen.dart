import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/atas/models/ata_model.dart';
import '../../modules/atas/models/ordem_fornecimento_model.dart';
import '../../modules/atas/models/recebimento_estoque_model.dart';
import '../../modules/atas/repositories/ordem_fornecimento_repository.dart';

class RecebimentoOfScreen extends StatefulWidget {
  const RecebimentoOfScreen({super.key, required this.ata});

  final AtaModel ata;

  @override
  State<RecebimentoOfScreen> createState() => _RecebimentoOfScreenState();
}

class _RecebimentoOfScreenState extends State<RecebimentoOfScreen> {
  final _repo = OrdemFornecimentoRepository();
  final _qtdNfController = TextEditingController();
  final _unidadeNfController = TextEditingController(text: 'UN');
  final _fatorController = TextEditingController(text: '1');
  final _loteController = TextEditingController();
  final _fabricanteController = TextEditingController();

  bool _carregando = true;
  List<OrdemFornecimentoModel> _ordens = [];
  String? _ordemIdSelecionada;
  String? _itemIdSelecionado;
  DateTime? _validade;
  DateTime? _fabricacao;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _qtdNfController.dispose();
    _unidadeNfController.dispose();
    _fatorController.dispose();
    _loteController.dispose();
    _fabricanteController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final ataId = widget.ata.id;
    if (ataId == null) return;
    setState(() => _carregando = true);
    final ordens = await _repo.getOrdensPorAta(ataId);
    if (!mounted) return;
    setState(() {
      _ordens = ordens;
      _ordemIdSelecionada = ordens.isNotEmpty ? ordens.first.id : null;
      _itemIdSelecionado =
          _itensDaOrdemSelecionada.isNotEmpty ? _itensDaOrdemSelecionada.first.id : null;
      _carregando = false;
    });
  }

  OrdemFornecimentoModel? get _ordemSelecionada {
    for (final of in _ordens) {
      if (of.id == _ordemIdSelecionada) return of;
    }
    return null;
  }

  List<OrdemFornecimentoItemModel> get _itensDaOrdemSelecionada {
    return _ordemSelecionada?.itens ?? const [];
  }

  OrdemFornecimentoItemModel? get _itemSelecionado {
    for (final i in _itensDaOrdemSelecionada) {
      if (i.id == _itemIdSelecionado) return i;
    }
    return null;
  }

  Future<void> _registrarRecebimento() async {
    final ordem = _ordemSelecionada;
    final item = _itemSelecionado;
    if (ordem == null || item == null) {
      _snack('Selecione OF e item.');
      return;
    }
    final qtdNf = double.tryParse(_qtdNfController.text.replaceAll(',', '.')) ?? 0;
    if (qtdNf <= 0) {
      _snack('Quantidade da NF inválida.');
      return;
    }
    final fator = double.tryParse(_fatorController.text.replaceAll(',', '.')) ?? 0;
    if (fator <= 0) {
      _snack('Fator de conversão inválido.');
      return;
    }
    if (_validade == null) {
      _snack('Informe a data de validade do lote.');
      return;
    }
    try {
      await _repo.registrarRecebimentoItem(
        ordem: ordem,
        item: item,
        quantidadeNf: qtdNf,
        conversao: ConversaoUnidadeMedidaModel(
          unidadeOrigem: _unidadeNfController.text.trim().isEmpty
              ? 'UN'
              : _unidadeNfController.text.trim(),
          unidadeDestino: item.unidadeMedidaAta ?? 'UN',
          fatorMultiplicador: fator,
        ),
        numeroLote: _loteController.text.trim(),
        dataValidade: _validade!,
        dataFabricacao: _fabricacao,
        fabricante: _fabricanteController.text.trim().isEmpty
            ? null
            : _fabricanteController.text.trim(),
      );
      if (!mounted) return;
      _snack('Recebimento registrado em quarentena.');
      await _carregar();
    } catch (e) {
      _snack('Falha no recebimento: $e');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recebimento de OF / Estoque')),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: ListView(
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _ordemIdSelecionada,
                    decoration: const InputDecoration(
                      labelText: 'Ordem de Fornecimento',
                      border: OutlineInputBorder(),
                    ),
                    items: _ordens
                        .map(
                          (o) => DropdownMenuItem<String>(
                            value: o.id,
                            child: Text('${o.numeroOf} - ${o.status.dbValue}'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() {
                      _ordemIdSelecionada = v;
                      _itemIdSelecionado = _itensDaOrdemSelecionada.isNotEmpty
                          ? _itensDaOrdemSelecionada.first.id
                          : null;
                    }),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _itemIdSelecionado,
                    decoration: const InputDecoration(
                      labelText: 'Item da OF',
                      border: OutlineInputBorder(),
                    ),
                    items: _itensDaOrdemSelecionada
                        .map(
                          (i) => DropdownMenuItem<String>(
                            value: i.id,
                            child: Text(
                              '${i.idProdutoAta} | Saldo aberto: ${i.saldoAberto.toStringAsFixed(2)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _itemIdSelecionado = v),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _qtdNfController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Quantidade na NF',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _unidadeNfController,
                          decoration: const InputDecoration(
                            labelText: 'Unidade NF (ex.: CX)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _fatorController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Fator de conversão',
                            border: OutlineInputBorder(),
                            helperText: 'Ex.: CX->UN = 50',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _loteController,
                    decoration: const InputDecoration(
                      labelText: 'Número do lote *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _fabricanteController,
                    decoration: const InputDecoration(
                      labelText: 'Fabricante',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: context,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                            initialDate: _validade ?? DateTime.now(),
                          );
                          if (d != null && mounted) setState(() => _validade = d);
                        },
                        icon: const Icon(Icons.event),
                        label: Text(
                          _validade == null
                              ? 'Validade *'
                              : 'Validade: ${DateFormat('dd/MM/yyyy').format(_validade!)}',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: context,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                            initialDate: _fabricacao ?? DateTime.now(),
                          );
                          if (d != null && mounted) setState(() => _fabricacao = d);
                        },
                        icon: const Icon(Icons.calendar_month),
                        label: Text(
                          _fabricacao == null
                              ? 'Fabricação (opcional)'
                              : 'Fabricação: ${DateFormat('dd/MM/yyyy').format(_fabricacao!)}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _registrarRecebimento,
                      icon: const Icon(Icons.inventory_2),
                      label: const Text('Registrar recebimento (quarentena)'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
