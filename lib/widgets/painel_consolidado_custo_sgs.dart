import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../modules/custo_unidade/models/custo_unidade_importacao_model.dart';
import '../modules/custo_unidade/repositories/custo_unidade_importacao_repository.dart';
import '../modules/indicasus/models/indicasus_importacao_model.dart';
import '../modules/indicasus/repositories/indicasus_importacao_repository.dart';
import '../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../modules/unidades_lotacao/repositories/gabinete_gestao_hospitalar_repository.dart';
import '../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';

/// Painel consolidado: **custos** (importações ApuraSUS) e **indicadores** (SGS) — gestão hospitalar.
class PainelConsolidadoCustoSgs extends StatefulWidget {
  const PainelConsolidadoCustoSgs({super.key, this.onDadosAtualizados});

  final VoidCallback? onDadosAtualizados;

  @override
  State<PainelConsolidadoCustoSgs> createState() =>
      _PainelConsolidadoCustoSgsState();
}

class _PainelConsolidadoCustoSgsState extends State<PainelConsolidadoCustoSgs> {
  final _repoCusto = CustoUnidadeImportacaoRepository();
  final _repoSgs = IndicasusImportacaoRepository();
  final _repoUnidades = UnidadeHospitalarRepository();
  final _repoGestaoHospitalar = GabineteGestaoHospitalarRepository();
  final _fmtMoeda =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 2);
  final _fmtNumero = NumberFormat.decimalPattern('pt_BR');
  static const List<String> _mesesOrdem = <String>[
    'jan',
    'fev',
    'mar',
    'abr',
    'mai',
    'jun',
    'jul',
    'ago',
    'set',
    'out',
    'nov',
    'dez',
  ];

  bool _carregando = true;
  String? _erro;
  List<UnidadeHospitalarModel> _unidades = [];
  List<CustoUnidadeImportacaoModel> _custo = [];
  List<IndicasusImportacaoModel> _sgs = [];
  int? _anoSelecionado;
  bool _compararAnoAnterior = true;

  /// Vazio = visualizar todas as unidades (gestão). Com IDs = filtrar gráficos/KPI.
  final Set<String> _filtroUnidadesIds = <String>{};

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
      final results = await Future.wait([
        _repoUnidades.getAll(),
        _repoGestaoHospitalar.getUnidadeIds(),
        _repoCusto.getAll(),
        _repoSgs.getAll(),
      ]);
      final todasUnidades = results[0] as List<UnidadeHospitalarModel>;
      final idsGestao = (results[1] as List<String>).toSet();
      final custo = results[2] as List<CustoUnidadeImportacaoModel>;
      final sgs = results[3] as List<IndicasusImportacaoModel>;
      final unidades = todasUnidades
          .where((u) => u.id != null && idsGestao.contains(u.id!))
          .toList()
        ..sort((a, b) => a.nome.compareTo(b.nome));
      final custoGestao =
          custo.where((e) => idsGestao.contains(e.unidadeId)).toList();
      final sgsGestao =
          sgs.where((e) => idsGestao.contains(e.unidadeId)).toList();
      final anos = custoGestao.map((e) => e.anoCompetencia).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
      if (!mounted) return;
      setState(() {
        _unidades = unidades;
        _custo = custoGestao;
        _sgs = sgsGestao;
        _anoSelecionado = anos.isNotEmpty ? anos.first : null;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.toString();
        _carregando = false;
      });
    }
  }

  Map<String, String> get _nomeUnidadePorId => {
        for (final u in _unidades) (u.id ?? ''): u.nome,
      };

  String? _primeiraLetraAlfanum(String p) {
    for (final r in p.runes) {
      final ch = String.fromCharCode(r);
      if (RegExp(r'[A-Za-zÀ-ÿ0-9]').hasMatch(ch)) {
        return ch.toUpperCase();
      }
    }
    return null;
  }

  /// Sigla cadastrada ou abreviação estável (não estoura o layout).
  String _siglaExibicao(UnidadeHospitalarModel u) {
    final raw = u.sigla?.trim();
    if (raw != null && raw.isNotEmpty) return raw.toUpperCase();
    final nome = u.nome.trim();
    if (nome.isEmpty) return '—';
    final parts =
        nome.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      final buf = StringBuffer();
      for (final p in parts) {
        final c = _primeiraLetraAlfanum(p);
        if (c != null) buf.write(c);
        if (buf.length >= 6) break;
      }
      if (buf.isNotEmpty) return buf.toString();
    }
    if (nome.length <= 8) return nome.toUpperCase();
    return '${nome.substring(0, 8).trim()}…';
  }

  String _siglaPorUnidadeId(String unidadeId) {
    for (final u in _unidades) {
      if (u.id == unidadeId) return _siglaExibicao(u);
    }
    final n = _nomeUnidadePorId[unidadeId];
    if (n == null || n.isEmpty) return '—';
    return n.length <= 8 ? n.toUpperCase() : '${n.substring(0, 8)}…';
  }

  /// IDs usados nos cálculos: sem filtro = todas as unidades da gestão.
  Set<String> get _idsFiltroEfetivo {
    if (_filtroUnidadesIds.isEmpty) {
      return _unidades.map((u) => u.id!).toSet();
    }
    return Set<String>.from(_filtroUnidadesIds);
  }

  List<CustoUnidadeImportacaoModel> _importacoesCustoAno(int ano) {
    final ids = _idsFiltroEfetivo;
    return _custo
        .where((e) => e.anoCompetencia == ano && ids.contains(e.unidadeId))
        .toList();
  }

  String _normLinha(String s) {
    return s
        .trim()
        .replaceAll('η', 'ç')
        .replaceAll('α', 'á')
        .replaceAll('ι', 'í')
        .replaceAll('ν', 'ú')
        .replaceAll('σ', 'ó')
        .replaceAll('β', 'â')
        .replaceAll('ϊ', 'ã')
        .replaceAll('Σ', 'Ó');
  }

  bool _ehLinhaResumo(String itemCusto) {
    final n = _normLinha(itemCusto);
    return CustoUnidadeImportacaoModel.itensResumido
        .map(_normLinha)
        .contains(n);
  }

  Map<String, double> _totaisCategoriasResumo(int ano) {
    final out = <String, double>{};
    for (final imp in _importacoesCustoAno(ano)) {
      for (final l in imp.linhasResumido) {
        if (l.itemCusto.toUpperCase().contains('TOTAL GERAL')) continue;
        final k = l.itemCusto.trim();
        out[k] = (out[k] ?? 0) + l.total;
      }
    }
    return out;
  }

  /// Soma subitens sob cada categoria de resumo (uma camada).
  Map<String, Map<String, double>> _subcategoriasPorCategoria(int ano) {
    final global = <String, Map<String, double>>{};
    for (final imp in _importacoesCustoAno(ano)) {
      String? parent;
      for (final l in imp.linhas) {
        final nome = l.itemCusto.trim();
        if (nome.toUpperCase().contains('TOTAL GERAL')) continue;
        if (_ehLinhaResumo(nome)) {
          parent = nome;
          continue;
        }
        if (parent == null) continue;
        final m = global.putIfAbsent(parent, () => <String, double>{});
        m[nome] = (m[nome] ?? 0) + l.total;
      }
    }
    return global;
  }

  String _fmtMoedaCompacta(double v) {
    final abs = v.abs();
    if (abs >= 1e9) return 'R\$ ${(v / 1e9).toStringAsFixed(1)} bi';
    if (abs >= 1e6) return 'R\$ ${(v / 1e6).toStringAsFixed(1)} mi';
    if (abs >= 1e3) return 'R\$ ${(v / 1e3).toStringAsFixed(0)} mil';
    return _fmtMoeda.format(v);
  }

  double _totalAnoImportacao(CustoUnidadeImportacaoModel imp) {
    for (final l in imp.linhasResumido) {
      if (l.itemCusto.toUpperCase().contains('TOTAL GERAL')) return l.total;
    }
    return 0;
  }

  double _totalAnoImportacaoAteMes(
    CustoUnidadeImportacaoModel imp,
    int mesLimite,
  ) {
    for (final l in imp.linhasResumido) {
      if (!l.itemCusto.toUpperCase().contains('TOTAL GERAL')) continue;
      var soma = 0.0;
      for (var i = 0; i < _mesesOrdem.length && i < mesLimite; i++) {
        soma += l.valoresMensais[_mesesOrdem[i]] ?? 0.0;
      }
      return soma;
    }
    return 0;
  }

  List<int> get _anosDisponiveis {
    final anos = _custo.map((e) => e.anoCompetencia).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return anos;
  }

  double _totalConsolidadoAno(int ano) {
    return _importacoesCustoAno(ano)
        .fold(0.0, (s, e) => s + _totalAnoImportacao(e));
  }

  bool _usaComparacaoParcial(int anoSelecionado) {
    return anoSelecionado == DateTime.now().year;
  }

  int _mesLimiteComparacao(int anoSelecionado) {
    return _usaComparacaoParcial(anoSelecionado) ? DateTime.now().month : 12;
  }

  String _labelPeriodoComparacao(int anoSelecionado) {
    final mes = _mesLimiteComparacao(anoSelecionado).clamp(1, 12);
    final abrev = _mesesOrdem[mes - 1];
    return 'jan-$abrev';
  }

  double _totalConsolidadoAnoComparavel(
    int anoAlvo, {
    required int anoSelecionado,
  }) {
    final mesLimite = _mesLimiteComparacao(anoSelecionado);
    return _importacoesCustoAno(anoAlvo).fold(
      0.0,
      (s, e) => s + _totalAnoImportacaoAteMes(e, mesLimite),
    );
  }

  Map<String, double> _totaisCategoriasResumoComparavel(
    int anoAlvo, {
    required int anoSelecionado,
  }) {
    final out = <String, double>{};
    final mesLimite = _mesLimiteComparacao(anoSelecionado);
    for (final imp in _importacoesCustoAno(anoAlvo)) {
      for (final l in imp.linhasResumido) {
        if (l.itemCusto.toUpperCase().contains('TOTAL GERAL')) continue;
        var soma = 0.0;
        for (var i = 0; i < _mesesOrdem.length && i < mesLimite; i++) {
          soma += l.valoresMensais[_mesesOrdem[i]] ?? 0.0;
        }
        final k = l.itemCusto.trim();
        out[k] = (out[k] ?? 0) + soma;
      }
    }
    return out;
  }

  double? _variacaoPercentual(double atual, double anterior) {
    if (anterior == 0) return null;
    return ((atual - anterior) / anterior) * 100;
  }

  List<({String unidadeId, String nome, double total, double? variacao})>
      _rankingAno(int ano) {
    final idsRanking = _idsFiltroEfetivo;
    final porUnidade = <String, double>{};
    final porUnidadeAnterior = <String, double>{};
    for (final id in idsRanking) {
      porUnidade[id] = 0;
      porUnidadeAnterior[id] = 0;
    }
    final mesLimite = _mesLimiteComparacao(ano);
    for (final r in _custo.where((e) => e.anoCompetencia == ano)) {
      if (!idsRanking.contains(r.unidadeId)) continue;
      porUnidade[r.unidadeId] =
          (porUnidade[r.unidadeId] ?? 0) + _totalAnoImportacaoAteMes(r, mesLimite);
    }
    for (final r in _custo.where((e) => e.anoCompetencia == ano - 1)) {
      if (!idsRanking.contains(r.unidadeId)) continue;
      porUnidadeAnterior[r.unidadeId] =
          (porUnidadeAnterior[r.unidadeId] ?? 0) +
              _totalAnoImportacaoAteMes(r, mesLimite);
    }
    final out = porUnidade.entries.map((e) {
      final anterior = porUnidadeAnterior[e.key] ?? 0;
      return (
        unidadeId: e.key,
        nome: _nomeUnidadePorId[e.key] ?? 'Unidade',
        total: e.value,
        variacao: _compararAnoAnterior
            ? _variacaoPercentual(e.value, anterior)
            : null,
      );
    }).toList();
    out.sort((a, b) => b.total.compareTo(a.total));
    return out;
  }

  List<({int ano, double total})> get _serieTemporal {
    final anos = List<int>.from(_anosDisponiveis)..sort();
    return anos
        .map(
          (a) => (
            ano: a,
            total: _usaComparacaoParcial(a)
                ? _totalConsolidadoAnoComparavel(a, anoSelecionado: a)
                : _totalConsolidadoAno(a),
          ),
        )
        .toList();
  }

  void _limparFiltroUnidades() {
    setState(() => _filtroUnidadesIds.clear());
  }

  void _alternarUnidadeNoFiltro(String id) {
    setState(() {
      if (_filtroUnidadesIds.contains(id)) {
        _filtroUnidadesIds.remove(id);
      } else {
        _filtroUnidadesIds.add(id);
      }
    });
  }

  int _unidadesComLancamentoNoAno(int ano) {
    final ids = _idsFiltroEfetivo;
    final mesLimite = _mesLimiteComparacao(ano);
    final comValor = <String>{};
    for (final r in _custo.where((e) => e.anoCompetencia == ano)) {
      if (!ids.contains(r.unidadeId)) continue;
      if (_totalAnoImportacaoAteMes(r, mesLimite) > 0) comValor.add(r.unidadeId);
    }
    return comValor.length;
  }

  @override
  Widget build(BuildContext context) {
    final ano = _anoSelecionado;
    final corPrimaria = Theme.of(context).colorScheme.primary;
    if (_carregando) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_erro != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Erro no painel consolidado: $_erro'),
        ),
      );
    }
    if (_unidades.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Gestão hospitalar',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Nenhuma unidade hospitalar está vinculada à gestão hospitalar '
                '(Gabinete). Configure em "Área de Administradores" → '
                '"Unidades do Gabinete" ou equivalente.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    final totalApurasus = _custo.length;
    final totalSgs = _sgs.length;
    final unidadesComApurasus = _custo.map((e) => e.unidadeId).toSet().length;
    final unidadesComSgs = _sgs.map((e) => e.unidadeId).toSet().length;
    final anoRef = ano ?? (_anosDisponiveis.isNotEmpty ? _anosDisponiveis.first : 0);
    final totalConsolidado = anoRef > 0
        ? _totalConsolidadoAnoComparavel(anoRef, anoSelecionado: anoRef)
        : 0.0;
    final totalAnoAnterior = anoRef > 0
        ? _totalConsolidadoAnoComparavel(anoRef - 1, anoSelecionado: anoRef)
        : 0.0;
    final variacao = _variacaoPercentual(totalConsolidado, totalAnoAnterior);
    final ranking = anoRef > 0
        ? _rankingAno(anoRef)
        : <({String unidadeId, String nome, double total, double? variacao})>[];
    final serie = _serieTemporal;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, outerConstraints) {
            final maxW = outerConstraints.maxWidth;
            final cardResumoW = math.max(
              200.0,
              math.min(320.0, maxW < 360 ? maxW : (maxW - 12) / 2),
            );
            final anoDropW = math.max(160.0, math.min(220.0, maxW));

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Painel consolidado — ApuraSUS (custos) e SGS (indicadores)',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                    IconButton(
                      onPressed: _carregar,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Atualizar dados consolidados',
                    ),
                  ],
                ),
                Text(
                  'Apenas unidades sob gestão hospitalar (Gabinete).',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _cardResumo(
                      context,
                      width: cardResumoW,
                      titulo: 'Bloco custos importados',
                      valor: '${_fmtNumero.format(totalApurasus)} importações',
                      detalhe: '$unidadesComApurasus unidades com dados',
                      icone: Icons.table_chart,
                      cor: Colors.indigo,
                    ),
                    _cardResumo(
                      context,
                      width: cardResumoW,
                      titulo: 'Bloco indicadores',
                      valor: '${_fmtNumero.format(totalSgs)} importações',
                      detalhe: '$unidadesComSgs unidades com dados',
                      icone: Icons.analytics,
                      cor: Colors.teal,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: anoDropW,
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        menuMaxHeight: 280,
                        initialValue: _anoSelecionado,
                        decoration: const InputDecoration(
                          labelText: 'Ano consolidado',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: _anosDisponiveis
                            .map((a) =>
                                DropdownMenuItem(value: a, child: Text('$a')))
                            .toList(),
                        onChanged: (v) => setState(() => _anoSelecionado = v),
                      ),
                    ),
                    FilterChip(
                      selected: _compararAnoAnterior,
                      label: const Text('Comparar com ano anterior (%)'),
                      onSelected: (v) =>
                          setState(() => _compararAnoAnterior = v),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _barraFiltroUnidades(context),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final wide = c.maxWidth > 900;
                    final kpi = _kpiConsolidado(
                      context,
                      totalConsolidado: totalConsolidado,
                      variacao: variacao,
                      unidadesComDados: _unidadesComLancamentoNoAno(anoRef),
                      ano: anoRef,
                      comparacaoParcial: _usaComparacaoParcial(anoRef),
                      periodoComparacao: _labelPeriodoComparacao(anoRef),
                    );
                    final analiseProj = _analiseDetalhadaProjecoes(
                      context,
                      anoRef: anoRef,
                      totalConsolidado: totalConsolidado,
                      variacao: variacao,
                      ranking: ranking,
                      serie: serie,
                    );
                    final timeline =
                        _graficoLinhaTempo(context, serie, corPrimaria);
                    final colunaKpi = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        kpi,
                        const SizedBox(height: 12),
                        analiseProj,
                      ],
                    );
                    return wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: colunaKpi),
                              const SizedBox(width: 12),
                              Expanded(child: timeline),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              kpi,
                              const SizedBox(height: 12),
                              analiseProj,
                              const SizedBox(height: 12),
                              timeline,
                            ],
                          );
                  },
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final wide = c.maxWidth > 900;
                    final rankingW =
                        _graficoRanking(context, ranking, corPrimaria, anoRef);
                    if (anoRef <= 0) return rankingW;
                    final categoriasW =
                        _secaoCategoriasSubcategorias(context, anoRef);
                    return wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: rankingW),
                              const SizedBox(width: 12),
                              Expanded(child: categoriasW),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              rankingW,
                              const SizedBox(height: 12),
                              categoriasW,
                            ],
                          );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cardResumo(
    BuildContext context, {
    required double width,
    required String titulo,
    required String valor,
    required String detalhe,
    required IconData icone,
    required Color cor,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icone, color: cor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: Theme.of(context).textTheme.labelLarge),
                Text(valor,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                Text(detalhe, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiConsolidado(
    BuildContext context, {
    required double totalConsolidado,
    required double? variacao,
    required int unidadesComDados,
    required int ano,
    required bool comparacaoParcial,
    required String periodoComparacao,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final variacaoStr = variacao == null
        ? 'Sem base para comparar'
        : '${variacao >= 0 ? '+' : ''}${variacao.toStringAsFixed(1).replaceAll('.', ',')}% vs ${ano - 1}${comparacaoParcial ? ' ($periodoComparacao)' : ''}';
    final positivo = variacao != null && variacao >= 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primaryContainer.withValues(alpha: 0.45),
            scheme.surfaceContainerHighest.withValues(alpha: 0.4),
          ],
        ),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_outlined, size: 20, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'KPI consolidado — custos (ApuraSUS)',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        letterSpacing: 0.2,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$ano',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _fmtMoeda.format(totalConsolidado),
              maxLines: 1,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                    color: scheme.onSurface,
                    letterSpacing: -0.5,
                  ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$unidadesComDados unidades com dados no ano',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          if (_compararAnoAnterior) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: (positivo ? Colors.green : Colors.orange)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    positivo ? Icons.trending_up : Icons.trending_flat,
                    size: 16,
                    color: positivo ? Colors.green.shade800 : Colors.orange.shade800,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    variacaoStr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: positivo ? Colors.green.shade900 : Colors.orange.shade900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Análise detalhada (média, líder, % categorias) e projeção indicativa para o ano seguinte.
  Widget _analiseDetalhadaProjecoes(
    BuildContext context, {
    required int anoRef,
    required double totalConsolidado,
    required double? variacao,
    required List<
            ({
              String unidadeId,
              String nome,
              double total,
              double? variacao
            })>
        ranking,
    required List<({int ano, double total})> serie,
  }) {
    if (anoRef <= 0) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final uComDados = _unidadesComLancamentoNoAno(anoRef);
    final mediaUnidade = uComDados > 0 ? totalConsolidado / uComDados : 0.0;
    final totaisCat = _totaisCategoriasResumo(anoRef);
    final somaCat = totaisCat.values.fold(0.0, (a, b) => a + b);
    final pctCategorias = <String, double>{};
    if (somaCat > 0) {
      for (final e in totaisCat.entries) {
        pctCategorias[e.key] = (e.value / somaCat) * 100;
      }
    }
    final ordenadasCat = totaisCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final lider = ranking.isNotEmpty ? ranking.first : null;

    double? projYoY;
    if (variacao != null && totalConsolidado > 0) {
      projYoY = totalConsolidado * (1 + variacao / 100);
    }

    double? projSerie;
    if (serie.length >= 2) {
      final ord = List<({int ano, double total})>.from(serie)
        ..sort((a, b) => a.ano.compareTo(b.ano));
      final ant = ord[ord.length - 2];
      final ult = ord.last;
      if (ant.total > 0) {
        final g = (ult.total - ant.total) / ant.total;
        projSerie = ult.total * (1 + g);
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: scheme.surface,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.analytics_outlined, size: 20, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Análise detalhada e projeções',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Com base no escopo e ano selecionados (importações).',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 14),
          Text(
            'Análise detalhada',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
          ),
          const SizedBox(height: 8),
          _linhaAnalise(
            context,
            Icons.balance_outlined,
            'Média por unidade (com dados)',
            _fmtMoeda.format(mediaUnidade),
          ),
          if (lider != null && lider.total > 0) ...[
            const SizedBox(height: 6),
            _linhaAnalise(
              context,
              Icons.emoji_events_outlined,
              'Maior gasto (${_siglaPorUnidadeId(lider.unidadeId)})',
              _fmtMoeda.format(lider.total),
            ),
          ],
          if (ordenadasCat.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Peso das categorias no total das categorias resumidas',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 6),
            ...ordenadasCat.take(5).map(
                  (e) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.key,
                            style: const TextStyle(fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${pctCategorias[e.key]?.toStringAsFixed(1).replaceAll('.', ',') ?? '—'}%',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
          const SizedBox(height: 16),
          Text(
            'Detalhamento de projeções',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Projeções meramente indicativas, não substituem planejamento orçamentário.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
          ),
          const SizedBox(height: 8),
          if (projYoY != null)
            _linhaAnalise(
              context,
              Icons.trending_up,
              'Tendência ${anoRef + 1} (repete o % vs ${anoRef - 1})',
              _fmtMoeda.format(projYoY),
            )
          else if (projSerie != null)
            _linhaAnalise(
              context,
              Icons.show_chart,
              'Tendência ${serie.map((e) => e.ano).reduce(math.max) + 1} (última taxa na série)',
              _fmtMoeda.format(projSerie),
            )
          else
            Text(
              'Inclua mais anos de histórico ou comparativo com o ano anterior para exibir uma projeção numérica.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.outline,
                  ),
            ),
          if (projYoY != null && projSerie != null) ...[
            const SizedBox(height: 6),
            _linhaAnalise(
              context,
              Icons.multiline_chart_outlined,
              'Alternativa (última taxa na linha do tempo)',
              _fmtMoeda.format(projSerie),
            ),
          ],
        ],
      ),
    );
  }

  Widget _linhaAnalise(
    BuildContext context,
    IconData icon,
    String label,
    String valor,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: scheme.primary.withValues(alpha: 0.85)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  height: 1.35,
                ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          valor,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
      ],
    );
  }

  Widget _barraFiltroUnidades(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final prim = scheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.filter_alt_outlined, size: 20, color: prim),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Visualização por unidade',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              TextButton.icon(
                onPressed: _limparFiltroUnidades,
                icon: Icon(Icons.select_all, size: 18, color: prim),
                label: Text('Selecionar todas', style: TextStyle(color: prim)),
              ),
            ],
          ),
          Text(
            _filtroUnidadesIds.isEmpty
                ? 'Todas as unidades no escopo. Toque para filtrar.'
                : '${_filtroUnidadesIds.length} unidade(s) no filtro.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 154,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _unidades.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final u = _unidades[i];
                final id = u.id!;
                final selected = _filtroUnidadesIds.isEmpty ||
                    _filtroUnidadesIds.contains(id);
                final url = _repoUnidades.logoPublicUrl(u.logoUrl);
                return InkWell(
                  onTap: () => _alternarUnidadeNoFiltro(id),
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 108,
                    padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? prim : scheme.outlineVariant,
                        width: selected ? 2.5 : 1,
                      ),
                      color: selected
                          ? prim.withValues(alpha: 0.14)
                          : Colors.transparent,
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: prim.withValues(alpha: 0.18),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Center(
                            child: Container(
                              width: double.infinity,
                              constraints: const BoxConstraints(maxHeight: 92),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest
                                    .withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.all(4),
                              child: url.isNotEmpty
                                  ? Image.network(
                                      url,
                                      fit: BoxFit.contain,
                                      alignment: Alignment.center,
                                      errorBuilder: (_, __, ___) => Icon(
                                        Icons.local_hospital,
                                        size: 48,
                                        color: scheme.primary,
                                      ),
                                    )
                                  : Icon(
                                      Icons.local_hospital,
                                      size: 48,
                                      color: scheme.primary,
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Tooltip(
                          message: u.nome,
                          waitDuration: const Duration(milliseconds: 400),
                          child: Text(
                            _siglaExibicao(u),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              height: 1.1,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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

  Widget _secaoCategoriasSubcategorias(BuildContext context, int ano) {
    final totais = _totaisCategoriasResumoComparavel(ano, anoSelecionado: ano);
    final subs = _subcategoriasPorCategoria(ano);
    if (totais.isEmpty) {
      return const SizedBox.shrink();
    }
    final entries = totais.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.pie_chart_outline_rounded,
                  size: 20, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Categorias de gasto',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'ApuraSUS · expanda para ver subcategorias de gasto',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 12),
          ...entries.map((e) {
            final subMap = subs[e.key] ?? {};
            final subList = subMap.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  tilePadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  childrenPadding: const EdgeInsets.only(bottom: 8),
                  shape: const RoundedRectangleBorder(),
                  collapsedShape: const RoundedRectangleBorder(),
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: scheme.primaryContainer.withValues(alpha: 0.8),
                    child: Icon(
                      Icons.folder_outlined,
                      size: 18,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  title: Text(
                    e.key,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _fmtMoeda.format(e.value),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  iconColor: scheme.primary,
                  collapsedIconColor: scheme.primary,
                  children: subList.isEmpty
                      ? [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Sem detalhamento de subitens nesta importação.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ),
                        ]
                      : subList
                          .map(
                            (s) => ListTile(
                              dense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              title: Text(
                                s.key,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.25,
                                ),
                              ),
                              trailing: Text(
                                _fmtMoeda.format(s.value),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                ),
              ),
            );
          }),
          const SizedBox(height: 10),
          _analiseCategoriasAnoAAno(context, ano, entries),
        ],
      ),
    );
  }

  Widget _analiseCategoriasAnoAAno(
    BuildContext context,
    int ano,
    List<MapEntry<String, double>> entriesAtuais,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final totaisAnoAnterior =
        _totaisCategoriasResumoComparavel(ano - 1, anoSelecionado: ano);
    final totalAtual = entriesAtuais.fold<double>(0.0, (s, e) => s + e.value);
    final comparacaoParcial = _usaComparacaoParcial(ano);
    final periodo = _labelPeriodoComparacao(ano);

    String pct(double? v) {
      if (v == null) return 'Sem base';
      final sinal = v >= 0 ? '+' : '';
      return '$sinal${v.toStringAsFixed(1).replaceAll('.', ',')}%';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Análise de categorias (ano a ano)',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Participação no total e variação vs ${ano - 1}${comparacaoParcial ? ' ($periodo)' : ''}.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 10),
          ...entriesAtuais.take(5).map((e) {
            final ant = totaisAnoAnterior[e.key] ?? 0.0;
            final variacao =
                ant > 0 ? ((e.value - ant) / ant) * 100 : null;
            final share = totalAtual > 0 ? (e.value / totalAtual) * 100 : 0.0;
            final positivo = variacao != null && variacao >= 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        Text(
                          '${_fmtMoeda.format(e.value)} · ${share.toStringAsFixed(1).replaceAll('.', ',')}% do total',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: variacao == null
                          ? scheme.surfaceContainerHighest
                          : (positivo
                              ? Colors.green.withValues(alpha: 0.16)
                              : Colors.red.withValues(alpha: 0.14)),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${pct(variacao)} vs ${ano - 1}${comparacaoParcial ? ' ($periodo)' : ''}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: variacao == null
                                ? scheme.onSurfaceVariant
                                : (positivo ? Colors.green[800] : Colors.red[800]),
                          ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _graficoRanking(
    BuildContext context,
    List<({String unidadeId, String nome, double total, double? variacao})> dados,
    Color cor,
    int anoRef,
  ) {
    if (dados.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Sem dados de ranking para o ano selecionado.'),
        ),
      );
    }
    final maxV = dados.map((e) => e.total).fold(0.0, math.max);
    final altura = math.min(540.0, 44.0 * dados.length + 28);
    final scheme = Theme.of(context).colorScheme;
    final comparacaoParcial = _usaComparacaoParcial(anoRef);
    final periodo = _labelPeriodoComparacao(anoRef);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.leaderboard_outlined, size: 20, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ranking por gasto',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Maior → menor · valores consolidados',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: altura,
            child: ListView.builder(
              itemCount: dados.length,
              itemBuilder: (context, i) {
                final d = dados[i];
                final pos = i + 1;
                final frac = maxV > 0 ? (d.total / maxV).clamp(0.0, 1.0) : 0.0;
                final varTxt = (d.variacao == null || !_compararAnoAnterior)
                    ? null
                    : '${d.variacao! >= 0 ? '+' : ''}${d.variacao!.toStringAsFixed(1).replaceAll('.', ',')}% vs ano anterior${comparacaoParcial ? ' ($periodo)' : ''}';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '#$pos',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: pos <= 3
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 64,
                        child: Tooltip(
                          message: d.nome,
                          waitDuration: const Duration(milliseconds: 400),
                          child: Text(
                            _siglaPorUnidadeId(d.unidadeId),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, c) {
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.centerLeft,
                                children: [
                                  Container(
                                    height: 30,
                                    width: c.maxWidth,
                                    decoration: BoxDecoration(
                                      color: scheme.surfaceContainerHighest
                                          .withValues(alpha: 0.55),
                                    ),
                                  ),
                                  if (d.total > 0)
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: frac,
                                        alignment: Alignment.centerLeft,
                                        child: Container(
                                          height: 30,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                cor,
                                                cor.withValues(alpha: 0.72),
                                              ],
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: cor.withValues(alpha: 0.25),
                                                blurRadius: 4,
                                                offset: const Offset(0, 1),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 148,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                _fmtMoeda.format(d.total),
                                textAlign: TextAlign.right,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            if (varTxt != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    varTxt,
                                    textAlign: TextAlign.right,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 10,
                                      height: 1.1,
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _graficoLinhaTempo(
    BuildContext context,
    List<({int ano, double total})> serie,
    Color cor,
  ) {
    if (serie.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Sem linha do tempo disponível.'),
        ),
      );
    }
    final maxYRaw = serie.map((e) => e.total).reduce((a, b) => a > b ? a : b);
    final maxY = maxYRaw * 1.12;
    final n = serie.length;
    final maxX = n > 1 ? (n - 1).toDouble() : 1.0;
    final scheme = Theme.of(context).colorScheme;
    final gridColor = scheme.outlineVariant.withValues(alpha: 0.35);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.show_chart_rounded, size: 20, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _filtroUnidadesIds.isEmpty
                      ? 'Linha do tempo (todas as unidades)'
                      : 'Linha do tempo (unidades filtradas)',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Evolução do total consolidado por ano',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 290,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: maxX,
                minY: 0,
                maxY: maxY <= 0 ? 1 : maxY,
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    tooltipBgColor: scheme.primary,
                    getTooltipItems: (spots) {
                      return spots.map((s) {
                        final i = s.x.toInt();
                        if (i < 0 || i >= serie.length) return null;
                        return LineTooltipItem(
                          '${serie[i].ano}\n${_fmtMoeda.format(serie[i].total)}',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: List.generate(
                      serie.length,
                      (i) => FlSpot(i.toDouble(), serie[i].total),
                    ),
                    isCurved: true,
                    curveSmoothness: 0.35,
                    gradient: LinearGradient(
                      colors: [cor, cor.withValues(alpha: 0.75)],
                    ),
                    barWidth: 3.5,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, bar, i) {
                        return FlDotCirclePainter(
                          radius: 5,
                          color: cor,
                          strokeWidth: 2,
                          strokeColor: scheme.surface,
                        );
                      },
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          cor.withValues(alpha: 0.22),
                          cor.withValues(alpha: 0.02),
                        ],
                      ),
                    ),
                  ),
                ],
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 58,
                      interval: maxY > 0 ? maxY / 4 : null,
                      getTitlesWidget: (v, _) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(
                          _fmtMoedaCompacta(v),
                          style: TextStyle(
                            fontSize: 10,
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      interval: 1,
                      getTitlesWidget: (v, _) {
                        final i = v.round();
                        if (i < 0 || i >= serie.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${serie[i].ano}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      interval: 1,
                      getTitlesWidget: (v, _) {
                        final i = v.round();
                        if (i < 0 || i >= serie.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _fmtMoedaCompacta(serie[i].total),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY > 0 ? maxY / 4 : null,
                  getDrawingHorizontalLine: (v) => FlLine(
                    color: gridColor,
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _evolucaoAnoAAno(context, serie),
        ],
      ),
    );
  }

  Widget _evolucaoAnoAAno(
    BuildContext context,
    List<({int ano, double total})> serie,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final ordenada = List<({int ano, double total})>.from(serie)
      ..sort((a, b) => a.ano.compareTo(b.ano));

    String pctTxt(double? pct) {
      if (pct == null) return 'Sem base';
      final s = pct >= 0 ? '+' : '';
      return '$s${pct.toStringAsFixed(1).replaceAll('.', ',')}%';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Evolução ano a ano',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Valor consolidado por ano e variação percentual vs ano anterior (ano corrente usa jan-mês atual).',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 10),
          ...List.generate(ordenada.length, (i) {
            final atual = ordenada[i];
            final anterior = i > 0 ? ordenada[i - 1] : null;
            final comparacaoParcial = _usaComparacaoParcial(atual.ano) &&
                anterior != null &&
                anterior.ano == atual.ano - 1;
            final baseAnterior = comparacaoParcial
                ? _totalConsolidadoAnoComparavel(
                    anterior.ano,
                    anoSelecionado: atual.ano,
                  )
                : (anterior?.total ?? 0.0);
            final pct = (anterior != null && baseAnterior > 0)
                ? ((atual.total - baseAnterior) / baseAnterior) * 100
                : null;
            final positivo = pct != null && pct >= 0;
            final periodo = _labelPeriodoComparacao(atual.ano);
            return Padding(
              padding: EdgeInsets.only(bottom: i == ordenada.length - 1 ? 0 : 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Text(
                      '${atual.ano}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _fmtMoeda.format(atual.total),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: pct == null
                          ? scheme.surfaceContainerHighest
                          : (positivo
                              ? Colors.green.withValues(alpha: 0.16)
                              : Colors.red.withValues(alpha: 0.14)),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${pctTxt(pct)} vs ${atual.ano - 1}${comparacaoParcial ? ' ($periodo)' : ''}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: pct == null
                                ? scheme.onSurfaceVariant
                                : (positivo ? Colors.green[800] : Colors.red[800]),
                          ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
