import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../modules/atas/ata_credor_catalogo.dart';
import '../../modules/atas/models/ata_credor_item_model.dart';
import '../../modules/atas/models/ata_model.dart';
import '../../modules/atas/models/ata_uso_metricas.dart';
import '../../modules/atas/repositories/ata_repository.dart';
import '../../modules/atas/repositories/ordem_fornecimento_repository.dart';
import '../../modules/marcas_fabricantes/models/marca_fabricante_model.dart';
import '../../modules/marcas_fabricantes/repositories/marca_fabricante_repository.dart';
import '../../modules/unidades_medida/models/unidade_medida_model.dart';
import '../../modules/unidades_medida/repositories/unidade_medida_repository.dart';
import '../../modules/catmed/models/catmed_opcao_model.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../utils/input_formatters.dart';
import 'adicionar_credor_ata_screen.dart';
import 'editar_ata_screen.dart';
import 'emissao_of_ata_screen.dart';
import 'lista_consolidada_itens_ata_screen.dart';
import 'recebimento_of_screen.dart';
import 'selecionar_itens_ata_screen.dart';

/// Exibe os detalhes de uma ata já registrada: credores e itens de cada credor.
class DetalheAtaScreen extends StatefulWidget {
  final AtaModel ata;
  final VoidCallback? onExcluido;
  /// Usado na edição do cabeçalho (regras de obrigatoriedade por perfil).
  final UsuarioModel? usuarioLogado;

  const DetalheAtaScreen({
    super.key,
    required this.ata,
    this.onExcluido,
    this.usuarioLogado,
  });

  @override
  State<DetalheAtaScreen> createState() => _DetalheAtaScreenState();
}

class _DetalheAtaScreenState extends State<DetalheAtaScreen> {
  final _repository = AtaRepository();
  final _ofRepository = OrdemFornecimentoRepository();
  late AtaModel _ata;
  bool _carregando = true;
  String? _erro;
  List<Map<String, dynamic>> _credoresComItens = [];
  AtaUsoMetricas? _metricasUso;

  @override
  void initState() {
    super.initState();
    _ata = widget.ata;
    _carregar();
  }

  Future<void> _carregar() async {
    if (_ata.id == null) {
      setState(() => _carregando = false);
      return;
    }
    setState(() => _carregando = true);
    try {
      final lista =
          await _repository.getCredoresComItens(_ata.id!);
      AtaUsoMetricas? metricas;
      try {
        metricas = await _ofRepository.getMetricasUsoAta(_ata.id!);
      } catch (_) {
        metricas = null;
      }
      if (!mounted) return;
      lista.sort((a, b) {
        final ca = credorEhCatalogoPlaceholder(a);
        final cb = credorEhCatalogoPlaceholder(b);
        if (ca && !cb) return -1;
        if (!ca && cb) return 1;
        final ra = (a['razaoSocial'] ?? '').toString();
        final rb = (b['razaoSocial'] ?? '').toString();
        return ra.compareTo(rb);
      });
      setState(() {
        _credoresComItens = lista;
        _metricasUso = metricas;
        _carregando = false;
      });
    } catch (e) {
      setState(() {
        _erro = e.toString();
        _carregando = false;
      });
    }
  }

  Future<void> _excluirAta() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir ata'),
        content: const Text(
          'Excluir esta ata do banco? Todos os fornecedores, itens e vínculos serão removidos. Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await _repository.deleteAta(_ata.id!);
      if (!mounted) return;
      widget.onExcluido?.call();
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao excluir: $e')));
      }
    }
  }

  double _valorTotalConsolidado() {
    double total = 0;
    for (final c in _credoresComItens) {
      final itens = c['itens'] as List<dynamic>? ?? [];
      for (final i in itens) {
        final m = i is Map ? i as Map<String, dynamic> : <String, dynamic>{};
        total += (m['valorTotal'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return total;
  }

  double _valorTotalCredor(List<dynamic> itens) {
    double total = 0;
    for (final i in itens) {
      final m = i is Map ? i as Map<String, dynamic> : <String, dynamic>{};
      total += (m['valorTotal'] as num?)?.toDouble() ?? 0.0;
    }
    return total;
  }

  Future<void> _abrirEmitirOfParaCredor(Map<String, dynamic> credor) async {
    final credorId = credor['id'] as String?;
    if (credorId == null || _ata.id == null) return;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => EmissaoOfAtaScreen(
          ata: _ata,
          idCredorAta: credorId,
        ),
      ),
    );
    if (!mounted) return;
    if (ok == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ordem de Fornecimento emitida.'),
        ),
      );
      _carregar();
    }
  }

  Future<void> _abrirRecebimentoParaCredor(Map<String, dynamic> credor) async {
    final credorId = credor['id'] as String?;
    final nome = credor['razaoSocial']?.toString();
    if (credorId == null || _ata.id == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => RecebimentoOfScreen(
          ata: _ata,
          idCredorAta: credorId,
          nomeCredorResumo: nome,
        ),
      ),
    );
    if (mounted) _carregar();
  }

  Future<void> _abrirVincularItensCatalogo(
      Map<String, dynamic> credorCatalogo) async {
    final origemId = credorCatalogo['id'] as String?;
    if (origemId == null || _ata.id == null) return;
    final itens = (credorCatalogo['itens'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e is Map ? e : {}))
        .where((m) => m['id'] != null)
        .toList();
    if (itens.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Não há itens no catálogo para vincular.')),
      );
      return;
    }
    final destinos = _credoresComItens
        .where((c) => !credorEhCatalogoPlaceholder(c))
        .toList();
    if (destinos.isEmpty) {
      final ir = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Nenhum fornecedor'),
          content: const Text(
            'Cadastre um fornecedor na ata antes de vincular itens.',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cadastrar credor'),
            ),
          ],
        ),
      );
      if (ir == true && mounted) {
        final cnpjsJaNaAta = _credoresComItens
            .map((c) =>
                (c['cnpj']?.toString() ?? '').replaceAll(RegExp(r'[^\d]'), ''))
            .where((c) => c.length == 14)
            .toList();
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (context) => AdicionarCredorAtaScreen(
              ataId: _ata.id!,
              numeroAta: _ata.numeroExibicao,
              cnpjsJaNaAta: cnpjsJaNaAta,
            ),
          ),
        );
        if (mounted) _carregar();
      }
      return;
    }
    final selected = <String, bool>{
      for (final i in itens) (i['id'] as String): true,
    };
    String? destinoId = destinos.first['id'] as String?;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSt) {
            return AlertDialog(
              title: const Text('Vincular itens a um fornecedor'),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Fornecedor de destino',
                        style: Theme.of(context)
                            .textTheme
                            .labelLarge
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      DropdownButton<String>(
                        isExpanded: true,
                        value: destinoId,
                        items: destinos
                            .where((c) => c['id'] != null)
                            .map((c) {
                          final id = c['id'] as String;
                          final nome =
                              c['razaoSocial']?.toString() ?? 'Credor';
                          return DropdownMenuItem(
                            value: id,
                            child: Text(nome),
                          );
                        }).toList(),
                        onChanged: (v) => setSt(() => destinoId = v),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Itens a mover:',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      ...itens.map((i) {
                        final id = i['id'] as String?;
                        if (id == null) return const SizedBox.shrink();
                        final numRaw = i['numeroItem'];
                        final numAta = numRaw is int
                            ? numRaw
                            : int.tryParse(numRaw?.toString() ?? '') ?? 0;
                        final desc = i['descricao']?.toString() ??
                            i['nomeItem']?.toString() ??
                            'Item $numAta';
                        return CheckboxListTile(
                          value: selected[id] ?? false,
                          onChanged: (v) =>
                              setSt(() => selected[id] = v ?? false),
                          title: Text(
                            '$numAta — $desc',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          dense: true,
                        );
                      }),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar')),
                FilledButton(
                  onPressed: () async {
                    final ids = selected.entries
                        .where((e) => e.value)
                        .map((e) => e.key)
                        .toList();
                    if (ids.isEmpty) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                            content:
                                Text('Selecione ao menos um item.')),
                      );
                      return;
                    }
                    if (destinoId == null) return;
                    Navigator.pop(ctx);
                    try {
                      await _repository.moverItensParaOutroCredor(
                        ataId: _ata.id!,
                        credorOrigemId: origemId,
                        credorDestinoId: destinoId!,
                        idsItens: ids,
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                            content: Text(
                                'Itens vinculados ao fornecedor.')),
                      );
                      _carregar();
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text('$e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  child: const Text('Vincular'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  double _pctUsoAtaComprometido() {
    final total = _valorTotalConsolidado();
    final m = _metricasUso;
    if (m == null || total <= 0) return 0;
    return ((m.valorComprometidoTotal / total) * 100).clamp(0, 100);
  }

  double _pctUsoAtaRecebido() {
    final total = _valorTotalConsolidado();
    final m = _metricasUso;
    if (m == null || total <= 0) return 0;
    return ((m.valorRecebidoTotal / total) * 100).clamp(0, 100);
  }

  double _pctCredorComprometido(String credorId, double valorTotalCredor) {
    final m = _metricasUso;
    if (m == null || valorTotalCredor <= 0) return 0;
    final v = m.valorComprometidoPorCredor[credorId] ?? 0;
    return ((v / valorTotalCredor) * 100).clamp(0, 100);
  }

  double _pctCredorRecebido(String credorId, double valorTotalCredor) {
    final m = _metricasUso;
    if (m == null || valorTotalCredor <= 0) return 0;
    final v = m.valorRecebidoPorCredor[credorId] ?? 0;
    return ((v / valorTotalCredor) * 100).clamp(0, 100);
  }

  Future<void> _excluirCredor(Map<String, dynamic> credor) async {
    final credorId = credor['id'] as String?;
    if (credorId == null) return;
    if (credorEhCatalogoPlaceholder(credor)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'O catálogo interno da ata não pode ser excluído. Vincule os itens aos fornecedores ou exclua a ata inteira.',
            ),
          ),
        );
      }
      return;
    }
    final razao = credor['razaoSocial']?.toString() ?? 'Credor';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir fornecedor da ata'),
        content: Text(
          'Remover o fornecedor "$razao" desta ata? Todos os itens vinculados a ele serão excluídos. Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir fornecedor'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await _repository.deleteCredor(credorId);
      if (mounted) _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fornecedor removido da ata.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao excluir fornecedor: $e')));
      }
    }
  }

  Future<void> _excluirItem(String credorId, String itemId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir item'),
        content: const Text('Remover este item da ata?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await _repository.deleteItem(itemId);
      if (mounted) _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao excluir item: $e')));
      }
    }
  }

  Future<void> _editarItem(Map<String, dynamic> itemMap) async {
    final id = itemMap['id'] as String?;
    if (id == null) return;
    final numInicial = itemMap['numeroItem'] is int
        ? itemMap['numeroItem'] as int
        : int.tryParse(itemMap['numeroItem']?.toString() ?? '') ?? 1;
    final numeroItemController =
        TextEditingController(text: '$numInicial');
    final nomeController = TextEditingController(text: itemMap['nomeItem']?.toString() ?? itemMap['descricao']?.toString() ?? '');
    final qtdController = TextEditingController(text: (itemMap['quantidade'] as num?)?.toString() ?? '0');
    final valorController = TextEditingController(text: formatarMoedaBr((itemMap['valorUnitario'] as num?)?.toDouble() ?? 0));
    final especController = TextEditingController(text: itemMap['especificacao']?.toString() ?? '');
    String? selectedMarcaId = itemMap['marcaFabricanteId']?.toString();
    String? selectedUnidadeId = itemMap['unidadeMedidaId']?.toString();

    List<MarcaFabricanteModel> marcas = [];
    List<UnidadeMedidaModel> unidades = [];
    try {
      final marcaRepo = MarcaFabricanteRepository();
      final unidadeRepo = UnidadeMedidaRepository();
      marcas = await marcaRepo.getAll();
      unidades = await unidadeRepo.getAll();
    } catch (_) {}

    if (!mounted) return;
    final salvo = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Editar item'),
          content: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setDialogState) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: numeroItemController,
                      decoration: const InputDecoration(
                        labelText: 'Número do item na ata *',
                        hintText: 'Único em toda a ata',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nomeController,
                      decoration: const InputDecoration(labelText: 'Nome / Descrição', border: OutlineInputBorder()),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedMarcaId?.isEmpty == true ? null : selectedMarcaId,
                            decoration: const InputDecoration(labelText: 'Marca / Fabricante', border: OutlineInputBorder()),
                            items: marcas.map((m) => DropdownMenuItem(value: m.id, child: Text(m.nome))).toList(),
                            onChanged: (v) => setDialogState(() => selectedMarcaId = v),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: OutlinedButton(
                            onPressed: () async {
                              final nomeMarca = await showDialog<String>(
                                context: context,
                                builder: (ctx2) {
                                  final c = TextEditingController();
                                  return AlertDialog(
                                    title: const Text('Cadastrar marca'),
                                    content: TextField(
                                      controller: c,
                                      decoration: const InputDecoration(
                                        labelText: 'Nome da marca / fabricante',
                                        border: OutlineInputBorder(),
                                      ),
                                      autofocus: true,
                                      onSubmitted: (_) => Navigator.pop(ctx2, c.text.trim()),
                                    ),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx2), child: const Text('Cancelar')),
                                      FilledButton(
                                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E1E1E)),
                                        onPressed: () => Navigator.pop(ctx2, c.text.trim()),
                                        child: const Text('Salvar'),
                                      ),
                                    ],
                                  );
                                },
                              );
                              if (nomeMarca != null && nomeMarca.isNotEmpty && mounted) {
                                try {
                                  final repo = MarcaFabricanteRepository();
                                  final nova = await repo.insert(MarcaFabricanteModel(nome: nomeMarca));
                                  marcas.add(nova);
                                  setDialogState(() => selectedMarcaId = nova.id);
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Erro ao cadastrar marca: $e'), backgroundColor: Colors.red),
                                    );
                                  }
                                }
                              }
                            },
                            child: const Text('Cadastrar'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedUnidadeId?.isEmpty == true ? null : selectedUnidadeId,
                            decoration: const InputDecoration(labelText: 'Unidade de medida', border: OutlineInputBorder()),
                            items: unidades.map((u) => DropdownMenuItem(value: u.id, child: Text(u.exibicao))).toList(),
                            onChanged: (v) => setDialogState(() => selectedUnidadeId = v),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: OutlinedButton(
                            onPressed: () async {
                              final result = await showDialog<Map<String, String>>(
                                context: context,
                                builder: (ctx2) {
                                  final siglaController = TextEditingController();
                                  final nomeController = TextEditingController();
                                  return AlertDialog(
                                    title: const Text('Cadastrar unidade de medida'),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TextField(
                                          controller: siglaController,
                                          decoration: const InputDecoration(
                                            labelText: 'Sigla (ex.: UN, CX, ML) *',
                                            border: OutlineInputBorder(),
                                            hintText: 'Obrigatório e não pode repetir',
                                          ),
                                          textCapitalization: TextCapitalization.characters,
                                          autofocus: true,
                                        ),
                                        const SizedBox(height: 12),
                                        TextField(
                                          controller: nomeController,
                                          decoration: const InputDecoration(
                                            labelText: 'Nome (opcional)',
                                            border: OutlineInputBorder(),
                                            hintText: 'Ex.: Unidade, Caixa',
                                          ),
                                        ),
                                      ],
                                    ),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx2), child: const Text('Cancelar')),
                                      FilledButton(
                                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E1E1E)),
                                        onPressed: () => Navigator.pop(ctx2, {
                                          'sigla': siglaController.text.trim(),
                                          'nome': nomeController.text.trim(),
                                        }),
                                        child: const Text('Salvar'),
                                      ),
                                    ],
                                  );
                                },
                              );
                              if (result == null || !mounted) return;
                              final sigla = result['sigla']?.trim() ?? '';
                              final nome = result['nome']?.trim();
                              if (sigla.isEmpty) return;
                              final siglaUpper = sigla.toUpperCase();
                              try {
                                final repo = UnidadeMedidaRepository();
                                final existente = await repo.getPorSigla(siglaUpper);
                                if (existente != null) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Já existe uma unidade com esta sigla. Cadastre outra sigla.'),
                                        backgroundColor: Colors.orange,
                                      ),
                                    );
                                  }
                                  return;
                                }
                                final nova = await repo.insert(UnidadeMedidaModel(
                                  sigla: siglaUpper,
                                  nome: (nome != null && nome.isNotEmpty) ? nome : null,
                                ));
                                unidades.add(nova);
                                setDialogState(() => selectedUnidadeId = nova.id);
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Erro ao cadastrar unidade: $e'), backgroundColor: Colors.red),
                                  );
                                }
                              }
                            },
                            child: const Text('Cadastrar'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: qtdController,
                      decoration: const InputDecoration(labelText: 'Quantidade', border: OutlineInputBorder()),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d,]')), QuantidadeInputFormatter()],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: valorController,
                      decoration: const InputDecoration(labelText: 'Valor unitário R\$', border: OutlineInputBorder()),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d,]')), MoedaBrInputFormatter()],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: especController,
                      decoration: const InputDecoration(labelText: 'Especificação', border: OutlineInputBorder()),
                      maxLines: 2,
                    ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E1E1E)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
    if (salvo != true || !mounted) return;
    final nItem = int.tryParse(numeroItemController.text.trim());
    if (nItem == null || nItem < 1) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Informe o número do item na ata (inteiro ≥ 1).')),
        );
      }
      return;
    }
    if (_ata.id != null) {
      final ocupados =
          await _repository.getNumerosItemUsadosNaAta(_ata.id!, excludeItemId: id);
      if (!mounted) return;
      if (ocupados.contains(nItem)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'O número $nItem já está em uso nesta ata em outro fornecedor ou item.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }
    }
    final qtd = double.tryParse(qtdController.text.replaceAll(',', '.')) ?? 0;
    final vUnit = moedaBrParaDouble(valorController.text);
    final vTotal = qtd * vUnit;
    final item = AtaCredorItemModel(
      id: id,
      ataCredorId: itemMap['ataCredorId'] as String? ?? '',
      numeroItem: nItem,
      descricao: nomeController.text.trim().isEmpty ? null : nomeController.text.trim(),
      nomeItem: nomeController.text.trim().isEmpty ? null : nomeController.text.trim(),
      especificacao: especController.text.trim().isEmpty ? null : especController.text.trim(),
      quantidade: qtd,
      valorUnitario: vUnit,
      valorTotal: vTotal,
      codigoItemPadrao: itemMap['codigoItemPadrao']?.toString(),
      tipoItemPadrao: itemMap['tipoItemPadrao']?.toString(),
      descricaoItemPadrao: itemMap['descricaoItemPadrao']?.toString(),
      marcaFabricanteId: selectedMarcaId,
      unidadeMedidaId: selectedUnidadeId,
      usuarioCadastrouNome: itemMap['usuarioCadastrouNome']?.toString(),
      usuarioCadastrouMatricula: itemMap['usuarioCadastrouMatricula']?.toString(),
      createdAt: itemMap['createdAt'] != null ? DateTime.tryParse(itemMap['createdAt'] as String) : null,
      catmedConservacaoLabel: itemMap['catmedConservacaoLabel']?.toString(),
      catmedAtencaoEspecialLabel: itemMap['catmedAtencaoEspecialLabel']?.toString(),
      catmedClasseTerapeuticaLabel: itemMap['catmedClasseTerapeuticaLabel']?.toString(),
    );
    try {
      await _repository.updateItem(item);
      if (mounted) _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ata = _ata;
    final nf = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhe da ata'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Editar ata',
            onPressed: () async {
              final updated = await Navigator.of(context).push<AtaModel>(
                MaterialPageRoute(
                  builder: (context) => EditarAtaScreen(
                    ata: ata,
                    usuarioLogado: widget.usuarioLogado,
                  ),
                ),
              );
              if (updated != null) setState(() => _ata = updated);
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Excluir ata',
            onPressed: _excluirAta,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline,
                            size: 48, color: Colors.red),
                        const SizedBox(height: 16),
                        Text(_erro!, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ata.numeroExibicao,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                        fontWeight: FontWeight.bold),
                              ),
                              if (ata.usuarioCadastrouNome != null && ata.usuarioCadastrouNome!.isNotEmpty)
                                _linha('Cadastrado por', '${ata.usuarioCadastrouNome}${ata.usuarioCadastrouMatricula != null && ata.usuarioCadastrouMatricula!.isNotEmpty ? " (Mat. ${ata.usuarioCadastrouMatricula})" : ""}'),
                              if (ata.dataHoraRegistro != null)
                                _linha('Data/hora registro', DateFormat('dd/MM/yyyy HH:mm:ss').format(ata.dataHoraRegistro!.toLocal())),
                              if (ata.modalidade != null && ata.modalidade!.isNotEmpty)
                                _linha('Modalidade', ata.modalidade!),
                              if (ata.numeroModalidade != null && ata.numeroModalidade!.isNotEmpty)
                                _linha('Número modalidade', ata.numeroModalidade!),
                              if (ata.vigenciaInicio != null || ata.vigenciaFim != null)
                                _linha('Vigência', '${ata.vigenciaInicio != null ? DateFormat('dd/MM/yyyy').format(ata.vigenciaInicio!) : '?'} a ${ata.vigenciaFim != null ? DateFormat('dd/MM/yyyy').format(ata.vigenciaFim!) : '?'}'),
                              if (ata.statusVigencia != null && ata.statusVigencia!.isNotEmpty)
                                _linha('Status vigência', ata.statusVigencia!),
                              if (ata.detalhamento != null && ata.detalhamento!.isNotEmpty)
                                _linha('Detalhamento', ata.detalhamento!),
                              if (ata.anoCompetencia != null)
                                _linha('Ano competência', ata.anoCompetencia.toString()),
                              if (ata.numeroProcessoAdministrativo != null && ata.numeroProcessoAdministrativo!.isNotEmpty)
                                _linha('Processo administrativo', ata.numeroProcessoAdministrativo!),
                              if (ata.linkProcessoAdministrativo != null && ata.linkProcessoAdministrativo!.isNotEmpty)
                                _linha('Link processo', ata.linkProcessoAdministrativo!),
                              if (ata.tipoAta != null && ata.tipoAta!.isNotEmpty)
                                _linha('Tipo da ata', ata.tipoAta!),
                              if (ata.orgao != null && ata.orgao!.isNotEmpty)
                                _linha('Órgão', ata.orgao!),
                              if (ata.objeto != null && ata.objeto!.isNotEmpty)
                                _linha('Objeto', ata.objeto!),
                              if (_credoresComItens.isNotEmpty) ...[
                                const Divider(height: 24),
                                _linha('Valor total da ata', 'R\$ ${formatarMoedaBr(_valorTotalConsolidado())}'),
                                if (_metricasUso != null && _valorTotalConsolidado() > 0) ...[
                                  const SizedBox(height: 8),
                                  _linha(
                                    'Uso da ata (OF emitidas)',
                                    '${_pctUsoAtaComprometido().toStringAsFixed(1)}% do valor pactuado',
                                  ),
                                  _linha(
                                    'Recebido (financeiro)',
                                    '${_pctUsoAtaRecebido().toStringAsFixed(1)}% do valor pactuado',
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Credores e itens',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      if (_credoresComItens.isNotEmpty) ...[
                        OutlinedButton.icon(
                          icon: const Icon(Icons.view_list),
                          label: const Text('Lista consolidada de itens'),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) =>
                                    ListaConsolidadaItensAtaScreen(
                                  tituloAta: ata.numeroExibicao,
                                  credoresComItens: _credoresComItens,
                                ),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF1E1E1E),
                            side: const BorderSide(color: Color(0xFF1E1E1E)),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      OutlinedButton.icon(
                        icon: const Icon(Icons.add_business),
                        label: const Text('Cadastrar mais credores'),
                        onPressed: () async {
                          final cnpjsJaNaAta = _credoresComItens
                              .map((c) => (c['cnpj']?.toString() ?? '').replaceAll(RegExp(r'[^\d]'), ''))
                              .where((c) => c.length == 14)
                              .toList();
                          final adicionou = await Navigator.of(context).push<bool>(
                            MaterialPageRoute(
                              builder: (context) => AdicionarCredorAtaScreen(
                                ataId: _ata.id!,
                                numeroAta: _ata.numeroExibicao,
                                cnpjsJaNaAta: cnpjsJaNaAta,
                              ),
                            ),
                          );
                          if (adicionou == true) _carregar();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1E1E1E),
                          side: const BorderSide(color: Color(0xFF1E1E1E)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_credoresComItens.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Nenhum credor registrado para esta ata.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        )
                      else
                        ..._credoresComItens.map((credor) {
                          final razao =
                              credor['razaoSocial']?.toString() ?? 'Credor';
                          final isCatalogo =
                              credorEhCatalogoPlaceholder(credor);
                          final tituloCredor = isCatalogo
                              ? 'Catálogo da ata (itens sem fornecedor)'
                              : razao;
                          final cnpj =
                              credor['cnpj']?.toString() ?? '';
                          final nomeFantasia = credor['nomeFantasia']?.toString();
                          final endereco = credor['endereco']?.toString();
                          final contato = credor['contato']?.toString();
                          final situacao = credor['situacao']?.toString();
                          final repNome = credor['representanteNome']?.toString();
                          final repCpf = credor['representanteCpf']?.toString();
                          final repRg = credor['representanteRg']?.toString();
                          final repContato = credor['representanteContato']?.toString();
                          final repEmail = credor['representanteEmail']?.toString();
                          final itens =
                              credor['itens'] as List<dynamic>? ?? [];
                          final totalFornecedor = _valorTotalCredor(itens);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ExpansionTile(
                              title: Text(
                                tituloCredor,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (isCatalogo)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Text(
                                        'Cadastre credores abaixo e vincule estes itens quando tiver fornecedores na ata.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                                color:
                                                    Colors.grey.shade700),
                                      ),
                                    ),
                                  if (cnpj.isNotEmpty) Text('CNPJ: $cnpj'),
                                  if (nomeFantasia != null && nomeFantasia.isNotEmpty) Text('Nome fantasia: $nomeFantasia'),
                                  if (repNome != null && repNome.isNotEmpty) Text('Representante: $repNome'),
                                  Text(
                                    isCatalogo
                                        ? 'Total no catálogo: R\$ ${formatarMoedaBr(totalFornecedor)}'
                                        : 'Total deste fornecedor: R\$ ${formatarMoedaBr(totalFornecedor)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context).colorScheme.primary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (_metricasUso != null &&
                                      totalFornecedor > 0 &&
                                      credor['id'] != null &&
                                      !isCatalogo) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Uso (OF): ${_pctCredorComprometido(credor['id'] as String, totalFornecedor).toStringAsFixed(1)}% · '
                                      'Recebido: ${_pctCredorRecebido(credor['id'] as String, totalFornecedor).toStringAsFixed(1)}%',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: Colors.grey.shade700),
                                    ),
                                  ],
                                ],
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              icon: const Icon(Icons.send, size: 18),
                                              label: const Text('Emitir OF'),
                                              onPressed: (itens.isEmpty ||
                                                      isCatalogo)
                                                  ? null
                                                  : () =>
                                                      _abrirEmitirOfParaCredor(
                                                          credor),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              icon: const Icon(Icons.inventory_2, size: 18),
                                              label: const Text('Recebimento'),
                                              onPressed: isCatalogo
                                                  ? null
                                                  : () =>
                                                      _abrirRecebimentoParaCredor(
                                                          credor),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (isCatalogo && itens.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 8),
                                          child: OutlinedButton.icon(
                                            icon: const Icon(Icons.link),
                                            label: const Text(
                                                'Vincular itens a um fornecedor'),
                                            onPressed: () =>
                                                _abrirVincularItensCatalogo(
                                                    credor),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  const Color(0xFF1E1E1E),
                                              side: const BorderSide(
                                                  color: Color(0xFF1E1E1E)),
                                            ),
                                          ),
                                        ),
                                      if (!isCatalogo)
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton.icon(
                                            icon: Icon(Icons.person_remove, size: 18, color: Colors.red.shade700),
                                            label: const Text('Excluir fornecedor'),
                                            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
                                            onPressed: () => _excluirCredor(credor),
                                          ),
                                        ),
                                      if (endereco != null && endereco.isNotEmpty) _linha('Endereço', endereco),
                                      if (contato != null && contato.isNotEmpty) _linha('Contato', contato),
                                      if (situacao != null && situacao.isNotEmpty) _linha('Situação', situacao),
                                      if (repCpf != null && repCpf.isNotEmpty) _linha('CPF rep.', mascararCpf(repCpf)),
                                      if (repRg != null && repRg.isNotEmpty) _linha('RG rep.', mascararRg(repRg)),
                                      if (repContato != null && repContato.isNotEmpty) _linha('Contato rep.', repContato),
                                      if (repEmail != null && repEmail.isNotEmpty) _linha('E-mail rep.', repEmail),
                                      const Divider(),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Itens', style: Theme.of(context).textTheme.titleSmall),
                                          TextButton.icon(
                                            icon: const Icon(Icons.add_circle_outline, size: 18),
                                            label: const Text('Cadastrar mais itens'),
                                            onPressed: () async {
                                              final credorId = credor['id'] as String?;
                                              final tipoAta = ata.tipoAta ?? 'medicamento';
                                              if (credorId == null) return;
                                              await Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (context) => SelecionarItensAtaScreen(
                                                    ataId: ata.id!,
                                                    credorId: credorId,
                                                    tipoAta: tipoAta,
                                                    numeroAta: ata.numeroExibicao,
                                                    usuarioLogado: widget.usuarioLogado,
                                                    voltarParaDetalheAta: true,
                                                    apenasItensJaNaAta:
                                                        !credorEhCatalogoPlaceholder(credor),
                                                  ),
                                                ),
                                              );
                                              if (mounted) _carregar();
                                            },
                                          ),
                                        ],
                                      ),
                                      ...itens
                                        .map<Widget>((e) {
                                          final item = Map<String, dynamic>.from(
                                              e is Map ? e : <String, dynamic>{});
                                          final numAta = item['numeroItem'] is int
                                              ? item['numeroItem'] as int
                                              : int.tryParse(item['numeroItem']?.toString() ?? '') ?? 0;
                                          final desc = item['descricao']?.toString() ?? item['nomeItem']?.toString() ?? 'Item $numAta';
                                          final qtd = (item['quantidade'] as num?)?.toDouble() ?? 0.0;
                                          final vUnit = (item['valorUnitario'] as num?)?.toDouble() ?? 0.0;
                                          final vTotal = (item['valorTotal'] as num?)?.toDouble() ?? 0.0;
                                          final isManual = item['tipoItemPadrao'] == 'cadastro_manual' ||
                                              (item['usuarioCadastrouNome'] != null && (item['usuarioCadastrouNome'] as String).isNotEmpty);
                                          final nomeCadastrou = item['usuarioCadastrouNome']?.toString();
                                          final matriculaCadastrou = item['usuarioCadastrouMatricula']?.toString();
                                          final createdAt = item['createdAt'];
                                          DateTime? dt;
                                          if (createdAt != null) {
                                            if (createdAt is DateTime) {
                                              dt = createdAt;
                                            } else if (createdAt is String) {
                                              dt = DateTime.tryParse(createdAt);
                                            }
                                          }
                                          final dataHoraStr = dt != null
                                              ? '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}'
                                              : null;
                                          final itemId = item['id'] as String?;
                                          return Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 8),
                                            child: Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      if (isManual)
                                                        Padding(
                                                          padding: const EdgeInsets.only(bottom: 4),
                                                          child: Chip(
                                                            label: const Text('Cadastro manual', style: TextStyle(fontSize: 11)),
                                                            backgroundColor: Colors.orange.shade100,
                                                            padding: EdgeInsets.zero,
                                                          ),
                                                        ),
                                                      if (numAta > 0)
                                                        Text(
                                                          'Nº na ata: $numAta',
                                                          style: Theme.of(context)
                                                              .textTheme
                                                              .labelMedium
                                                              ?.copyWith(
                                                                fontWeight: FontWeight.w600,
                                                                color: Theme.of(context).colorScheme.primary,
                                                              ),
                                                        ),
                                                      Text(
                                                        desc,
                                                        style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.w500),
                                                      ),
                                                      Text(
                                                        'Qtd: $qtd · Unit: ${nf.format(vUnit)} · Total: ${nf.format(vTotal)}',
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .bodySmall,
                                                      ),
                                                      if ((item['catmedConservacaoLabel'] as String?)?.isNotEmpty == true ||
                                                          (item['catmedAtencaoEspecialLabel'] as String?)?.isNotEmpty == true ||
                                                          (item['catmedClasseTerapeuticaLabel'] as String?)?.isNotEmpty == true) ...[
                                                        const SizedBox(height: 6),
                                                        if ((item['catmedConservacaoLabel'] as String?)?.isNotEmpty == true)
                                                          Row(
                                                            crossAxisAlignment: CrossAxisAlignment.start,
                                                            children: [
                                                              Expanded(
                                                                child: Text(
                                                                  'Conservação: ${item['catmedConservacaoLabel']}',
                                                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.teal.shade800),
                                                                ),
                                                              ),
                                                              if (catmedConservacaoEhTermolabil(item['catmedConservacaoLabel'] as String?))
                                                                Tooltip(
                                                                  message: 'Termolábil',
                                                                  child: Icon(Icons.ac_unit, size: 16, color: Colors.lightBlue.shade700),
                                                                ),
                                                            ],
                                                          ),
                                                        if ((item['catmedAtencaoEspecialLabel'] as String?)?.isNotEmpty == true)
                                                          Text(
                                                            'Atenção especial: ${item['catmedAtencaoEspecialLabel']}',
                                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.teal.shade800),
                                                          ),
                                                        if ((item['catmedClasseTerapeuticaLabel'] as String?)?.isNotEmpty == true)
                                                          Text(
                                                            'Classe terapêutica: ${item['catmedClasseTerapeuticaLabel']}',
                                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.teal.shade800),
                                                          ),
                                                      ],
                                                      if (isManual && (nomeCadastrou != null || matriculaCadastrou != null || dataHoraStr != null))
                                                        Padding(
                                                          padding: const EdgeInsets.only(top: 4),
                                                          child: Text(
                                                            'Cadastrado por ${nomeCadastrou ?? '—'}${matriculaCadastrou != null ? ' ($matriculaCadastrou)' : ''}${dataHoraStr != null ? ' em $dataHoraStr' : ''}',
                                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                if (itemId != null)
                                                  Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      IconButton(
                                                        icon: const Icon(Icons.edit, size: 20),
                                                        tooltip: 'Editar item',
                                                        onPressed: () => _editarItem(item),
                                                      ),
                                                      IconButton(
                                                        icon: Icon(Icons.delete, size: 20, color: Colors.red.shade700),
                                                        tooltip: 'Excluir item',
                                                        onPressed: () => _excluirItem(credor['id'] as String? ?? '', itemId),
                                                      ),
                                                    ],
                                                  ),
                                              ],
                                            ),
                                          );
                                        })
                                        ,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }

  Widget _linha(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black87),
          children: [
            TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.w500)),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
