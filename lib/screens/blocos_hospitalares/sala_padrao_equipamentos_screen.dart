import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/renem/models/renem_model.dart';
import '../../modules/renem/repositories/renem_repository.dart';
import '../../modules/salas_hospitalares/models/sala_equipamento_padrao_model.dart';
import '../../modules/salas_hospitalares/models/sala_hospitalar_model.dart';
import '../../modules/salas_hospitalares/repositories/sala_equipamento_padrao_repository.dart';

/// Tela para padronizar equipamentos (RENEM) de um tipo de sala: fixo ou por leito.
class SalaPadraoEquipamentosScreen extends StatefulWidget {
  const SalaPadraoEquipamentosScreen({
    super.key,
    required this.sala,
    this.onAlterado,
  });

  final SalaHospitalarModel sala;
  final VoidCallback? onAlterado;

  @override
  State<SalaPadraoEquipamentosScreen> createState() =>
      _SalaPadraoEquipamentosScreenState();
}

class _SalaPadraoEquipamentosScreenState
    extends State<SalaPadraoEquipamentosScreen> {
  final _repoPadrao = SalaEquipamentoPadraoRepository();
  final _repoRenem = RenemRepository();
  final _nf = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  List<SalaEquipamentoPadraoModel> _lista = [];
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await _repoPadrao.getByIdSala(widget.sala.id);
      final renemByCod = <String, RenemModel>{};
      for (final p in list) {
        if (renemByCod.containsKey(p.codItemRenem)) continue;
        final r = await _repoRenem.getByCodItem(p.codItemRenem);
        if (r != null) renemByCod[p.codItemRenem] = r;
      }
      if (mounted) {
        setState(() {
          _lista = list.map((p) {
            final r = renemByCod[p.codItemRenem];
            return p.copyWith(
              itemRenem: r?.item,
              valorSugeridoRenem: r?.valorSugerido,
            );
          }).toList();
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

  Future<void> _adicionarEquipamento() async {
    final renem = await _escolherEquipamentoRENEM();
    if (renem == null || !mounted) return;
    final jaExiste = _lista.any((p) => p.codItemRenem == renem.codItem);
    if (jaExiste) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Este equipamento já está no padrão.')));
      return;
    }
    final tipoQuantidade = await _escolherFixoOuPorLeito();
    if (tipoQuantidade == null || !mounted) return;
    final quantidade = await _solicitarQuantidade(tipoQuantidade);
    if (quantidade == null || quantidade <= 0 || !mounted) return;
    try {
      await _repoPadrao.insert(SalaEquipamentoPadraoModel(
        idSala: widget.sala.id,
        codItemRenem: renem.codItem,
        tipoQuantidade: tipoQuantidade,
        quantidade: quantidade.toDouble(),
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Equipamento adicionado ao padrão.')));
        widget.onAlterado?.call();
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<RenemModel?> _escolherEquipamentoRENEM() async {
    return showDialog<RenemModel>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DialogBuscarRenem(
        repo: _repoRenem,
        onSelected: (r) => Navigator.of(context).pop(r),
        onCancel: () => Navigator.of(context).pop(),
      ),
    );
  }

  Future<String?> _escolherFixoOuPorLeito() async {
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tipo de quantidade'),
        content: const Text(
          'Este equipamento é fixo (quantidade única na sala) ou por leito (multiplica pela quantidade de leitos)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop('fixo'),
            child: const Text('Fixo'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop('por_leito'),
            child: const Text('Por leito'),
          ),
        ],
      ),
    );
  }

  Future<int?> _solicitarQuantidade(String tipoQuantidade) async {
    final isFixo = tipoQuantidade == 'fixo';
    final c = TextEditingController(text: '1');
    return showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isFixo ? 'Quantidade fixa' : 'Quantidade por leito'),
          content: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: isFixo
                  ? 'Quantidade na sala (ex.: 1)'
                  : 'Quantidade por leito (ex.: 1)',
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final n = int.tryParse(c.text.trim());
                Navigator.of(context).pop(n);
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _remover(SalaEquipamentoPadraoModel p) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover do padrão'),
        content: Text(
          'Remover "${p.itemRenem ?? p.codItemRenem}" do padrão desta sala?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Não'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sim'),
          ),
        ],
      ),
    );
    if (confirm != true || p.id == null) return;
    try {
      await _repoPadrao.delete(p.id!);
      if (mounted) {
        widget.onAlterado?.call();
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Padronizar equipamentos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.sala.nomeSala,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Itens fixos permanecem; por leito multiplicam pela qtd. de leitos ao registrar a sala na unidade.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Equipamentos no padrão (RENEM)',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                FilledButton.icon(
                  onPressed: _adicionarEquipamento,
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('Adicionar equipamento'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _carregando
                ? const Center(child: CircularProgressIndicator())
                : _erro != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_erro!, textAlign: TextAlign.center),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: _carregar,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _lista.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.precision_manufacturing_outlined,
                                    size: 48,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outline
                                        .withValues(alpha: 0.7),
                                  ),
                                  const SizedBox(height: 16),
                                  const Text(
                                    'Nenhum equipamento no padrão.\nToque em "Adicionar equipamento" e busque no RENEM.',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: _lista.length,
                            itemBuilder: (context, i) {
                              final p = _lista[i];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  title: Text(
                                    p.itemRenem ?? p.codItemRenem,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w500),
                                  ),
                                  subtitle: Text(
                                    [
                                      p.isFixo ? 'Fixo' : 'Por leito',
                                      'Qtd: ${p.quantidade.toStringAsFixed(p.quantidade == p.quantidade.round() ? 0 : 1)}',
                                      if (p.valorSugeridoRenem != null)
                                        _nf.format(p.valorSugeridoRenem),
                                    ].join(' · '),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => _remover(p),
                                        tooltip: 'Remover do padrão',
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

/// Expande termos de busca com sinônimos/relacionados para busca avançada RENEM.
/// Ex.: "cama fawler" inclui "hospitalar" para trazer também "Cama Hospitalar".
String _expandirTermosBuscaRenem(String texto) {
  if (texto.trim().isEmpty) return texto;
  final termos = texto.trim().toLowerCase().split(RegExp(r'\s+'));
  const sinonimos = {
    'fawler': ['hospitalar', 'elétrica', 'mecânica'],
    'hospitalar': ['fawler', 'leito'],
    'cama': ['leito'],
    'leito': ['cama', 'hospitalar'],
    'elétrica': ['fawler', 'elétrico'],
    'mecânica': ['fawler', 'mecânico'],
    'monitor': ['monitorização', 'cardíaco'],
    'ventilador': ['respirador', 'ventilação'],
    'bomba': ['infusão', 'seringa'],
  };
  final expandido = <String>{...termos};
  for (final t in termos) {
    final key = t.length > 2 ? t : null;
    if (key != null && sinonimos.containsKey(key)) {
      expandido.addAll(sinonimos[key]!);
    }
  }
  return [...termos, ...expandido.difference(termos.toSet())].join(' ');
}

/// Diálogo para buscar e selecionar um equipamento RENEM.
class _DialogBuscarRenem extends StatefulWidget {
  const _DialogBuscarRenem({
    required this.repo,
    required this.onSelected,
    required this.onCancel,
  });

  final RenemRepository repo;
  final void Function(RenemModel) onSelected;
  final VoidCallback onCancel;

  @override
  State<_DialogBuscarRenem> createState() => _DialogBuscarRenemState();
}

class _DialogBuscarRenemState extends State<_DialogBuscarRenem> {
  final _busca = TextEditingController();
  List<RenemModel> _resultados = [];
  bool _carregando = false;
  bool _jaBuscou = false;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final texto = _busca.text.trim();
    if (texto.isEmpty) {
      setState(() {
        _resultados = [];
        _carregando = false;
        _jaBuscou = false;
      });
      return;
    }
    setState(() => _carregando = true);
    try {
      final termoBusca = _expandirTermosBuscaRenem(texto);
      final list = await widget.repo.getEquipamentos(
        termoBusca: termoBusca,
        limite: 50,
      );
      if (mounted) {
        setState(() {
          _resultados = list;
          _carregando = false;
          _jaBuscou = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _carregando = false;
          _jaBuscou = true;
          _resultados = [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final nf = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 500),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _busca,
                      decoration: const InputDecoration(
                        labelText: 'Buscar equipamento RENEM',
                        border: OutlineInputBorder(),
                        hintText: 'Ex.: cama fawler (busca cama hospitalar também)',
                        helperText: 'Busca avançada: inclui termos relacionados.',
                      ),
                      onSubmitted: (_) => _buscar(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.search),
                    onPressed: _carregando ? null : _buscar,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _resultados.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _jaBuscou
                                  ? 'Nenhum equipamento encontrado para "${_busca.text.trim()}".\nTente outro termo (ex.: cama, monitor, ventilador).'
                                  : 'Digite um termo e aguarde ou clique na lupa para buscar (ex.: cama, fawler).',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: _resultados.length,
                          itemBuilder: (context, i) {
                            final r = _resultados[i];
                            return ListTile(
                              title: Text(r.item ?? r.codItem),
                              subtitle: Text(
                                [
                                  r.codItem,
                                  if (r.valorSugerido != null)
                                    nf.format(r.valorSugerido!),
                                ].join(' · '),
                              ),
                              onTap: () => widget.onSelected(r),
                            );
                          },
                        ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextButton(
                onPressed: widget.onCancel,
                child: const Text('Cancelar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
