import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../modules/atas/models/ata_credor_item_model.dart';
import '../../modules/atas/repositories/ata_repository.dart';
import '../../modules/marcas_fabricantes/marca_fabricante_utils.dart';
import '../../modules/marcas_fabricantes/models/marca_fabricante_model.dart';
import '../../modules/marcas_fabricantes/repositories/marca_fabricante_repository.dart';
import 'gerenciar_marcas_fabricantes_dialog.dart';
import '../../modules/unidades_medida/models/unidade_medida_model.dart';
import '../../modules/unidades_medida/repositories/unidade_medida_repository.dart';
import '../../modules/catmed/models/catmed_opcao_model.dart';
import '../../utils/input_formatters.dart';

int _proximoNumeroItemLivre(Set<int> usados) {
  for (var n = 1; n < 999999; n++) {
    if (!usados.contains(n)) return n;
  }
  return usados.length + 1;
}

String _formatQuantidadeBr(double q) {
  if (q == q.roundToDouble()) return q.round().toString();
  return q
      .toStringAsFixed(6)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r'\.$'), '')
      .replaceAll('.', ',');
}

/// Dados de um item na etapa de detalhamento (antes de salvar).
class _ItemDetalhe {
  /// Número do item na ata (único entre todos os fornecedores desta ata).
  final TextEditingController numeroItemAta;
  final String codigo;
  final String descricaoInicial;
  final String tipoItemPadrao; // 'catmed' | 'renem' | 'cadastro_manual'
  final TextEditingController nomeItem = TextEditingController();
  final TextEditingController especificacao = TextEditingController();
  final TextEditingController quantidade = TextEditingController();
  final TextEditingController valorUnitario = TextEditingController();
  String? marcaFabricanteId;
  String? unidadeMedidaId;

  /// Snapshot CATMED (somente leitura nesta etapa)
  final String? catmedConservacaoLabel;
  final String? catmedAtencaoEspecialLabel;
  final String? catmedClasseTerapeuticaLabel;

  bool get isCadastroManual => tipoItemPadrao == 'cadastro_manual';

  /// Quando preenchido, o salvamento atualiza a linha existente (ex.: mover do catálogo para um fornecedor).
  final String? idItemAtaExistente;

  _ItemDetalhe({
    required this.numeroItemAta,
    required this.codigo,
    required this.descricaoInicial,
    required this.tipoItemPadrao,
    this.catmedConservacaoLabel,
    this.catmedAtencaoEspecialLabel,
    this.catmedClasseTerapeuticaLabel,
    this.idItemAtaExistente,
    bool prefillExistente = false,
    int? numeroItemExistente,
    double? quantidadeExistente,
    double? valorUnitarioExistente,
    String? especificacaoExistente,
    String? marcaFabricanteIdExistente,
    String? unidadeMedidaIdExistente,
  }) {
    nomeItem.text = descricaoInicial;
    if (prefillExistente) {
      if (numeroItemExistente != null && numeroItemExistente > 0) {
        numeroItemAta.text = '$numeroItemExistente';
      }
      quantidade.text = quantidadeExistente != null
          ? _formatQuantidadeBr(quantidadeExistente)
          : (isCadastroManual ? '' : '0');
      valorUnitario.text = valorUnitarioExistente != null
          ? formatarMoedaBr(valorUnitarioExistente)
          : (isCadastroManual ? '' : '0,00');
      if (especificacaoExistente != null && especificacaoExistente.isNotEmpty) {
        especificacao.text = especificacaoExistente;
      }
      marcaFabricanteId = marcaFabricanteIdExistente;
      unidadeMedidaId = unidadeMedidaIdExistente;
    } else {
      quantidade.text = isCadastroManual ? '' : '0';
      valorUnitario.text = isCadastroManual ? '' : '0,00';
    }
  }

  void dispose() {
    numeroItemAta.dispose();
    nomeItem.dispose();
    especificacao.dispose();
    quantidade.dispose();
    valorUnitario.dispose();
  }

  double get valorTotal {
    final q = double.tryParse(quantidade.text.replaceAll(',', '.')) ?? 0;
    final v = moedaBrParaDouble(valorUnitario.text);
    return q * v;
  }
}

/// Tela para preencher detalhes dos itens selecionados: nome, especificação, marca, unidade, quantidade e valores.
class DetalharItensAtaScreen extends StatefulWidget {
  const DetalharItensAtaScreen({
    super.key,
    required this.ataId,
    required this.credorId,
    required this.tipoAta,
    required this.numeroAta,
    required this.itensSelecionados,
    this.usuarioLogado,
    this.voltarParaDetalheAta = false,
  });

  final String ataId;
  final String credorId;
  final String tipoAta;
  final String numeroAta;
  final List<Map<String, dynamic>> itensSelecionados;
  final dynamic usuarioLogado;

  /// Quando true, após salvar volta para a tela de detalhe da ata (pop 2x).
  final bool voltarParaDetalheAta;

  @override
  State<DetalharItensAtaScreen> createState() => _DetalharItensAtaScreenState();
}

class _DetalharItensAtaScreenState extends State<DetalharItensAtaScreen> {
  final _ataRepo = AtaRepository();
  final _marcaRepo = MarcaFabricanteRepository();
  final _unidadeRepo = UnidadeMedidaRepository();

  final List<_ItemDetalhe> _itens = [];

  /// Lista deduplicada por nome (exibição no dropdown).
  List<MarcaFabricanteModel> _marcas = [];
  List<UnidadeMedidaModel> _unidades = [];
  bool _carregando = true;
  bool _salvando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final results = await Future.wait([
        _marcaRepo.getAll(),
        _unidadeRepo.getAll(),
        _ataRepo.getNumerosItemUsadosNaAta(widget.ataId),
      ]);
      if (!mounted) return;
      _unidades = results[1] as List<UnidadeMedidaModel>;
      final usadosNaAta = Set<int>.from(results[2] as Set<int>);
      for (final row in widget.itensSelecionados) {
        final r = Map<String, dynamic>.from(row);
        final idEx = r['id_item_ata_existente']?.toString();
        final ehExistente = idEx != null && idEx.isNotEmpty;
        int numItem;
        if (ehExistente) {
          final ne = r['numero_item_existente'];
          numItem = ne is int ? ne : int.tryParse(ne?.toString() ?? '') ?? 0;
          if (numItem < 1) {
            numItem = _proximoNumeroItemLivre(usadosNaAta);
            usadosNaAta.add(numItem);
          }
        } else {
          numItem = _proximoNumeroItemLivre(usadosNaAta);
          usadosNaAta.add(numItem);
        }
        final qtdEx = (r['quantidade_existente'] as num?)?.toDouble();
        final vUnitEx = (r['valor_unitario_existente'] as num?)?.toDouble();
        final espEx = r['especificacao_existente']?.toString();
        final marcaEx = r['marca_fabricante_id_existente']?.toString();
        final unidEx = r['unidade_medida_id_existente']?.toString();
        _itens.add(_ItemDetalhe(
          numeroItemAta: TextEditingController(text: '$numItem'),
          codigo: r['codigo'] as String? ?? '',
          descricaoInicial: r['descricao'] as String? ?? '',
          tipoItemPadrao: r['tipo_item_padrao'] as String? ?? '',
          catmedConservacaoLabel: r['catmed_conservacao_label'] as String? ??
              r['catmedConservacaoLabel'] as String?,
          catmedAtencaoEspecialLabel:
              r['catmed_atencao_especial_label'] as String? ??
                  r['catmedAtencaoEspecialLabel'] as String?,
          catmedClasseTerapeuticaLabel:
              r['catmed_classe_terapeutica_label'] as String? ??
                  r['catmedClasseTerapeuticaLabel'] as String?,
          idItemAtaExistente: ehExistente ? idEx : null,
          prefillExistente: ehExistente,
          numeroItemExistente: ehExistente ? numItem : null,
          quantidadeExistente: qtdEx,
          valorUnitarioExistente: vUnitEx,
          especificacaoExistente:
              espEx != null && espEx.isNotEmpty ? espEx : null,
          marcaFabricanteIdExistente:
              marcaEx != null && marcaEx.isNotEmpty ? marcaEx : null,
          unidadeMedidaIdExistente:
              unidEx != null && unidEx.isNotEmpty ? unidEx : null,
        ));
      }
      _reprocessarMarcas(results[0] as List<MarcaFabricanteModel>);
      setState(() => _carregando = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  void _reprocessarMarcas(List<MarcaFabricanteModel> todas) {
    _marcas = dedupeMarcasPorNome(todas);
    final canon = mapMarcaIdParaCanonico(todas);
    for (final row in _itens) {
      final id = row.marcaFabricanteId;
      if (id != null) {
        final c = canon[id];
        if (c != null) row.marcaFabricanteId = c;
      }
    }
  }

  @override
  void dispose() {
    for (final i in _itens) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _confirmarRemoverItem(int index) async {
    if (index < 0 || index >= _itens.length) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover item'),
        content: const Text(
          'Remover este item da lista? Ele não será incluído ao salvar na ata.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      final item = _itens.removeAt(index);
      item.dispose();
    });
  }

  Future<void> _carregarMarcasEUnidades() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final marcas = await _marcaRepo.getAll();
      final unidades = await _unidadeRepo.getAll();
      if (mounted) {
        setState(() {
          _reprocessarMarcas(marcas);
          _unidades = unidades;
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  Future<void> _abrirNovaMarca({String? nomeSugerido}) async {
    final nomeCtrl = TextEditingController(text: nomeSugerido ?? '');
    var similares = <MarcaFabricanteModel>[];
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Nova marca/fabricante'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nomeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nome da marca/fabricante',
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.words,
                  ),
                  if (similares.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Já existe marca registrada compatível com esta:',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.orange.shade800),
                    ),
                    ...similares
                        .take(3)
                        .map((m) => ListTile(dense: true, title: Text(m.nome))),
                    const SizedBox(height: 4),
                    const Text(
                        'Deseja usar uma das acima (selecione no dropdown) ou cadastrar mesmo assim?'),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancelar')),
              if (similares.isEmpty)
                FilledButton(
                  onPressed: () async {
                    final nome = nomeCtrl.text.trim();
                    if (nome.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Informe o nome.')));
                      return;
                    }
                    final exato = await _marcaRepo.getPorNomeExato(nome);
                    if (exato != null) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Esta marca já está cadastrada.'),
                          backgroundColor: Colors.orange));
                      return;
                    }
                    final sim = await _marcaRepo.getSimilares(nome);
                    if (sim.isNotEmpty) {
                      setDialogState(() => similares = sim);
                      return;
                    }
                    await _inserirMarca(nome);
                    if (context.mounted) Navigator.of(context).pop(true);
                  },
                  child: const Text('Cadastrar'),
                )
              else
                FilledButton(
                  onPressed: () async {
                    final nome = nomeCtrl.text.trim();
                    if (nome.isEmpty) return;
                    await _inserirMarca(nome);
                    if (context.mounted) Navigator.of(context).pop(true);
                  },
                  child: const Text('Cadastrar mesmo assim'),
                ),
            ],
          );
        },
      ),
    );
    nomeCtrl.dispose();
    if (result == true && mounted) await _carregarMarcasEUnidades();
  }

  Future<void> _inserirMarca(String nome) async {
    final user = Supabase.instance.client.auth.currentUser;
    final marca = MarcaFabricanteModel(
      nome: nome,
      usuarioCadastrouNome:
          widget.usuarioLogado?.nome ?? user?.userMetadata?['nome']?.toString(),
      usuarioCadastrouMatricula: widget.usuarioLogado?.matricula?.toString(),
      dataHoraRegistro: DateTime.now(),
    );
    await _marcaRepo.insert(marca);
  }

  Future<void> _abrirNovaUnidade() async {
    final siglaCtrl = TextEditingController();
    final nomeCtrl = TextEditingController();
    final detalhesCtrl = TextEditingController();
    final categoriaCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nova unidade de medida'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: siglaCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Sigla (ex.: UN, GAL)',
                      border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(
                  controller: nomeCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Nome', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(
                  controller: detalhesCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Detalhes', border: OutlineInputBorder()),
                  maxLines: 2),
              const SizedBox(height: 12),
              TextField(
                  controller: categoriaCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Categoria', border: OutlineInputBorder())),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () async {
              final sigla = siglaCtrl.text.trim();
              if (sigla.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe a sigla.')));
                return;
              }
              final existente = await _unidadeRepo.getPorSigla(sigla);
              if (existente != null) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Já existe unidade com esta sigla.'),
                    backgroundColor: Colors.orange));
                return;
              }
              final user = Supabase.instance.client.auth.currentUser;
              final u = UnidadeMedidaModel(
                sigla: sigla,
                nome:
                    nomeCtrl.text.trim().isEmpty ? null : nomeCtrl.text.trim(),
                detalhes: detalhesCtrl.text.trim().isEmpty
                    ? null
                    : detalhesCtrl.text.trim(),
                categoria: categoriaCtrl.text.trim().isEmpty
                    ? null
                    : categoriaCtrl.text.trim(),
                usuarioCadastrouNome: widget.usuarioLogado?.nome ??
                    user?.userMetadata?['nome']?.toString(),
                usuarioCadastrouMatricula:
                    widget.usuarioLogado?.matricula?.toString(),
                dataHoraRegistro: DateTime.now(),
              );
              await _unidadeRepo.insert(u);
              if (context.mounted) Navigator.of(context).pop(true);
            },
            child: const Text('Cadastrar'),
          ),
        ],
      ),
    );
    siglaCtrl.dispose();
    nomeCtrl.dispose();
    detalhesCtrl.dispose();
    categoriaCtrl.dispose();
    if (result == true && mounted) await _carregarMarcasEUnidades();
  }

  String? _obterNomeUsuario() =>
      widget.usuarioLogado?.nome ??
      Supabase.instance.client.auth.currentUser?.userMetadata?['nome']
          ?.toString();
  String? _obterMatriculaUsuario() =>
      widget.usuarioLogado?.matricula?.toString();

  Future<void> _salvar() async {
    if (_itens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Adicione ao menos um item (do banco ou cadastro manual).')));
      return;
    }
    final excludeIds =
        _itens.map((e) => e.idItemAtaExistente).whereType<String>().toSet();
    final usadosNoBanco = await _ataRepo.getNumerosItemUsadosNaAta(
      widget.ataId,
      excludeItemIds: excludeIds.isEmpty ? null : excludeIds,
    );
    if (!mounted) return;
    final numerosNesteLote = <int>{};
    for (var idx = 0; idx < _itens.length; idx++) {
      final row = _itens[idx];
      final n = int.tryParse(row.numeroItemAta.text.trim());
      if (n == null || n < 1) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'Linha ${idx + 1}: informe o número do item na ata (inteiro ≥ 1).')));
        return;
      }
      if (numerosNesteLote.contains(n)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'O número $n está repetido nesta lista. Cada item na ata deve ter número único.')));
        return;
      }
      if (usadosNoBanco.contains(n)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'O número $n já está em uso nesta ata por outro fornecedor ou item.')));
        return;
      }
      numerosNesteLote.add(n);
    }

    for (var idx = 0; idx < _itens.length; idx++) {
      final row = _itens[idx];
      if (row.isCadastroManual) {
        if (row.nomeItem.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  'Linha ${idx + 1}: Nome do item é obrigatório no cadastro manual.')));
          return;
        }
        if (row.marcaFabricanteId == null || row.marcaFabricanteId!.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  'Linha ${idx + 1}: Marca/Fabricante é obrigatório no cadastro manual.')));
          return;
        }
        if (row.unidadeMedidaId == null || row.unidadeMedidaId!.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  'Linha ${idx + 1}: Unidade de medida é obrigatória no cadastro manual.')));
          return;
        }
        final q = double.tryParse(row.quantidade.text.replaceAll(',', '.'));
        if (q == null || q <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  'Linha ${idx + 1}: Quantidade é obrigatória no cadastro manual.')));
          return;
        }
        if (moedaBrParaDouble(row.valorUnitario.text) <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  'Linha ${idx + 1}: Valor unitário é obrigatório no cadastro manual.')));
          return;
        }
      }
    }
    setState(() => _salvando = true);
    try {
      final itens = <AtaCredorItemModel>[];
      final nomeUsuario = _obterNomeUsuario();
      final matriculaUsuario = _obterMatriculaUsuario();
      for (final row in _itens) {
        final nItem = int.parse(row.numeroItemAta.text.trim());
        final qtd =
            double.tryParse(row.quantidade.text.replaceAll(',', '.')) ?? 0;
        final vUnit = moedaBrParaDouble(row.valorUnitario.text);
        itens.add(AtaCredorItemModel(
          id: row.idItemAtaExistente,
          ataCredorId: widget.credorId,
          numeroItem: nItem,
          descricao: row.nomeItem.text.trim().isEmpty
              ? null
              : row.nomeItem.text.trim(),
          nomeItem: row.nomeItem.text.trim().isEmpty
              ? null
              : row.nomeItem.text.trim(),
          especificacao: row.especificacao.text.trim().isEmpty
              ? null
              : row.especificacao.text.trim(),
          marcaFabricanteId: row.marcaFabricanteId,
          unidadeMedidaId: row.unidadeMedidaId,
          quantidade: qtd,
          valorUnitario: vUnit,
          valorTotal: row.valorTotal,
          codigoItemPadrao: row.codigo.isEmpty ? null : row.codigo,
          tipoItemPadrao: row.tipoItemPadrao,
          descricaoItemPadrao:
              row.descricaoInicial.isEmpty ? null : row.descricaoInicial,
          usuarioCadastrouNome: row.isCadastroManual ? nomeUsuario : null,
          usuarioCadastrouMatricula:
              row.isCadastroManual ? matriculaUsuario : null,
          catmedConservacaoLabel: row.tipoItemPadrao == 'catmed'
              ? row.catmedConservacaoLabel
              : null,
          catmedAtencaoEspecialLabel: row.tipoItemPadrao == 'catmed'
              ? row.catmedAtencaoEspecialLabel
              : null,
          catmedClasseTerapeuticaLabel: row.tipoItemPadrao == 'catmed'
              ? row.catmedClasseTerapeuticaLabel
              : null,
        ));
      }
      // Dupla checagem de concorrência (outro usuário salvou entre validar e inserir).
      final usadosAgora = await _ataRepo.getNumerosItemUsadosNaAta(
        widget.ataId,
        excludeItemIds: excludeIds.isEmpty ? null : excludeIds,
      );
      for (var i = 0; i < _itens.length; i++) {
        final row = _itens[i];
        if (row.idItemAtaExistente != null) continue;
        final n = int.parse(row.numeroItemAta.text.trim());
        if (usadosAgora.contains(n)) {
          if (mounted) {
            setState(() => _salvando = false);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(
                    'O número $n foi usado por outro cadastro. Atualize os números e tente de novo.'),
                backgroundColor: Colors.red));
          }
          return;
        }
      }
      for (final item in itens) {
        if (item.id != null) {
          await _ataRepo.atualizarItemAtaCredorCompleto(item);
        }
      }
      final novos = itens.where((e) => e.id == null).toList();
      if (novos.isNotEmpty) {
        await _ataRepo.adicionarItensAta(widget.credorId, novos);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Itens salvos na ata.'),
          backgroundColor: Colors.green));
      if (widget.voltarParaDetalheAta) {
        Navigator.of(context).pop();
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return Scaffold(
        appBar: AppBar(
          title: Text('Detalhar itens - ${widget.numeroAta}'),
          actions: const [
            IconButton(
              icon: Icon(Icons.inventory_2_outlined),
              tooltip: 'Gerenciar marcas e fabricantes',
              onPressed: null,
            ),
          ],
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text('Detalhar itens - ${widget.numeroAta}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.inventory_2_outlined),
            tooltip: 'Gerenciar marcas e fabricantes',
            onPressed: () async {
              await showGerenciarMarcasFabricantesDialog(
                context,
                repo: _marcaRepo,
              );
              if (mounted) await _carregarMarcasEUnidades();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (_erro != null)
            Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_erro!, style: const TextStyle(color: Colors.red))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilledButton.icon(
              onPressed: () async {
                try {
                  final usadosDb =
                      await _ataRepo.getNumerosItemUsadosNaAta(widget.ataId);
                  final ocupados = Set<int>.from(usadosDb);
                  for (final i in _itens) {
                    final v = int.tryParse(i.numeroItemAta.text.trim());
                    if (v != null && v > 0) ocupados.add(v);
                  }
                  final next = _proximoNumeroItemLivre(ocupados);
                  if (!mounted) return;
                  setState(() {
                    _itens.add(_ItemDetalhe(
                      numeroItemAta: TextEditingController(text: '$next'),
                      codigo: '',
                      descricaoInicial: '',
                      tipoItemPadrao: 'cadastro_manual',
                    ));
                  });
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text('Erro: $e'),
                        backgroundColor: Colors.red));
                  }
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Adicionar item manual (não está no banco)'),
              style: FilledButton.styleFrom(
                  backgroundColor: Colors.orange.shade700),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _itens.length,
              itemBuilder: (context, index) {
                final row = _itens[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                row.isCadastroManual
                                    ? 'Item (cadastro manual)'
                                    : 'Item do banco',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (row.isCadastroManual) ...[
                              Chip(
                                label: const Text('Cadastro manual',
                                    style: TextStyle(fontSize: 11)),
                                backgroundColor: Colors.orange.shade100,
                                padding: EdgeInsets.zero,
                              ),
                            ],
                            IconButton(
                              icon: Icon(Icons.delete_outline,
                                  color: Colors.red.shade700),
                              tooltip: 'Remover item da lista',
                              onPressed: () => _confirmarRemoverItem(index),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: row.numeroItemAta,
                          decoration: const InputDecoration(
                            labelText: 'Número do item na ata *',
                            hintText: 'Único para toda a ata',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                        if ((row.catmedConservacaoLabel != null &&
                                row.catmedConservacaoLabel!.isNotEmpty) ||
                            (row.catmedAtencaoEspecialLabel != null &&
                                row.catmedAtencaoEspecialLabel!.isNotEmpty) ||
                            (row.catmedClasseTerapeuticaLabel != null &&
                                row.catmedClasseTerapeuticaLabel!
                                    .isNotEmpty)) ...[
                          const SizedBox(height: 8),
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
                                  'Classificações externas (cadastro local / CATMED)',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        color: Colors.teal.shade800,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const SizedBox(height: 6),
                                if (row.catmedConservacaoLabel != null &&
                                    row.catmedConservacaoLabel!.isNotEmpty)
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Conservação: ${row.catmedConservacaoLabel}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      if (catmedConservacaoEhTermolabil(
                                          row.catmedConservacaoLabel))
                                        Tooltip(
                                          message:
                                              'Termolábil — cadeia de frio',
                                          child: Icon(Icons.ac_unit,
                                              size: 18,
                                              color: Colors.lightBlue.shade700),
                                        ),
                                    ],
                                  ),
                                if (row.catmedAtencaoEspecialLabel != null &&
                                    row.catmedAtencaoEspecialLabel!.isNotEmpty)
                                  Text(
                                      'Atenção especial: ${row.catmedAtencaoEspecialLabel}',
                                      style: const TextStyle(fontSize: 12)),
                                if (row.catmedClasseTerapeuticaLabel != null &&
                                    row.catmedClasseTerapeuticaLabel!
                                        .isNotEmpty)
                                  Text(
                                      'Classe terapêutica: ${row.catmedClasseTerapeuticaLabel}',
                                      style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextField(
                          controller: row.nomeItem,
                          decoration: InputDecoration(
                            labelText:
                                'Nome do item${row.isCadastroManual ? ' *' : ''}',
                            border: const OutlineInputBorder(),
                          ),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: row.especificacao,
                          decoration: const InputDecoration(
                              labelText: 'Especificação (se houver)',
                              border: OutlineInputBorder()),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: DropdownButtonFormField<String>(
                                key: ValueKey(
                                    'marca_$index${row.marcaFabricanteId ?? ""}'),
                                initialValue: row.marcaFabricanteId,
                                decoration: InputDecoration(
                                  labelText:
                                      'Marca/Fabricante${row.isCadastroManual ? ' *' : ''}',
                                  border: const OutlineInputBorder(),
                                ),
                                items: _marcas
                                    .where((m) => m.id != null)
                                    .map((m) => DropdownMenuItem(
                                        value: m.id, child: Text(m.nome)))
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => row.marcaFabricanteId = v),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_circle),
                              onPressed: () async {
                                await _abrirNovaMarca();
                                setState(() {});
                              },
                              tooltip: 'Cadastrar nova marca',
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: DropdownButtonFormField<String>(
                                initialValue: row.unidadeMedidaId,
                                decoration: InputDecoration(
                                  labelText:
                                      'Unidade de medida${row.isCadastroManual ? ' *' : ''}',
                                  border: const OutlineInputBorder(),
                                ),
                                items: _unidades
                                    .map((u) => DropdownMenuItem(
                                        value: u.id, child: Text(u.exibicao)))
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => row.unidadeMedidaId = v),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_circle),
                              onPressed: () async {
                                await _abrirNovaUnidade();
                                setState(() {});
                              },
                              tooltip: 'Cadastrar nova unidade',
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: row.quantidade,
                                decoration: InputDecoration(
                                  labelText:
                                      'Quantidade${row.isCadastroManual ? ' *' : ''}',
                                  border: const OutlineInputBorder(),
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'[\d,]')),
                                  QuantidadeInputFormatter(),
                                ],
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: row.valorUnitario,
                                decoration: InputDecoration(
                                  labelText:
                                      'Valor unitário R\$${row.isCadastroManual ? ' *' : ''}',
                                  border: const OutlineInputBorder(),
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [MoedaBrInputFormatter()],
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                            'Valor total: R\$ ${formatarMoedaBr(row.valorTotal)}',
                            style: Theme.of(context).textTheme.titleSmall),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _salvando ? null : _salvar,
              icon: _salvando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save),
              label: Text(_salvando ? 'Salvando...' : 'Salvar itens na ata'),
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1E1E1E),
                  padding: const EdgeInsets.symmetric(vertical: 14)),
            ),
          ),
        ],
      ),
    );
  }
}
