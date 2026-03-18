import 'package:flutter/material.dart';

import '../modules/cnes/repositories/cnes_leitos_repository.dart';
import '../modules/cnes/repositories/cnes_servicoclassificacao_repository.dart';
import '../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../theme/pedido_certo_theme.dart';

const _mesesNomes = {
  '01': 'Jan', '02': 'Fev', '03': 'Mar', '04': 'Abr', '05': 'Mai', '06': 'Jun',
  '07': 'Jul', '08': 'Ago', '09': 'Set', '10': 'Out', '11': 'Nov', '12': 'Dez',
};

/// Painel consolidado CNES (leitos + serviços/classificações) para a Visão geral.
/// Usa todas as unidades com CNES cadastrado; filtros por unidade, ano e mês.
class PainelConsolidadoCnes extends StatefulWidget {
  const PainelConsolidadoCnes({super.key});

  @override
  State<PainelConsolidadoCnes> createState() => _PainelConsolidadoCnesState();
}

class _PainelConsolidadoCnesState extends State<PainelConsolidadoCnes> {
  final _unidadeRepo = UnidadeHospitalarRepository();
  final _cnesLeitosRepo = CnesLeitosRepository();
  final _cnesServicoRepo = CnesServicoClassificacaoRepository();

  List<UnidadeHospitalarModel> _unidadesComCnes = [];
  bool _inicialCarregando = true;

  String _ano = '2026';
  String? _anoComparacao;
  String? _mesFiltro;
  String? _unidadeFiltroId;

  CnesLeitosConsolidado? _consolidado;
  CnesLeitosConsolidado? _consolidadoComparacao;
  CnesServicoClassificacaoResumo? _resumoServicos;
  bool _dadosCarregando = false;

  static const _anosDisponiveis = ['2026', '2025', '2024', '2023', '2022', '2021'];

  List<String> get _cnesLista {
    List<UnidadeHospitalarModel> sel = _unidadesComCnes;
    if (_unidadeFiltroId != null && _unidadeFiltroId!.isNotEmpty) {
      final u = _unidadesComCnes.cast<UnidadeHospitalarModel?>().firstWhere(
        (x) => x?.id == _unidadeFiltroId,
        orElse: () => null,
      );
      if (u != null && (u.cnes ?? '').trim().isNotEmpty) {
        return [(u.cnes!).trim()];
      }
    }
    return sel.map((u) => (u.cnes!).trim()).toSet().toList();
  }

  @override
  void initState() {
    super.initState();
    _carregarUnidades();
  }

  Future<void> _carregarUnidades() async {
    setState(() => _inicialCarregando = true);
    try {
      final todas = await _unidadeRepo.getAll();
      final comCnes = todas.where((u) => (u.cnes ?? '').trim().isNotEmpty).toList();
      if (mounted) {
        setState(() {
          _unidadesComCnes = comCnes;
          _inicialCarregando = false;
        });
        _carregarDados();
      }
    } catch (_) {
      if (mounted) setState(() => _inicialCarregando = false);
    }
  }

  Future<void> _carregarDados() async {
    final cnesLista = _cnesLista;
    if (cnesLista.isEmpty) {
      setState(() {
        _consolidado = null;
        _consolidadoComparacao = null;
        _resumoServicos = null;
        _dadosCarregando = false;
      });
      return;
    }
    setState(() => _dadosCarregando = true);
    try {
      final rowsLeitos = await _cnesLeitosRepo.getPorCnesListaAno(cnesLista, _ano);
      List<CnesLeitoRow> rowsFiltradas = rowsLeitos;
      if (_unidadeFiltroId != null && _unidadeFiltroId!.isNotEmpty) {
        final u = _unidadesComCnes.cast<UnidadeHospitalarModel?>().firstWhere(
          (x) => x?.id == _unidadeFiltroId,
          orElse: () => null,
        );
        final cnesUn = u?.cnes?.trim();
        if (cnesUn != null && cnesUn.isNotEmpty) {
          rowsFiltradas = rowsLeitos.where((r) => (r.codigoCnes ?? '').trim() == cnesUn).toList();
        }
      }
      final mesFiltro = _mesFiltro == 'todos' ? null : _mesFiltro;
      final cons = CnesLeitosRepository.consolidadoParaMes(
        rowsFiltradas,
        _ano,
        mesFiltro: mesFiltro,
        incluirTimeline: _mesFiltro == 'todos' || mesFiltro == null,
      );
      CnesLeitosConsolidado? consComp;
      if (_anoComparacao != null && _anoComparacao!.isNotEmpty) {
        final rowsComp = await _cnesLeitosRepo.getPorCnesListaAno(cnesLista, _anoComparacao!);
        final rowsCompF = _unidadeFiltroId != null && _unidadeFiltroId!.isNotEmpty
            ? rowsComp.where((r) {
                final u = _unidadesComCnes.cast<UnidadeHospitalarModel?>().firstWhere(
                  (x) => x?.id == _unidadeFiltroId,
                  orElse: () => null,
                );
                final cnesUn = u?.cnes?.trim();
                return cnesUn != null && (r.codigoCnes ?? '').trim() == cnesUn;
              }).toList()
            : rowsComp;
        consComp = CnesLeitosRepository.consolidadoParaMes(rowsCompF, _anoComparacao!, mesFiltro: mesFiltro, incluirTimeline: true);
      }
      // Serviços: respeita o filtro de ano; se não houver dados no ano selecionado, usa o ano mais recente com dados
      List<CnesServicoClassificacaoRow> rowsServicos = await _cnesServicoRepo.getPorCnesListaAno(cnesLista, _ano);
      String anoServicos = _ano;
      if (rowsServicos.isEmpty) {
        final resultRecente = await _cnesServicoRepo.getPorCnesListaAnoMaisRecente(cnesLista);
        rowsServicos = resultRecente.rows;
        anoServicos = resultRecente.ano;
      }
      final resumoServ = rowsServicos.isEmpty
          ? null
          : CnesServicoClassificacaoRepository.resumo(rowsServicos, anoServicos);
      if (mounted) {
        setState(() {
          _consolidado = cons;
          _consolidadoComparacao = consComp;
          _resumoServicos = resumoServ;
          _dadosCarregando = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _dadosCarregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_inicialCarregando) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_unidadesComCnes.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Nenhuma unidade com CNES cadastrado. Cadastre o código CNES nas unidades para ver o painel consolidado.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: PedidoCertoTheme.labelGray),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final twoCols = w >= 900;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Painel consolidado CNES',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF111827),
                  ),
            ),
        const SizedBox(height: 4),
        Text(
          'Leitos e serviços/classificações das unidades (dados CNES). Filtre por unidade, ano e mês.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        Text(
          'Vinculo: CodigoCNES (tabelas CNES) = CNES da unidade. Apenas unidades com CNES cadastrado entram no consolidado.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
        ),
        const SizedBox(height: 16),
            _buildFiltros(),
            const SizedBox(height: 20),
            if (_dadosCarregando)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else if (twoCols)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 1,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildKpis(),
                          if (_consolidadoComparacao != null) ...[
                            const SizedBox(height: 16),
                            _buildKpisComparacao(),
                          ],
                          if (_consolidado?.timelineMeses != null && _consolidado!.timelineMeses!.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            _buildTimeline(),
                          ],
                          if (_consolidado != null && _consolidado!.porTipoLeito != null && _consolidado!.porTipoLeito!.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            _buildPorTipoLeito(),
                          ],
                          if (_consolidadoComparacao != null) ...[
                            const SizedBox(height: 16),
                            _buildComparacao(),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 1,
                    child: _buildCardServicos(),
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildKpis(),
                  if (_consolidadoComparacao != null) ...[
                    const SizedBox(height: 16),
                    _buildKpisComparacao(),
                  ],
                  if (_consolidado?.timelineMeses != null && _consolidado!.timelineMeses!.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildTimeline(),
                  ],
                  if (_consolidado != null && _consolidado!.porTipoLeito != null && _consolidado!.porTipoLeito!.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildPorTipoLeito(),
                  ],
                  if (_consolidadoComparacao != null) ...[
                    const SizedBox(height: 16),
                    _buildComparacao(),
                  ],
                  const SizedBox(height: 20),
                  _buildCardServicos(),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildFiltros() {
    final sel = _unidadesComCnes;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: PedidoCertoTheme.borderGray),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Filtros',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: PedidoCertoTheme.primaryBlue,
                  ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                final narrow = c.maxWidth < 600;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: narrow ? c.maxWidth : 220,
                      child: DropdownButtonFormField<String?>(
                    value: _unidadeFiltroId,
                    decoration: const InputDecoration(
                      labelText: 'Unidade',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todas')),
                      ...sel.map((u) => DropdownMenuItem(
                            value: u.id,
                            child: Text(
                              u.sigla != null && u.sigla!.isNotEmpty ? u.sigla! : u.nome,
                              overflow: TextOverflow.ellipsis,
                            ),
                          )),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _unidadeFiltroId = v;
                        _carregarDados();
                      });
                    },
                  ),
                ),
                SizedBox(
                  width: narrow ? c.maxWidth * 0.45 : 100,
                  child: DropdownButtonFormField<String>(
                    value: _ano,
                    decoration: const InputDecoration(
                      labelText: 'Ano',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: _anosDisponiveis.map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          _ano = v;
                          if (_anoComparacao == v) _anoComparacao = null;
                          _carregarDados();
                        });
                      }
                    },
                  ),
                ),
                SizedBox(
                  width: narrow ? c.maxWidth * 0.45 : 140,
                  child: DropdownButtonFormField<String?>(
                    value: _anoComparacao == _ano ? null : _anoComparacao,
                    decoration: const InputDecoration(
                      labelText: 'Comparar com ano',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('—')),
                      ..._anosDisponiveis.where((a) => a != _ano).map((a) => DropdownMenuItem(value: a, child: Text(a))),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _anoComparacao = v;
                        _carregarDados();
                      });
                    },
                  ),
                ),
                SizedBox(
                  width: narrow ? c.maxWidth : 180,
                  child: DropdownButtonFormField<String?>(
                    value: _mesFiltro,
                    decoration: const InputDecoration(
                      labelText: 'Mês',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Último mês')),
                      const DropdownMenuItem(value: 'todos', child: Text('Todos os meses')),
                      ...List.generate(12, (i) {
                        final mes = (i + 1).toString().padLeft(2, '0');
                        return DropdownMenuItem(value: mes, child: Text('$mes - ${_mesesNomes[mes] ?? mes}'));
                      }),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _mesFiltro = v;
                        _carregarDados();
                      });
                    },
                  ),
                ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpis() {
    final c = _consolidado;
    if (c == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Text(
              'Nenhum dado de leitos CNES para o período.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: PedidoCertoTheme.labelGray),
            ),
          ),
        ),
      );
    }
    final total = c.totalLeitos;
    final sus = c.totalLeitosSus;
    final pctSus = total > 0 ? (sus / total * 100).round() : 0;
    final unidadesComCnes = _cnesLista.length;
    final cons = c;
    return LayoutBuilder(
      builder: (context, ctx) {
        final w = ctx.maxWidth;
        final count = w > 700 ? 4 : (w > 460 ? 3 : 2);
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: count,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: count >= 4 ? 1.45 : 1.35,
          children: [
            _KpiCard(
              titulo: 'Total de leitos',
              valor: '$total',
              subtitulo: 'Ano ${cons.ano} · Mês ${cons.mes}',
              icon: Icons.bed,
              cor: PedidoCertoTheme.primaryBlue,
            ),
            _KpiCard(
              titulo: 'Leitos SUS',
              valor: '$sus',
              subtitulo: 'Conveniados',
              icon: Icons.medical_services,
              cor: PedidoCertoTheme.tealAccent,
            ),
            _KpiCard(
              titulo: '% SUS',
              valor: '$pctSus%',
              subtitulo: 'Sobre total',
              icon: Icons.percent,
              cor: PedidoCertoTheme.successGreen,
            ),
            _KpiCard(
              titulo: 'Unidades com dados',
              valor: '$unidadesComCnes',
              subtitulo: 'CNES no período',
              icon: Icons.business,
              cor: PedidoCertoTheme.warningOrange,
            ),
          ],
        );
      },
    );
  }

  Widget _buildKpisComparacao() {
    final comp = _consolidadoComparacao;
    if (comp == null) return const SizedBox.shrink();
    final total = comp.totalLeitos;
    final sus = comp.totalLeitosSus;
    final pctSus = total > 0 ? (sus / total * 100).round() : 0;
    return LayoutBuilder(
      builder: (context, ctx) {
        final w = ctx.maxWidth;
        final count = w > 500 ? 3 : 2;
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: count,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: count >= 3 ? 1.6 : 1.4,
          children: [
            _KpiCard(
              titulo: 'Total de leitos (${comp.ano})',
              valor: '$total',
              subtitulo: 'Ano comparação · Mês ${comp.mes}',
              icon: Icons.bed,
              cor: PedidoCertoTheme.tealAccent,
            ),
            _KpiCard(
              titulo: 'Leitos SUS (${comp.ano})',
              valor: '$sus',
              subtitulo: 'Conveniados',
              icon: Icons.medical_services,
              cor: PedidoCertoTheme.tealAccent,
            ),
            _KpiCard(
              titulo: '% SUS (${comp.ano})',
              valor: '$pctSus%',
              subtitulo: 'Sobre total',
              icon: Icons.percent,
              cor: PedidoCertoTheme.tealAccent,
            ),
          ],
        );
      },
    );
  }

  Widget _buildTimeline() {
    final meses = _consolidado?.timelineMeses ?? [];
    if (meses.isEmpty) return const SizedBox.shrink();
    final comp = _consolidadoComparacao;
    final mesesComp = comp?.timelineMeses ?? [];
    final todosMeses = <String>{};
    for (final m in meses) { todosMeses.add(m.mes); }
    for (final m in mesesComp) { todosMeses.add(m.mes); }
    final listaMeses = todosMeses.toList()..sort();
    if (listaMeses.isEmpty) return const SizedBox.shrink();

    int valorMes(String mes, List<CnesLeitosMesTimeline>? list) {
      if (list == null) return 0;
      for (final e in list) {
        if (e.mes == mes) return e.totalLeitos;
      }
      return 0;
    }

    final maxVal = listaMeses.fold<int>(0, (acc, mes) {
      final v = valorMes(mes, meses);
      final vc = valorMes(mes, mesesComp);
      final m = v > vc ? v : vc;
      return acc > m ? acc : m;
    });
    final maxY = (maxVal * 1.15).clamp(1.0, double.infinity);
    const barHeight = 140.0;
    const barWidth = 28.0;
    const gap = 6.0;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: PedidoCertoTheme.borderGray),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.timeline, color: PedidoCertoTheme.primaryBlue, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Linha do tempo – Leitos por mês (${_consolidado?.ano ?? ''}${comp != null ? ' vs ${comp.ano}' : ''})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF111827),
                      ),
                ),
              ],
            ),
            if (comp != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 12, height: 12, decoration: BoxDecoration(color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(2)),
                      ),
                      const SizedBox(width: 6),
                      Text('${_consolidado?.ano ?? ''}', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 12, height: 12, decoration: BoxDecoration(color: PedidoCertoTheme.tealAccent.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(2)),
                      ),
                      const SizedBox(width: 6),
                      Text('${comp.ano}', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: listaMeses.map<Widget>((mes) {
                  final v = valorMes(mes, meses);
                  final vc = valorMes(mes, mesesComp);
                  final alt = maxY > 0 ? (v / maxY) * barHeight : 0.0;
                  final altComp = maxY > 0 ? (vc / maxY) * barHeight : 0.0;
                  final temComparacao = comp != null;
                  return Tooltip(
                    message: '${_mesesNomes[mes] ?? mes}: ${_consolidado?.ano ?? ''} = $v leitos${temComparacao ? ' · ${comp.ano} = $vc leitos' : ''}',
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Valores expostos acima das barras
                          SizedBox(
                            height: 22,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: temComparacao
                                  ? [
                                      SizedBox(
                                        width: barWidth,
                                        child: Text(
                                          v > 0 ? '$v' : '',
                                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                color: PedidoCertoTheme.primaryBlue,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 10,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: gap),
                                      SizedBox(
                                        width: barWidth,
                                        child: Text(
                                          vc > 0 ? '$vc' : '',
                                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                color: PedidoCertoTheme.tealAccent,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 10,
                                              ),
                                        ),
                                      ),
                                    ]
                                  : [
                                      Text(
                                        v > 0 ? '$v' : '',
                                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                              color: PedidoCertoTheme.primaryBlue,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 11,
                                            ),
                                      ),
                                    ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                width: barWidth,
                                height: alt.clamp(6.0, barHeight),
                                decoration: BoxDecoration(
                                  color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              if (temComparacao) ...[
                                const SizedBox(width: gap),
                                Container(
                                  width: barWidth,
                                  height: altComp.clamp(6.0, barHeight),
                                  decoration: BoxDecoration(
                                    color: PedidoCertoTheme.tealAccent.withValues(alpha: 0.8),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _mesesNomes[mes] ?? mes,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  fontSize: 10,
                                ),
                          ),
                          if (temComparacao && vc > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              v >= vc
                                  ? '+${((v - vc) / vc * 100).toStringAsFixed(1)}%'
                                  : '${((v - vc) / vc * 100).toStringAsFixed(1)}%',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: v >= vc ? PedidoCertoTheme.successGreen : PedidoCertoTheme.errorRed,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            if (comp != null && _consolidado != null) ...[
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Text(
                'Análise',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF111827),
                    ),
              ),
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final totalAtual = meses.fold<int>(0, (s, m) => s + m.totalLeitos);
                  final totalComp = mesesComp.fold<int>(0, (s, m) => s + m.totalLeitos);
                  final diff = totalAtual - totalComp;
                  final pct = totalComp > 0 ? ((diff / totalComp) * 100) : (totalAtual > 0 ? 100.0 : 0.0);
                  return Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text(
                        'Total ${_consolidado!.ano}: $totalAtual leitos',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                      Text(
                        'Total ${comp.ano}: $totalComp leitos',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                      Text(
                        diff >= 0 ? 'Variação: +$diff (${pct.toStringAsFixed(1)}%)' : 'Variação: $diff (${pct.toStringAsFixed(1)}%)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: diff >= 0 ? PedidoCertoTheme.successGreen : PedidoCertoTheme.errorRed,
                            ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPorTipoLeito() {
    final c = _consolidado;
    final porTipo = c?.porTipoLeito;
    if (porTipo == null || porTipo.isEmpty || c == null) return const SizedBox.shrink();
    final total = c.totalLeitos;
    if (total == 0) return const SizedBox.shrink();
    final detalhe = c.detalhePorTipoLeito;
    final tiposOrdenados = porTipo.keys.toList()..sort((a, b) => (porTipo[b] ?? 0).compareTo(porTipo[a] ?? 0));
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bed, size: 20, color: PedidoCertoTheme.primaryBlue),
                const SizedBox(width: 8),
                Text(
                  'Por tipo e especialidade',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...tiposOrdenados.map((tipo) {
              final qtd = porTipo[tipo] ?? 0;
              final pct = total > 0 ? (qtd / total * 100) : 0.0;
              final itens = detalhe?[tipo];
              final temExplosao = itens != null && itens.isNotEmpty;
              if (temExplosao) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    dividerColor: Colors.transparent,
                    expansionTileTheme: ExpansionTileThemeData(
                      iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                      collapsedIconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
                    childrenPadding: const EdgeInsets.only(left: 32, bottom: 10, top: 4),
                    leading: Icon(Icons.bed, size: 18, color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.8)),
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
                          '$qtd leitos (${pct.toStringAsFixed(1)}%)',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                        ),
                      ],
                    ),
                    children: itens.map((e) {
                      final pctEsp = qtd > 0 ? (e.qtd / qtd * 100) : 0.0;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                e.especialidade,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurface,
                                    ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${e.qtd} (${pctEsp.toStringAsFixed(1)}%)',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.bed, size: 18, color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.8)),
                    const SizedBox(width: 10),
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
                      '$qtd leitos (${pct.toStringAsFixed(1)}%)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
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

  Widget _buildComparacao() {
    final comp = _consolidadoComparacao!;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: PedidoCertoTheme.tealAccent.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ano de comparação ${comp.ano} · Mês ${comp.mes}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: PedidoCertoTheme.tealAccent,
                  ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _chip('Leitos', comp.totalLeitos),
                _chip('SUS', comp.totalLeitosSus),
                if (comp.totalLeitos > 0)
                  _chip('% SUS', (comp.totalLeitosSus / comp.totalLeitos * 100).round()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, num value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: PedidoCertoTheme.tealAccent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text('$label: $value', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
    );
  }

  Widget _buildCardServicos() {
    final r = _resumoServicos;
    final map = r?.classificacaoParaServicos;
    final classificacoes = (map != null && map.isNotEmpty) ? (map.keys.toList()..sort()) : <String>[];
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.teal.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.medical_services_outlined, size: 22, color: Colors.teal),
                const SizedBox(width: 8),
                Text(
                  'Serviços e classificações (CNES_SERVICOCLASSIFICACAO_NOVO)',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Colors.teal.shade700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              r != null
                  ? 'Ano ${r.ano} · CodigoCNES = CNES da unidade. ClassificacaoNome → ServicoNome.'
                  : 'Dados onde CodigoCNES (tabela) = CNES da unidade.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            if (classificacoes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Nenhum registro em CNES_SERVICOCLASSIFICACAO_NOVO para os CNES das unidades (CodigoCNES = CNES da unidade). '
                  'Verifique se o arquivo CNES foi importado com a aba CNES_SERVICOCLASSIFICACAO_NOVO.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              )
            else
              ...classificacoes.take(12).map((classificacao) {
              final servicos = map![classificacao]!;
              return Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
                  childrenPadding: const EdgeInsets.only(left: 12, bottom: 6),
                  leading: Icon(Icons.category_outlined, size: 18, color: Colors.teal.withValues(alpha: 0.8)),
                  title: Text(
                    classificacao,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${servicos.length} serviço(s)',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  children: servicos.take(10).map((s) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(s.servicoNome, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                        ),
                        if (s.qtd > 0) Text('${s.qtd}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: PedidoCertoTheme.labelGray)),
                      ],
                    ),
                  )).toList(),
                ),
              );
            }),
            if (classificacoes.length > 12)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '+ ${classificacoes.length - 12} outra(s) classificação(ões)',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.titulo, required this.valor, required this.subtitulo, required this.icon, required this.cor});
  final String titulo;
  final String valor;
  final String subtitulo;
  final IconData icon;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PedidoCertoTheme.radiusCard),
        side: BorderSide(color: cor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: cor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                  child: Icon(icon, size: 18, color: cor),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    subtitulo,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 10),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                valor,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF111827),
                      fontSize: 22,
                    ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              titulo,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF374151), fontSize: 12),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}
