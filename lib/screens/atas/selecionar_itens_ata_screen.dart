import 'package:flutter/material.dart';

import '../../modules/atas/ata_credor_catalogo.dart';
import '../../modules/atas/repositories/ata_repository.dart';
import '../../modules/catmed/repositories/catmed_repository.dart';
import '../../modules/renem/repositories/renem_repository.dart';
import 'detalhar_itens_ata_screen.dart';

/// Tela para selecionar itens do banco (medicamento/material/opme). Em seguida abre a etapa de detalhar itens.
///
/// Se [apenasItensJaNaAta] for true, a lista vem só dos itens já cadastrados no **catálogo** desta ata
/// (para vincular a um fornecedor), em vez do CATMED/RENEM completo.
class SelecionarItensAtaScreen extends StatefulWidget {
  const SelecionarItensAtaScreen({
    super.key,
    required this.ataId,
    required this.credorId,
    required this.tipoAta,
    required this.numeroAta,
    this.usuarioLogado,
    this.voltarParaDetalheAta = false,
    this.apenasItensJaNaAta = false,
  });

  final String ataId;
  final String credorId;
  final String tipoAta;
  final String numeroAta;
  final dynamic usuarioLogado;
  /// Quando true, após salvar itens volta para a tela de detalhe da ata em vez do início.
  final bool voltarParaDetalheAta;

  /// Itens já incluídos na ata (catálogo interno), para vincular a um credor real.
  final bool apenasItensJaNaAta;

  @override
  State<SelecionarItensAtaScreen> createState() => _SelecionarItensAtaScreenState();
}

/// Chave estável para um item (persiste entre buscas).
String _chaveItem(Map<String, dynamic> item) {
  final idAta = item['id_item_ata_existente']?.toString();
  if (idAta != null && idAta.isNotEmpty) return 'ata:$idAta';
  final cod = item['codigo']?.toString() ?? '';
  final tipo = item['tipo_item_padrao']?.toString() ?? '';
  return '$cod|$tipo';
}

class _SelecionarItensAtaScreenState extends State<SelecionarItensAtaScreen> {
  final _catmedRepo = CatmedRepository();
  final _renemRepo = RenemRepository();
  final _ataRepo = AtaRepository();

  List<Map<String, dynamic>> _itensBanco = [];
  /// Itens já selecionados (lista mantida entre buscas).
  final List<Map<String, dynamic>> _itensSelecionadosList = [];
  final _termoBusca = TextEditingController();
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregarItens();
  }

  @override
  void dispose() {
    _termoBusca.dispose();
    super.dispose();
  }

  Future<void> _carregarItens() async {
    setState(() {
      _carregando = true;
      _erro = null;
      _itensBanco = [];
    });
    try {
      if (widget.apenasItensJaNaAta) {
        final credores = await _ataRepo.getCredoresComItens(widget.ataId);
        Map<String, dynamic>? catalogCredor;
        for (final c in credores) {
          if (credorEhCatalogoPlaceholder(c)) {
            catalogCredor = c;
            break;
          }
        }
        final rawItens = catalogCredor?['itens'] as List<dynamic>? ?? [];
        final termo = _termoBusca.text.trim().toLowerCase();
        final list = <Map<String, dynamic>>[];
        for (var i = 0; i < rawItens.length; i++) {
          final raw = rawItens[i];
          if (raw is! Map) continue;
          final m = Map<String, dynamic>.from(raw);
          final cod = (m['codigoItemPadrao'] ?? m['codigo'] ?? '').toString();
          final desc = (m['descricao'] ?? m['nomeItem'] ?? '').toString();
          if (termo.isNotEmpty &&
              !desc.toLowerCase().contains(termo) &&
              !cod.toLowerCase().contains(termo)) {
            continue;
          }
          list.add({
            'index': i,
            'codigo': cod,
            'descricao': desc,
            'tipo_item_padrao': (m['tipoItemPadrao'] ?? 'catmed').toString(),
            'catmed_conservacao_label': m['catmedConservacaoLabel'],
            'catmed_atencao_especial_label': m['catmedAtencaoEspecialLabel'],
            'catmed_classe_terapeutica_label': m['catmedClasseTerapeuticaLabel'],
            'id_item_ata_existente': m['id'],
            'numero_item_existente': m['numeroItem'],
            'quantidade_existente': m['quantidade'],
            'valor_unitario_existente': m['valorUnitario'],
            'especificacao_existente': m['especificacao'],
            'marca_fabricante_id_existente': m['marcaFabricanteId'],
            'unidade_medida_id_existente': m['unidadeMedidaId'],
          });
        }
        if (mounted) {
          setState(() {
            _itensBanco = list;
            _carregando = false;
          });
        }
        return;
      }
      if (widget.tipoAta == 'medicamento') {
        final list = await _catmedRepo.getMedicamentos(termoBusca: _termoBusca.text.trim().isEmpty ? null : _termoBusca.text.trim(), limite: 200);
        setState(() {
          _itensBanco = list.asMap().entries.map((e) {
            final m = e.value;
            return {
              'index': e.key,
              'codigo': m.codigoSiag,
              'descricao': m.descritivoTecnico ?? m.codigoSiag,
              'tipo_item_padrao': 'catmed',
              'catmed_conservacao_label': m.conservacaoNome,
              'catmed_atencao_especial_label': m.atencaoEspecialNome,
              'catmed_classe_terapeutica_label': m.classeTerapeuticaNome,
            };
          }).toList();
          _carregando = false;
        });
      } else {
        final list = await _renemRepo.getEquipamentos(
          termoBusca: _termoBusca.text.trim().isEmpty ? null : _termoBusca.text.trim(),
          classificacaoFiltro: widget.tipoAta == 'opme' ? 'OPME' : null,
          limite: 200,
        );
        final listaRenem = list.isNotEmpty
            ? list
            : await _renemRepo.getEquipamentos(termoBusca: _termoBusca.text.trim().isEmpty ? null : _termoBusca.text.trim(), limite: 200);
        setState(() {
          _itensBanco = listaRenem.asMap().entries.map((e) {
            final r = e.value;
            return {
              'index': e.key,
              'codigo': r.codItem,
              'descricao': r.item ?? r.definicao ?? r.codItem,
              'tipo_item_padrao': 'renem',
            };
          }).toList();
          _carregando = false;
        });
      }
    } catch (e) {
      setState(() {
        _erro = e.toString();
        _carregando = false;
      });
    }
  }

  Set<String> get _chavesSelecionadas =>
      _itensSelecionadosList.map((e) => _chaveItem(e)).toSet();

  void _toggleSelecao(Map<String, dynamic> item) {
    final chave = _chaveItem(item);
    setState(() {
      if (_chavesSelecionadas.contains(chave)) {
        _itensSelecionadosList.removeWhere((e) => _chaveItem(e) == chave);
      } else {
        _itensSelecionadosList.add(Map<String, dynamic>.from(item));
      }
    });
  }

  void _irParaDetalharItens() {
    final itensSelecionados = _itensSelecionadosList
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => DetalharItensAtaScreen(
          ataId: widget.ataId,
          credorId: widget.credorId,
          tipoAta: widget.tipoAta,
          numeroAta: widget.numeroAta,
          itensSelecionados: itensSelecionados,
          usuarioLogado: widget.usuarioLogado,
          voltarParaDetalheAta: widget.voltarParaDetalheAta,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tipoLabel = widget.apenasItensJaNaAta
        ? 'Itens já na ata (catálogo — sem fornecedor)'
        : widget.tipoAta == 'medicamento'
            ? 'Medicamentos (CATMED)'
            : widget.tipoAta == 'opme'
                ? 'OPME (RENEM)'
                : 'Material (RENEM)';

    return Scaffold(
      appBar: AppBar(
        title: Text('Itens da ata ${widget.numeroAta}'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _termoBusca,
                    decoration: const InputDecoration(
                      labelText: 'Buscar',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.search),
                    ),
                    onSubmitted: (_) => _carregarItens(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: _carregando ? null : _carregarItens,
                  tooltip: 'Buscar',
                ),
              ],
            ),
          ),
          if (_itensSelecionadosList.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Itens já selecionados (${_itensSelecionadosList.length})',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _itensSelecionadosList.map((item) {
                      final cod = item['codigo']?.toString() ?? '';
                      final desc = (item['descricao']?.toString() ?? '').length > 40
                          ? '${(item['descricao'] as String).substring(0, 40)}...'
                          : (item['descricao']?.toString() ?? '');
                      return Chip(
                        label: Text('$cod – $desc', maxLines: 1, overflow: TextOverflow.ellipsis),
                        deleteIcon: const Icon(Icons.close, size: 18),
                        onDeleted: () => _toggleSelecao(item),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              tipoLabel,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.outline),
            ),
          ),
          const SizedBox(height: 8),
          if (_erro != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(_erro!, style: const TextStyle(color: Colors.red)),
            ),
          Expanded(
            child: _carregando
                ? const Center(child: CircularProgressIndicator())
                : _itensBanco.isEmpty
                    ? Center(
                        child: Text(
                          widget.apenasItensJaNaAta
                              ? 'Nenhum item no catálogo desta ata. Inclua itens no catálogo antes de vincular ao fornecedor.'
                              : 'Nenhum item encontrado. Faça uma busca ou altere o filtro.',
                        ),
                      )
                    : ListView.builder(
                        itemCount: _itensBanco.length,
                        itemBuilder: (context, index) {
                          final item = _itensBanco[index];
                          final codigo = item['codigo'] as String? ?? '';
                          final descricao = item['descricao'] as String? ?? '';
                          final selected = _chavesSelecionadas.contains(_chaveItem(item));
                          return CheckboxListTile(
                            value: selected,
                            onChanged: (_) => _toggleSelecao(item),
                            title: Text(descricao, maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text(codigo, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                          );
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Text('${_itensSelecionadosList.length} item(ns) selecionado(s)', style: Theme.of(context).textTheme.bodyMedium),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _irParaDetalharItens,
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Próximo: detalhar itens'),
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E1E1E)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
