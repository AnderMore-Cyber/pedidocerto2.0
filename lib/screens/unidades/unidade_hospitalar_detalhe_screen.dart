import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../modules/cnes/repositories/cnes_leitos_repository.dart';
import '../../modules/cnes/repositories/cnes_servicoclassificacao_repository.dart';
import '../../modules/unidades_lotacao/models/secretaria_model.dart';
import '../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../../modules/unidades_lotacao/repositories/secretaria_repository.dart';
import '../../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import 'custo_unidade/dados_unidade_screen.dart';
import 'unidade_blocos_salas_screen.dart';
import 'unidade_hospitalar_form_screen.dart';
import 'unidade_patrimonio_equipamentos_screen.dart';

const _mesesLeitos = {
  '01': 'Jan',
  '02': 'Fev',
  '03': 'Mar',
  '04': 'Abr',
  '05': 'Mai',
  '06': 'Jun',
  '07': 'Jul',
  '08': 'Ago',
  '09': 'Set',
  '10': 'Out',
  '11': 'Nov',
  '12': 'Dez',
};

/// Página de detalhe da unidade hospitalar (somente leitura). Possui botão para abrir a edição.
class UnidadeHospitalarDetalheScreen extends StatefulWidget {
  const UnidadeHospitalarDetalheScreen({
    super.key,
    required this.unidade,
    this.onAtualizado,
  });

  final UnidadeHospitalarModel unidade;
  final VoidCallback? onAtualizado;

  @override
  State<UnidadeHospitalarDetalheScreen> createState() =>
      _UnidadeHospitalarDetalheScreenState();
}

class _UnidadeHospitalarDetalheScreenState
    extends State<UnidadeHospitalarDetalheScreen> {
  final _unidadeRepo = UnidadeHospitalarRepository();
  final _secretariaRepo = SecretariaRepository();
  final _cnesLeitosRepo = CnesLeitosRepository();
  final _cnesServicoRepo = CnesServicoClassificacaoRepository();

  UnidadeHospitalarModel? _unidade;
  SecretariaModel? _secretaria;
  CnesLeitosResumo? _leitosResumo;
  CnesServicoPorServicoResumo? _servicoPorServicoResumo;
  bool _carregando = true;
  bool _leitosCarregando = false;
  bool _servicoClassificacaoCarregando = false;

  @override
  void initState() {
    super.initState();
    _unidade = widget.unidade;
    _carregarDados();
  }

  Future<void> _carregarDados() async {
    setState(() => _carregando = true);
    try {
      SecretariaModel? sec;
      if (widget.unidade.secretariaId.isNotEmpty) {
        sec = await _secretariaRepo.getById(widget.unidade.secretariaId);
      }
      UnidadeHospitalarModel? u = _unidade;
      if (widget.unidade.id != null) {
        u = await _unidadeRepo.getById(widget.unidade.id!);
      }
      setState(() {
        _secretaria = sec;
        _unidade = u ?? widget.unidade;
        _carregando = false;
      });
      _carregarLeitosCnes();
      _carregarServicoClassificacaoCnes();
    } catch (_) {
      setState(() => _carregando = false);
    }
  }

  Future<void> _carregarLeitosCnes() async {
    final cnes = (_unidade ?? widget.unidade).cnes?.trim();
    if (cnes == null || cnes.isEmpty) return;
    setState(() => _leitosCarregando = true);
    try {
      const ano = '2026';
      final rows = await _cnesLeitosRepo.getPorCnesAno(cnes, ano);
      final resumo = CnesLeitosRepository.resumoParaUltimoMes(rows, ano);
      if (mounted) {
        setState(() {
          _leitosResumo = resumo;
          _leitosCarregando = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _leitosCarregando = false);
    }
  }

  Future<void> _carregarServicoClassificacaoCnes() async {
    final cnes = (_unidade ?? widget.unidade).cnes?.trim();
    if (cnes == null || cnes.isEmpty) return;
    setState(() => _servicoClassificacaoCarregando = true);
    try {
      final result = await _cnesServicoRepo.getPorCnesAnoMaisRecente(cnes);
      final resumoPorServico = result.rows.isEmpty
          ? null
          : CnesServicoClassificacaoRepository.resumoPorServico(
              result.rows, result.ano);
      if (mounted) {
        setState(() {
          _servicoPorServicoResumo = resumoPorServico;
          _servicoClassificacaoCarregando = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _servicoClassificacaoCarregando = false);
    }
  }

  Future<void> _abrirDadosUnidade() async {
    final u = _unidade ?? widget.unidade;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => DadosUnidadeScreen(
          unidade: u,
          onAtualizado: widget.onAtualizado,
        ),
      ),
    );
  }

  Future<void> _abrirEdicao() async {
    if (_unidade == null) return;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => UnidadeHospitalarFormScreen(
          unidade: _unidade,
          onSaved: () {
            widget.onAtualizado?.call();
            _carregarDados();
          },
        ),
      ),
    );
    if (ok == true && mounted) {
      widget.onAtualizado?.call();
      _carregarDados();
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = _unidade ?? widget.unidade;
    final logoUrl = u.logoUrl != null && u.logoUrl!.isNotEmpty
        ? _unidadeRepo.logoPublicUrl(u.logoUrl)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(u.nome),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.table_chart),
            tooltip: 'Dados da unidade (importar planilha)',
            onPressed: _carregando ? null : _abrirDadosUnidade,
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Editar unidade',
            onPressed: _carregando ? null : _abrirEdicao,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final paddingH = w < 600 ? 12.0 : (w < 900 ? 20.0 : 28.0);
                final twoCols = w >= 820;
                return SizedBox.expand(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (logoUrl != null && logoUrl.isNotEmpty)
                        Positioned.fill(
                          child: Opacity(
                            opacity: 0.06,
                            child: Image.network(
                              logoUrl,
                              fit: BoxFit.contain,
                              alignment: Alignment.center,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      SingleChildScrollView(
                        padding:
                            EdgeInsets.fromLTRB(paddingH, 16, paddingH, 32),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: w > 1600
                                  ? 1800
                                  : (w > 1400
                                      ? 1600
                                      : (w > 1100 ? 1400 : 1100)),
                            ),
                            child: twoCols
                                ? _buildLayoutLargo(u, paddingH, w)
                                : _buildLayoutColuna(u, paddingH),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _cardBase(Widget child) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildLayoutLargo(
      UnidadeHospitalarModel u, double paddingH, double width) {
    final paineisLadoALado = width >= 1180;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          flex: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: _cardBase(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _titulo('Informações gerais'),
                  _info('Nome', u.nome),
                  if (u.sigla != null && u.sigla!.isNotEmpty)
                    _info('Sigla', u.sigla!),
                  _info('Secretaria', _secretaria?.nome ?? '—'),
                  if (u.descricao != null && u.descricao!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _info('Descrição', u.descricao!),
                  ],
                  if (u.cnes != null && u.cnes!.isNotEmpty)
                    _info('CNES', u.cnes!),
                  if (u.municipio != null && u.municipio!.isNotEmpty)
                    _info('Município', u.municipio!),
                  if (u.telefone != null && u.telefone!.isNotEmpty)
                    _info('Telefone', u.telefone!),
                  if (u.email != null && u.email!.isNotEmpty)
                    _info('E-mail', u.email!),
                  const SizedBox(height: 18),
                  _titulo('Estrutura física'),
                  const SizedBox(height: 4),
                  Text(
                    'Blocos e salas com equipamentos padronizados (RENEM).',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: u.id != null
                            ? () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        UnidadeBlocosSalasScreen(
                                      unidade: u,
                                      onAlterado: widget.onAtualizado,
                                    ),
                                  ),
                                );
                                if (mounted) _carregarDados();
                              }
                            : null,
                        icon: const Icon(Icons.domain, size: 20),
                        label: const Text('Blocos e salas'),
                      ),
                      OutlinedButton.icon(
                        onPressed: u.id != null
                            ? () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        UnidadePatrimonioEquipamentosScreen(
                                      unidade: u,
                                      onAlterado: widget.onAtualizado,
                                    ),
                                  ),
                                );
                                if (mounted) _carregarDados();
                              }
                            : null,
                        icon: const Icon(Icons.inventory_2_outlined, size: 20),
                        label: const Text('Patrimônio'),
                      ),
                      FilledButton.icon(
                        onPressed: _abrirEdicao,
                        icon: const Icon(Icons.edit, size: 20),
                        label: const Text('Editar unidade'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 24),
        Flexible(
          flex: 3,
          child: paineisLadoALado
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildCardLeitosCnes(flex: true),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: _buildCardServicoClassificacaoCnes(),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildCardLeitosCnes(flex: true),
                    const SizedBox(height: 20),
                    _buildCardServicoClassificacaoCnes(),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildLayoutColuna(UnidadeHospitalarModel u, double paddingH) {
    return _cardBase(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _titulo('Informações gerais'),
          _info('Nome', u.nome),
          if (u.sigla != null && u.sigla!.isNotEmpty) _info('Sigla', u.sigla!),
          _info('Secretaria', _secretaria?.nome ?? '—'),
          if (u.descricao != null && u.descricao!.isNotEmpty) ...[
            const SizedBox(height: 6),
            _info('Descrição', u.descricao!),
          ],
          if (u.cnes != null && u.cnes!.isNotEmpty) _info('CNES', u.cnes!),
          if (u.cnes != null && u.cnes!.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildCardLeitosCnes(flex: false),
            const SizedBox(height: 14),
            _buildCardServicoClassificacaoCnes(),
          ],
          if (u.municipio != null && u.municipio!.isNotEmpty)
            _info('Município', u.municipio!),
          if (u.telefone != null && u.telefone!.isNotEmpty)
            _info('Telefone', u.telefone!),
          if (u.email != null && u.email!.isNotEmpty) _info('E-mail', u.email!),
          const SizedBox(height: 18),
          _titulo('Estrutura física'),
          const SizedBox(height: 4),
          Text(
            'Blocos e salas com equipamentos padronizados (RENEM).',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: u.id != null
                    ? () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => UnidadeBlocosSalasScreen(
                              unidade: u,
                              onAlterado: widget.onAtualizado,
                            ),
                          ),
                        );
                        if (mounted) _carregarDados();
                      }
                    : null,
                icon: const Icon(Icons.domain, size: 20),
                label: const Text('Blocos e salas'),
              ),
              OutlinedButton.icon(
                onPressed: u.id != null
                    ? () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) =>
                                UnidadePatrimonioEquipamentosScreen(
                              unidade: u,
                              onAlterado: widget.onAtualizado,
                            ),
                          ),
                        );
                        if (mounted) _carregarDados();
                      }
                    : null,
                icon: const Icon(Icons.inventory_2_outlined, size: 20),
                label: const Text('Patrimônio'),
              ),
              FilledButton.icon(
                onPressed: _abrirEdicao,
                icon: const Icon(Icons.edit, size: 20),
                label: const Text('Editar unidade'),
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _titulo(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 12),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }

  Widget _info(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }

  Widget _buildCardLeitosCnes({bool flex = false}) {
    if (_leitosCarregando) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 12),
            Text('Carregando leitos (CNES)...',
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
    }
    final r = _leitosResumo;
    if (r == null) return const SizedBox.shrink();
    final porTipo = r.porTipoLeito ?? {};
    final labels = porTipo.keys.toList();
    final valores = porTipo.values.map((e) => e.toDouble()).toList();
    final maxY = (valores.isEmpty
            ? 1.0
            : (valores.reduce((a, b) => a > b ? a : b) * 1.2))
        .clamp(1.0, double.infinity);
    final mesLabel = '${r.mes}.${_mesesLeitos[r.mes] ?? r.mes}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
              color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.25)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bed,
                      size: 24, color: PedidoCertoTheme.primaryBlue),
                  const SizedBox(width: 10),
                  Text(
                    'Leitos (dados CNES)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: PedidoCertoTheme.primaryBlue,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Ano ${r.ano} · Mês $mesLabel',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth;
                  final narrow = w < 380;
                  if (narrow) {
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 100),
                          child: _chipLeito('Total de leitos', r.totalLeitos,
                              Icons.bed, null),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 100),
                          child: _chipLeito('Leitos SUS', r.totalLeitosSus,
                              Icons.medical_services, null),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 100),
                          child: _chipLeito(
                            '% SUS',
                            r.totalLeitos > 0
                                ? ((r.totalLeitosSus / r.totalLeitos) * 100)
                                    .round()
                                : 0,
                            Icons.percent,
                            r.totalLeitos > 0
                                ? (r.totalLeitosSus / r.totalLeitos)
                                : 0.0,
                          ),
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(
                          child: _chipLeito('Total de leitos', r.totalLeitos,
                              Icons.bed, null)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _chipLeito('Leitos SUS', r.totalLeitosSus,
                              Icons.medical_services, null)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _chipLeito(
                          '% SUS',
                          r.totalLeitos > 0
                              ? ((r.totalLeitosSus / r.totalLeitos) * 100)
                                  .round()
                              : 0,
                          Icons.percent,
                          r.totalLeitos > 0
                              ? (r.totalLeitosSus / r.totalLeitos)
                              : 0.0,
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (labels.isNotEmpty && valores.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Por tipo de leito',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: flex ? 260 : 200,
                  child: BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY: maxY,
                      titlesData: FlTitlesData(
                        show: true,
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, meta) {
                              final i = v.toInt();
                              if (i >= 0 && i < labels.length) {
                                final lbl = labels[i];
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    lbl.length > 14
                                        ? '${lbl.substring(0, 14)}.'
                                        : lbl,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                );
                              }
                              return const SizedBox.shrink();
                            },
                            reservedSize: 40,
                          ),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 32,
                            interval: (maxY / 6).clamp(1.0, double.infinity),
                            getTitlesWidget: (v, meta) => Text(
                              v.toInt().toString(),
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                      ),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval:
                            (maxY / 6).clamp(1.0, double.infinity),
                        getDrawingHorizontalLine: (value) => FlLine(
                          color: Theme.of(context)
                              .colorScheme
                              .outline
                              .withValues(alpha: 0.15),
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      barGroups: List.generate(valores.length, (i) {
                        return BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: valores[i],
                              color: PedidoCertoTheme.primaryBlue,
                              width: 12,
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(6)),
                              backDrawRodData: BackgroundBarChartRodData(
                                show: true,
                                toY: maxY,
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                          showingTooltipIndicators: [0],
                        );
                      }),
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final idx = group.x;
                            final nome = idx >= 0 && idx < labels.length
                                ? labels[idx]
                                : '';
                            return BarTooltipItem(
                              '$nome\n${rod.toY.toInt()} leitos',
                              const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              _buildExpandableEspecialidades(r),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardServicoClassificacaoCnes() {
    if (_servicoClassificacaoCarregando) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 12),
            Text('Carregando CNES_SERVICOCLASSIFICACAO_NOVO...',
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
    }
    final r = _servicoPorServicoResumo;
    final map = r?.servicoParaClassificacoes ?? {};
    final servicosOrdenados = map.keys.toList()..sort();
    final totalQtd = r?.totalQtd ?? 0;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.teal.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.medical_services_outlined,
                    size: 24, color: Colors.teal),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Serviços e classificações (CNES_SERVICOCLASSIFICACAO_NOVO)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.teal.shade700,
                        ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              r != null
                  ? 'CodigoCNES = CNES da unidade · Ano ${r.ano}'
                  : 'Dados onde CodigoCNES (tabela) = CNES da unidade.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, c) {
                if (c.maxWidth < 320) {
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _chipServico('Total QtdServicoClassificacao', totalQtd),
                      _chipServico(
                          'Serviços (ServicoNome)', servicosOrdenados.length),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(
                      child: _chipServico(
                          'Total QtdServicoClassificacao', totalQtd),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _chipServico(
                          'Serviços (ServicoNome)', servicosOrdenados.length),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            Text(
              'ServicoNome — clique para ver ClassificacaoNome e QtdServicoClassificacao',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            if (servicosOrdenados.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Nenhum registro em CNES_SERVICOCLASSIFICACAO_NOVO para o CNES desta unidade (CodigoCNES = ${(_unidade ?? widget.unidade).cnes ?? "—"}). Importe o arquivo CNES com a aba CNES_SERVICOCLASSIFICACAO_NOVO.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              )
            else
              ...servicosOrdenados.map((servicoNome) {
                final classificacoes = map[servicoNome]!;
                final totalServico =
                    classificacoes.fold<int>(0, (s, e) => s + e.qtd);
                final pct =
                    totalQtd > 0 ? (totalServico / totalQtd * 100) : 0.0;
                return Theme(
                  data: Theme.of(context).copyWith(
                    dividerColor: Colors.transparent,
                    expansionTileTheme: ExpansionTileThemeData(
                      iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                      collapsedIconColor:
                          Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  child: ExpansionTile(
                    tilePadding:
                        const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
                    childrenPadding:
                        const EdgeInsets.only(left: 32, bottom: 10, top: 4),
                    leading: const Icon(Icons.medical_services,
                        size: 20, color: Colors.teal),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            servicoNome,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF111827),
                                ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '$totalServico un. (${pct.toStringAsFixed(1)}%)',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                      ],
                    ),
                    children: classificacoes.map((c) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                c.classificacaoNome,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                    ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              'QtdServicoClassificacao: ${c.qtd}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _chipServico(String label, int valor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.teal.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.summarize, size: 20, color: Colors.teal),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$valor',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF111827),
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipLeito(
      String label, int valor, IconData icon, double? percentValue) {
    final isPercent =
        percentValue != null && percentValue >= 0 && percentValue <= 1;
    final display = isPercent ? '${(percentValue * 100).round()}%' : '$valor';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: PedidoCertoTheme.primaryBlue),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                const SizedBox(height: 2),
                Text(
                  display,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF111827),
                      ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableEspecialidades(CnesLeitosResumo r) {
    final detalhe = r.detalhePorTipoLeito;
    if (detalhe == null || detalhe.isEmpty) return const SizedBox.shrink();
    final total = r.totalLeitos;
    if (total == 0) return const SizedBox.shrink();
    final tiposOrdenados = detalhe.keys.toList()
      ..sort((a, b) =>
          (r.porTipoLeito?[b] ?? 0).compareTo(r.porTipoLeito?[a] ?? 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text(
          'Por tipo e especialidade',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        ...tiposOrdenados.map((tipo) {
          final itens = detalhe[tipo]!;
          final totalTipo = itens.fold<int>(0, (s, e) => s + e.qtd);
          final pctTipo = total > 0 ? (totalTipo / total * 100) : 0.0;
          return Theme(
            data: Theme.of(context).copyWith(
              dividerColor: Colors.transparent,
              expansionTileTheme: ExpansionTileThemeData(
                iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                collapsedIconColor:
                    Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            child: ExpansionTile(
              tilePadding:
                  const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
              childrenPadding:
                  const EdgeInsets.only(left: 32, bottom: 10, top: 4),
              leading: const Icon(Icons.bed,
                  size: 20, color: PedidoCertoTheme.primaryBlue),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      tipo,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF111827),
                          ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '$totalTipo leitos (${pctTipo.toStringAsFixed(1)}%)',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
              children: itens.map((e) {
                final pct = totalTipo > 0 ? (e.qtd / totalTipo * 100) : 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.especialidade,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${e.qtd} (${pct.toStringAsFixed(1)}%)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          );
        }),
      ],
    );
  }
}
