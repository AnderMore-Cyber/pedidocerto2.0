import 'package:flutter/material.dart';

import '../../data/liminar_insumo_descricoes_prefs.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_insumo_padronizacao.dart';
import '../sis_liminar_theme.dart';

/// Padroniza textos de insumo manual em todas as liminares e no histórico local de sugestões.
class SisLiminarInsumoPadronizacaoPage extends StatefulWidget {
  const SisLiminarInsumoPadronizacaoPage({super.key, required this.repo});

  final LiminaresRepository repo;

  @override
  State<SisLiminarInsumoPadronizacaoPage> createState() => _SisLiminarInsumoPadronizacaoPageState();
}

class _SisLiminarInsumoPadronizacaoPageState extends State<SisLiminarInsumoPadronizacaoPage> {
  bool _carregando = true;
  List<String> _descricoes = [];
  Map<String, ({int liminares, int ocorrencias})> _mapa = {};
  String _filtro = '';

  @override
  void initState() {
    super.initState();
    _recarregar();
  }

  Future<void> _recarregar() async {
    setState(() => _carregando = true);
    final prefs = await LiminarInsumoDescricoesPrefs.carregar();
    final mapa = mapaDescricoesInsumoEmLiminares(widget.repo.all);
    final set = <String>{...mapa.keys, ...prefs.map((e) => e.trim()).where((e) => e.isNotEmpty)};
    final list = set.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _mapa = mapa;
      _descricoes = list;
      _carregando = false;
    });
  }

  Future<void> _abrirPadronizar(String descricaoAtual) async {
    final ctrl = TextEditingController();
    final preview = previewPadronizacaoDescricaoInsumo(widget.repo.all, descricaoAtual);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Padronizar insumo'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Texto a corrigir',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(descricaoAtual, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3)),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Novo texto padronizado *',
                  hintText: 'Ex.: Fralda tamanho M',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                textCapitalization: TextCapitalization.sentences,
                autofocus: true,
              ),
              const SizedBox(height: 14),
              Text(
                'Serão atualizadas ${preview.liminaresAfetadas} liminar(es) '
                '(${preview.ocorrenciasItens} linha(s) de insumo com este texto exato). '
                'O histórico local de sugestões também será ajustado.',
                style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade800),
              ),
              if (preview.ocorrenciasItens == 0)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Nenhuma liminar carregada contém este texto; apenas o histórico de sugestões neste aparelho será corrigido.',
                    style: TextStyle(fontSize: 12, height: 1.35, color: Colors.amber.shade900),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final n = ctrl.text.trim();
              if (n.isEmpty || n == descricaoAtual.trim()) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Aplicar em todas'),
          ),
        ],
      ),
    );
    final novo = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || !mounted) return;
    if (novo.isEmpty || novo == descricaoAtual.trim()) return;

    try {
      final r = await widget.repo.padronizarDescricaoInsumoGlobal(
        descricaoAtual: descricaoAtual,
        descricaoNova: novo,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            r.itensAlterados > 0
                ? 'Atualizado: ${r.liminaresAtualizadas} liminar(es), ${r.itensAlterados} insumo(s). Histórico local ajustado.'
                : 'Histórico local de sugestões atualizado (nenhuma liminar continha este texto).',
          ),
        ),
      );
      await _recarregar();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível aplicar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtro = _filtro.trim().toLowerCase();
    final visiveis = filtro.isEmpty
        ? _descricoes
        : _descricoes.where((d) => d.toLowerCase().contains(filtro)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Padronizar insumos (manual)'),
        actions: [
          IconButton(
            tooltip: 'Atualizar lista',
            onPressed: _carregando ? null : _recarregar,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: 'Filtrar descrições',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _filtro = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Escolha um texto para corrigir ou unificar (ex.: trocar grafia errada pelo padrão). '
                    'Todas as liminares com insumo com a mesma descrição exata serão atualizadas.',
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: visiveis.isEmpty
                      ? Center(
                          child: Text(
                            _descricoes.isEmpty
                                ? 'Nenhuma descrição de insumo encontrada no histórico local nem nas liminares carregadas.'
                                : 'Nenhum resultado para o filtro.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: visiveis.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (ctx, i) {
                            final d = visiveis[i];
                            final agg = _mapa[d];
                            final sub = agg == null || (agg.liminares == 0 && agg.ocorrencias == 0)
                                ? 'Apenas histórico local / sugestões'
                                : '${agg.liminares} liminar(es) · ${agg.ocorrencias} ocorrência(s)';
                            return ListTile(
                              title: Text(d, maxLines: 3, overflow: TextOverflow.ellipsis),
                              subtitle: Text(sub),
                              trailing: const Icon(Icons.edit_outlined, color: SisLiminarTheme.primaryBlue),
                              onTap: () => _abrirPadronizar(d),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
