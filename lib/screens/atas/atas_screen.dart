import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../theme/pedido_certo_theme.dart';
import '../../modules/atas/models/ata_model.dart';
import '../../modules/atas/models/ata_uso_metricas.dart';
import '../../modules/atas/repositories/ata_repository.dart';
import '../../modules/atas/repositories/ordem_fornecimento_repository.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../utils/input_formatters.dart';
import 'cadastro_manual_ata_screen.dart';
import 'detalhe_ata_screen.dart';

/// Lista de atas registradas no banco e entrada para cadastro manual de ata.
class AtasScreen extends StatefulWidget {
  const AtasScreen({super.key, this.usuarioLogado, this.onBack});

  final UsuarioModel? usuarioLogado;
  final VoidCallback? onBack;

  @override
  State<AtasScreen> createState() => _AtasScreenState();
}

class _AtasScreenState extends State<AtasScreen> {
  final _repository = AtaRepository();
  final _ofRepository = OrdemFornecimentoRepository();
  bool _carregando = true;
  String? _erro;
  List<AtaModel> _atas = [];
  Map<String, ({double total, int credores})> _totaisPorAta = {};
  /// Por `ata.id`: métricas de OF (comprometido / recebido).
  final Map<String, AtaUsoMetricas> _metricasPorAta = {};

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
      final list = await _repository.getAtas();
      final totais = await _repository.getTotaisECredoresPorAta();
      _metricasPorAta.clear();
      await Future.wait(
        list.where((a) => a.id != null).map((a) async {
          final m = await _ofRepository.getMetricasUsoAta(a.id!);
          _metricasPorAta[a.id!] = m;
        }),
      );
      if (!mounted) return;
      setState(() {
        _atas = list;
        _totaisPorAta = totais;
        _carregando = false;
      });
    } catch (e) {
      setState(() {
        _erro = '$e';
        _carregando = false;
      });
    }
  }

  void _abrirCadastroManual() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CadastroManualAtaScreen(usuarioLogado: widget.usuarioLogado),
      ),
    );
    if (mounted) _carregar();
  }

  void _abrirDetalhe(AtaModel ata) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => DetalheAtaScreen(
          ata: ata,
          onExcluido: _carregar,
          usuarioLogado: widget.usuarioLogado,
        ),
      ),
    ).then((_) {
      if (mounted) _carregar();
    });
  }

  Future<void> _excluir(AtaModel ata) async {
    final info = ata.id != null ? _totaisPorAta[ata.id!] : null;
    final numCredores = info?.credores ?? 0;
    if (numCredores > 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Remova todos os fornecedores da ata antes de excluí-la. Abra os detalhes e exclua cada credor.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir ata'),
        content: Text(
            'Tem certeza que deseja excluir esta ata do banco?\n\n${ata.numeroExibicao}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirm != true || ata.id == null) return;
    try {
      await _repository.deleteAta(ata.id!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ata excluída.')));
        _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao excluir: $e')));
      }
    }
  }

  double _percentualUsoOf(AtaModel ata) {
    final id = ata.id;
    if (id == null) return 0;
    final total = _totaisPorAta[id]?.total ?? 0;
    if (total <= 0) return 0;
    final m = _metricasPorAta[id];
    if (m == null) return 0;
    return ((m.valorComprometidoTotal / total) * 100).clamp(0, 100);
  }

  /// Fundo bem transparente: verde quando pouco uso, âmbar no meio, avermelhado quando “acabando”.
  Color _corFundoPorUso(double percentual0a100) {
    final p = percentual0a100 / 100.0;
    if (p <= 0.01) {
      return const Color(0x1A10B981);
    }
    if (p < 0.40) {
      return const Color(0x1A34D399);
    }
    if (p < 0.70) {
      return const Color(0x26F59E0B);
    }
    return const Color(0x29EF4444);
  }

  ({Color cor, IconData icon, String aviso}) _alertaVigencia(AtaModel ata) {
    final fim = ata.vigenciaFim;
    if (fim == null) {
      return (
        cor: const Color(0xFF6B7280),
        icon: Icons.event_note_outlined,
        aviso: '',
      );
    }
    final hoje = DateTime.now();
    final fimDia = DateTime(fim.year, fim.month, fim.day);
    final hojeDia = DateTime(hoje.year, hoje.month, hoje.day);
    if (fimDia.isBefore(hojeDia)) {
      return (
        cor: const Color(0xFFB91C1C),
        icon: Icons.event_busy,
        aviso: 'Vigência encerrada',
      );
    }
    final dias = fimDia.difference(hojeDia).inDays;
    if (dias <= 30) {
      return (
        cor: const Color(0xFFEA580C),
        icon: Icons.warning_amber_rounded,
        aviso: dias == 0 ? 'Vence hoje' : 'Vence em $dias dia(s)',
      );
    }
    if (dias <= 90) {
      return (
        cor: const Color(0xFFD97706),
        icon: Icons.schedule,
        aviso: 'Vence em $dias dias',
      );
    }
    return (
      cor: const Color(0xFF059669),
      icon: Icons.event_available_outlined,
      aviso: '',
    );
  }

  String _textoVigenciaLegivel(AtaModel ata) {
    final fmt = DateFormat('dd/MM/yyyy');
    if (ata.vigenciaInicio == null && ata.vigenciaFim == null) {
      return 'Vigência não informada';
    }
    final ini =
        ata.vigenciaInicio != null ? fmt.format(ata.vigenciaInicio!) : '?';
    final fim = ata.vigenciaFim != null ? fmt.format(ata.vigenciaFim!) : '?';
    return '$ini — $fim';
  }

  Widget _cardAta(BuildContext context, AtaModel ata) {
    final info = ata.id != null ? _totaisPorAta[ata.id!] : null;
    final valorTotal = info?.total ?? 0.0;
    final temCredores = (info?.credores ?? 0) > 0;
    final pctUso = _percentualUsoOf(ata);
    final usoFrac = (pctUso / 100).clamp(0.0, 1.0);
    final vig = _alertaVigencia(ata);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: _corFundoPorUso(pctUso),
        elevation: 0,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _abrirDetalhe(ata),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 2, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        ata.numeroExibicao,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          height: 1.2,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.more_vert, size: 20),
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'detalhe',
                          child: Text('Ver detalhes'),
                        ),
                        PopupMenuItem(
                          value: 'excluir',
                          enabled: !temCredores,
                          child: Text(
                            temCredores
                                ? 'Excluir (remova os fornecedores antes)'
                                : 'Excluir',
                          ),
                        ),
                      ],
                      onSelected: (v) {
                        if (v == 'detalhe') _abrirDetalhe(ata);
                        if (v == 'excluir') _excluir(ata);
                      },
                    ),
                  ],
                ),
                if (ata.orgao != null && ata.orgao!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      ata.orgao!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(vig.icon, size: 15, color: vig.cor),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _textoVigenciaLegivel(ata),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          if (vig.aviso.isNotEmpty)
                            Text(
                              vig.aviso,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: vig.cor,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Uso (OF) ${pctUso.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: usoFrac,
                    minHeight: 9,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .outline
                        .withValues(alpha: 0.22),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      pctUso >= 70
                          ? Colors.deepOrange
                          : pctUso >= 40
                              ? Colors.amber.shade700
                              : Colors.green.shade600,
                    ),
                  ),
                ),
                if (valorTotal > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    'R\$ ${formatarMoedaBr(valorTotal)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Banco de Atas'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Cadastrar ata (manual)',
            onPressed: _abrirCadastroManual,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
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
                        const SizedBox(height: 16),
                        FilledButton.icon(
                            onPressed: _carregar,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Tentar novamente')),
                      ],
                    ),
                  ),
                )
              : _atas.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.description_outlined,
                                size: 64,
                                color: Theme.of(context)
                                    .colorScheme
                                    .outline
                                    .withValues(alpha: 0.7)),
                            const SizedBox(height: 16),
                            Text(
                              'Nenhuma ata registrada',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Toque em "Cadastrar ata" para registrar uma nova ata manualmente.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            FilledButton.icon(
                              onPressed: _abrirCadastroManual,
                              icon: const Icon(Icons.add),
                              label: const Text('Cadastrar ata (manual)'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(10),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final innerW = constraints.maxWidth;
                          final crossCount = innerW >= 1100
                              ? 4
                              : innerW >= 720
                                  ? 3
                                  : 2;
                          const gap = 8.0;
                          final itemW =
                              (innerW - gap * (crossCount - 1)) / crossCount;
                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (final ata in _atas)
                                SizedBox(
                                  width: itemW,
                                  child: _cardAta(context, ata),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
    );
  }
}
