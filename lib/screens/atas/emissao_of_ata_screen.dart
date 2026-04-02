import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/atas/models/ata_model.dart';
import '../../modules/atas/models/ordem_fornecimento_model.dart';
import '../../modules/atas/repositories/ata_repository.dart';
import '../../modules/atas/repositories/ordem_fornecimento_repository.dart';
import '../../modules/atas/services/arp_of_regras_service.dart';

/// Máximo de parcelas da OF (requisito de negócio).
const int _kMaxParcelasOf = 5;

class EmissaoOfAtaScreen extends StatefulWidget {
  const EmissaoOfAtaScreen({
    super.key,
    required this.ata,
    this.idCredorAta,
  });

  final AtaModel ata;
  final String? idCredorAta;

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
  String? _erroCarregamento;
  DateTime? _dataLimite;
  String? _credorSelecionadoId;
  List<Map<String, dynamic>> _credores = [];
  Map<String, double> _qtdJaEntreguePorItem = {};

  bool _ofParcelada = false;
  int _numParcelasOf = 2;
  List<DateTime?> _datasParcelasOf = [null, null];

  final Map<String, int> _parcelasPorItem = {};
  final Map<String, List<TextEditingController>> _qtdPorParcelaCtr = {};

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _numeroController.dispose();
    _empenhoController.dispose();
    _disposeTodosControllersItens();
    super.dispose();
  }

  void _disposeTodosControllersItens() {
    for (final list in _qtdPorParcelaCtr.values) {
      for (final c in list) {
        c.dispose();
      }
    }
    _qtdPorParcelaCtr.clear();
    _parcelasPorItem.clear();
  }

  void _redimensionarDatasOf() {
    while (_datasParcelasOf.length < _numParcelasOf) {
      _datasParcelasOf.add(null);
    }
    while (_datasParcelasOf.length > _numParcelasOf) {
      _datasParcelasOf.removeLast();
    }
  }

  void _definirParcelada(bool v) {
    setState(() {
      _ofParcelada = v;
      if (v) {
        _numParcelasOf = _numParcelasOf.clamp(2, _kMaxParcelasOf);
        _redimensionarDatasOf();
      } else {
        _numParcelasOf = 1;
        _datasParcelasOf = [];
      }
      _disposeTodosControllersItens();
      _inicializarControllersItensCredor();
    });
  }

  void _definirNumParcelasOf(int n) {
    setState(() {
      _numParcelasOf = n.clamp(2, _kMaxParcelasOf);
      _redimensionarDatasOf();
      for (final id in _parcelasPorItem.keys.toList()) {
        final atual = _parcelasPorItem[id] ?? 1;
        if (atual > _numParcelasOf) {
          _parcelasPorItem[id] = _numParcelasOf;
        }
        _sincronizarControllersItem(id);
      }
    });
  }

  void _inicializarControllersItensCredor() {
    for (final item in _itensCredorSelecionado) {
      final id = item['id']?.toString();
      if (id == null || id.isEmpty) continue;
      _parcelasPorItem.putIfAbsent(id, () => 1);
      _sincronizarControllersItem(id);
    }
  }

  void _sincronizarControllersItem(String itemId) {
    final maxP = _ofParcelada ? _numParcelasOf : 1;
    var n = _parcelasPorItem[itemId] ?? 1;
    if (n > maxP) n = maxP;
    if (n < 1) n = 1;
    _parcelasPorItem[itemId] = n;

    final list = _qtdPorParcelaCtr.putIfAbsent(itemId, () => []);
    while (list.length < n) {
      list.add(TextEditingController());
    }
    while (list.length > n) {
      list.removeLast().dispose();
    }
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erroCarregamento = null;
    });
    final ataId = widget.ata.id;
    if (ataId == null) {
      if (mounted) {
        setState(() {
          _carregando = false;
          _erroCarregamento =
              'Esta ata ainda não possui identificador no sistema.';
        });
      }
      return;
    }
    try {
      final credores = await _ataRepo.getCredoresComItens(ataId);
      Map<String, double> entregue = {};
      try {
        entregue = await _ofRepo.getQuantidadeJaEntreguePorProdutoAta(ataId);
      } catch (_) {}
      if (!mounted) return;

      final fixo = widget.idCredorAta;
      String? selecionado;
      if (fixo != null) {
        final existe = credores.any((c) => c['id'] == fixo);
        if (!existe) {
          setState(() {
            _credores = credores;
            _qtdJaEntreguePorItem = entregue;
            _credorSelecionadoId = null;
            _carregando = false;
            _erroCarregamento =
                'Este fornecedor não está mais vinculado a esta ata.';
          });
          return;
        }
        selecionado = fixo;
      } else {
        selecionado =
            credores.isNotEmpty ? credores.first['id'] as String? : null;
      }

      setState(() {
        _disposeTodosControllersItens();
        _credores = credores;
        _qtdJaEntreguePorItem = entregue;
        _credorSelecionadoId = selecionado;
        _carregando = false;
        for (final item in _itensCredorSelecionado) {
          final id = item['id']?.toString();
          if (id == null || id.isEmpty) continue;
          _parcelasPorItem[id] = 1;
          _sincronizarControllersItem(id);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erroCarregamento = 'Não foi possível carregar os dados: $e';
      });
    }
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

  double _totalDigitadoItem(String itemId) {
    final list = _qtdPorParcelaCtr[itemId] ?? [];
    var s = 0.0;
    for (final c in list) {
      s += double.tryParse(c.text.replaceAll(',', '.')) ?? 0;
    }
    return s;
  }

  double _saldoDisponivelItem(Map<String, dynamic> item) {
    final id = item['id']?.toString() ?? '';
    final qtdAta = (item['quantidade'] as num?)?.toDouble() ?? 0.0;
    final entregue = id.isEmpty ? 0.0 : (_qtdJaEntreguePorItem[id] ?? 0.0);
    return (qtdAta - entregue).clamp(0, double.infinity);
  }

  bool _itemExcedeSaldo(Map<String, dynamic> item) {
    final id = item['id']?.toString();
    if (id == null || id.isEmpty) return false;
    final saldo = _saldoDisponivelItem(item);
    final total = _totalDigitadoItem(id);
    return total > saldo + 1e-9;
  }

  bool get _algumItemExcedeSaldo {
    for (final item in _itensCredorSelecionado) {
      if (_itemExcedeSaldo(item)) return true;
    }
    return false;
  }

  Future<void> _emitir() async {
    final ataId = widget.ata.id;
    if (ataId == null) return;
    if (_algumItemExcedeSaldo) {
      _snack(
        'Ajuste as quantidades: o total por item não pode exceder o saldo da ata.',
      );
      return;
    }
    if (_numeroController.text.trim().isEmpty) {
      _snack('Informe o número da OF.');
      return;
    }

    if (_ofParcelada) {
      if (_numParcelasOf < 2 || _numParcelasOf > _kMaxParcelasOf) {
        _snack('Informe de 2 a $_kMaxParcelasOf parcelas na OF.');
        return;
      }
      for (var i = 0; i < _numParcelasOf; i++) {
        if (_datasParcelasOf[i] == null) {
          _snack('Informe a data prevista da parcela ${i + 1}.');
          return;
        }
      }
    }

    final itensSelecionados = <OrdemFornecimentoItemModel>[];
    for (final item in _itensCredorSelecionado) {
      final itemId = item['id']?.toString();
      if (itemId == null || itemId.isEmpty) continue;
      final qtdAta = (item['quantidade'] as num?)?.toDouble() ?? 0.0;
      final vUnit = (item['valorUnitario'] as num?)?.toDouble() ?? 0.0;
      _sincronizarControllersItem(itemId);
      final nParc = _parcelasPorItem[itemId] ?? 1;
      final ctrls = _qtdPorParcelaCtr[itemId] ?? [];
      if (ctrls.length != nParc) continue;

      final qtds = ctrls
          .map((c) => double.tryParse(c.text.replaceAll(',', '.')) ?? 0.0)
          .toList();
      final total = qtds.fold<double>(0, (a, b) => a + b);
      if (total <= 0) continue;

      if (_ofParcelada && nParc > _numParcelasOf) {
        _snack(
            'Item ${item['numeroItem'] ?? '-'}: parcelas do item não podem exceder as da OF.');
        return;
      }

      final qtdJaEntregue = _qtdJaEntreguePorItem[itemId] ?? 0.0;
      final divSaldo = ArpOfRegrasService.validarSaldoAta(
        quantidadeAta: qtdAta,
        quantidadeJaEntregue: qtdJaEntregue,
        quantidadeSolicitadaNova: total,
      );
      if (divSaldo != null) {
        _snack('Item ${item['numeroItem'] ?? '-'}: ${divSaldo.mensagem}');
        return;
      }

      itensSelecionados.add(
        OrdemFornecimentoItemModel(
          idProdutoAta: itemId,
          quantidadeSolicitada: total,
          valorUnitarioAta: vUnit,
          saldoRemanescenteAtaSnapshot:
              (qtdAta - qtdJaEntregue).clamp(0, double.infinity),
          unidadeMedidaAta: item['unidadeMedidaId']?.toString(),
          numParcelas: nParc,
          quantidadesPorParcela: qtds,
        ),
      );
    }
    if (itensSelecionados.isEmpty) {
      _snack('Informe quantidade em pelo menos um item.');
      return;
    }

    final datasOf = _ofParcelada
        ? List<DateTime>.generate(
            _numParcelasOf,
            (i) => _datasParcelasOf[i]!,
          )
        : <DateTime>[];

    final of = OrdemFornecimentoModel(
      idAtaVinculada: ataId,
      numeroOf: _numeroController.text.trim(),
      idEmpenho: _empenhoController.text.trim().isEmpty
          ? null
          : _empenhoController.text.trim(),
      status: StatusOrdemFornecimento.enviada,
      dataEmissao: DateTime.now(),
      dataLimiteEntrega: _ofParcelada
          ? (_datasParcelasOf[_numParcelasOf - 1])
          : _dataLimite,
      parcelada: _ofParcelada,
      numParcelas: _ofParcelada ? _numParcelasOf : 1,
      datasEntregaParcelas: datasOf,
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

  String? get _nomeCredorAtual {
    if (_credorSelecionadoId == null) return null;
    for (final c in _credores) {
      if (c['id'] == _credorSelecionadoId) {
        return c['razaoSocial']?.toString();
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Emitir Ordem de Fornecimento'),
            if (_nomeCredorAtual != null)
              Text(
                _nomeCredorAtual!,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erroCarregamento != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      _erroCarregamento!,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(16),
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
                          const SizedBox(height: 12),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('OF parcelada'),
                            subtitle: const Text(
                              'Várias entregas previstas (até $_kMaxParcelasOf parcelas)',
                            ),
                            value: _ofParcelada,
                            onChanged: _definirParcelada,
                          ),
                          if (_ofParcelada) ...[
                            const SizedBox(height: 4),
                            DropdownButtonFormField<int>(
                              key: ValueKey('of-np-$_numParcelasOf'),
                              initialValue: _numParcelasOf,
                              decoration: const InputDecoration(
                                labelText: 'Quantas parcelas na OF?',
                                border: OutlineInputBorder(),
                              ),
                              items: List.generate(
                                _kMaxParcelasOf - 1,
                                (i) {
                                  final n = i + 2;
                                  return DropdownMenuItem(
                                    value: n,
                                    child: Text('$n parcelas'),
                                  );
                                },
                              ),
                              onChanged: (v) {
                                if (v != null) _definirNumParcelasOf(v);
                              },
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Datas previstas de entrega (OF)',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 8),
                            ...List.generate(_numParcelasOf, (i) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      firstDate: DateTime.now()
                                          .subtract(const Duration(days: 1)),
                                      lastDate: DateTime.now()
                                          .add(const Duration(days: 3650)),
                                      initialDate:
                                          _datasParcelasOf[i] ?? DateTime.now(),
                                    );
                                    if (picked != null && mounted) {
                                      setState(() => _datasParcelasOf[i] =
                                          picked);
                                    }
                                  },
                                  icon: const Icon(Icons.event, size: 18),
                                  label: Text(
                                    _datasParcelasOf[i] == null
                                        ? 'Parcela ${i + 1} — escolher data'
                                        : 'Parcela ${i + 1}: ${DateFormat('dd/MM/yyyy').format(_datasParcelasOf[i]!)}',
                                  ),
                                ),
                              );
                            }),
                          ] else ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    firstDate: DateTime.now()
                                        .subtract(const Duration(days: 1)),
                                    lastDate: DateTime.now()
                                        .add(const Duration(days: 3650)),
                                    initialDate: _dataLimite ?? DateTime.now(),
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _dataLimite = picked);
                                  }
                                },
                                icon: const Icon(Icons.event),
                                label: Text(
                                  _dataLimite == null
                                      ? 'Data limite de entrega (opcional)'
                                      : 'Data limite: ${DateFormat('dd/MM/yyyy').format(_dataLimite!)}',
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          if (widget.idCredorAta == null)
                            DropdownButtonFormField<String>(
                              key: ValueKey('credor-$_credorSelecionadoId'),
                              initialValue: _credorSelecionadoId,
                              decoration: const InputDecoration(
                                labelText: 'Credor',
                                border: OutlineInputBorder(),
                              ),
                              items: _credores
                                  .map(
                                    (c) => DropdownMenuItem<String>(
                                      value: c['id'] as String?,
                                      child: Text(
                                        c['razaoSocial']?.toString() ??
                                            'Credor',
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                setState(() {
                                  _credorSelecionadoId = v;
                                  _disposeTodosControllersItens();
                                  _inicializarControllersItensCredor();
                                });
                              },
                            )
                          else
                            InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Fornecedor desta OF',
                                border: OutlineInputBorder(),
                              ),
                              child: Text(
                                _nomeCredorAtual ?? '—',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500),
                              ),
                            ),
                          const SizedBox(height: 16),
                          Text(
                            'Itens',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          ..._itensCredorSelecionado.map((item) {
                            final itemId = item['id']?.toString() ?? '';
                            final numeroItem =
                                item['numeroItem']?.toString() ?? '-';
                            final nome = item['nomeItem']?.toString() ??
                                item['descricao']?.toString() ??
                                'Item';
                            final qtdAta =
                                (item['quantidade'] as num?)?.toDouble() ?? 0;
                            final entregue =
                                _qtdJaEntreguePorItem[itemId] ?? 0.0;
                            final saldo = _saldoDisponivelItem(item);
                            final excedeSaldo = itemId.isNotEmpty &&
                                _itemExcedeSaldo(item);
                            final totalDig =
                                itemId.isEmpty ? 0.0 : _totalDigitadoItem(itemId);
                            final vUnit =
                                (item['valorUnitario'] as num?)?.toDouble() ??
                                    0.0;
                            final maxItemParc =
                                _ofParcelada ? _numParcelasOf : 1;
                            final nParcItem =
                                (_parcelasPorItem[itemId] ?? 1)
                                    .clamp(1, maxItemParc);
                            final ctrls = _qtdPorParcelaCtr[itemId] ?? [];

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Item $numeroItem — $nome',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Ata: $qtdAta | Já entregue: $entregue | Saldo: $saldo | Unit.: ${_fmtMoeda.format(vUnit)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    DropdownButtonFormField<int>(
                                      key: ValueKey(
                                          'item-$itemId-$nParcItem-$maxItemParc'),
                                      initialValue: nParcItem,
                                      decoration: const InputDecoration(
                                        labelText: 'Parcelas neste item',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      items: List.generate(
                                        maxItemParc,
                                        (i) => DropdownMenuItem(
                                          value: i + 1,
                                          child: Text('${i + 1} parcela(s)'),
                                        ),
                                      ),
                                      onChanged: itemId.isEmpty
                                          ? null
                                          : (v) {
                                              if (v == null) return;
                                              setState(() {
                                                _parcelasPorItem[itemId] = v;
                                                _sincronizarControllersItem(
                                                    itemId);
                                              });
                                            },
                                    ),
                                    const SizedBox(height: 10),
                                    ...List.generate(ctrls.length, (pi) {
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        child: TextField(
                                          controller: ctrls[pi],
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          onChanged: (_) => setState(() {}),
                                          decoration: InputDecoration(
                                            labelText:
                                                'Quantidade — parcela ${pi + 1}',
                                            border: OutlineInputBorder(
                                              borderSide: BorderSide(
                                                color: excedeSaldo
                                                    ? Theme.of(context)
                                                        .colorScheme
                                                        .error
                                                    : Theme.of(context)
                                                        .colorScheme
                                                        .outline,
                                              ),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderSide: BorderSide(
                                                color: excedeSaldo
                                                    ? Theme.of(context)
                                                        .colorScheme
                                                        .error
                                                    : Theme.of(context)
                                                        .colorScheme
                                                        .outline,
                                              ),
                                            ),
                                            isDense: true,
                                          ),
                                        ),
                                      );
                                    }),
                                    if (itemId.isNotEmpty) ...[
                                      Text(
                                        'Total neste item: ${totalDig.toStringAsFixed(4)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: excedeSaldo
                                              ? Theme.of(context).colorScheme.error
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                        ),
                                      ),
                                      if (excedeSaldo)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 6),
                                          child: Text(
                                            'O total (${totalDig.toStringAsFixed(4)}) excede o saldo disponível ($saldo). Reduza as quantidades.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _algumItemExcedeSaldo ? null : _emitir,
                          icon: const Icon(Icons.send),
                          label: const Text('Emitir OF'),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
