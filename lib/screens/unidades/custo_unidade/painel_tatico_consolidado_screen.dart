import 'dart:math' show min;
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../../../data/relatorio_custos_hospitalares_sgs_2025.dart';
import '../../../modules/custo_unidade/models/custo_unidade_importacao_model.dart';
import '../../../modules/custo_unidade/repositories/custo_unidade_importacao_repository.dart';
import '../../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../../../modules/unidades_lotacao/repositories/gabinete_gestao_hospitalar_repository.dart';
import '../../../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../../../services/relatorio_consolidado_pdf_service.dart';
import '../../../widgets/constrained_content.dart';
import 'painel_tatico_consolidado_logic.dart';

/// Resultado do cruzamento do escopo com o relatório SGS 2025 (parcial permitido).
class _Sgs2025Escopo {
  _Sgs2025Escopo({
    required this.linhas,
    required this.unidadesSemCorrespondencia,
    required this.unidadesMesmoHospitalDuplicado,
  });

  final List<HospitalSgs2025Linha> linhas;
  final List<String> unidadesSemCorrespondencia;
  final List<String> unidadesMesmoHospitalDuplicado;

  bool get temAvisos =>
      unidadesSemCorrespondencia.isNotEmpty ||
      unidadesMesmoHospitalDuplicado.isNotEmpty;
}

/// Permite clicar e arrastar no scroll horizontal (web/desktop), não só roda do mouse.
class _DragHorizontalScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

/// Painel Tático consolidado: unidades sob gestão hospitalar, filtro todas/uma e exportação PDF.
class PainelTaticoConsolidadoScreen extends StatefulWidget {
  const PainelTaticoConsolidadoScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<PainelTaticoConsolidadoScreen> createState() =>
      _PainelTaticoConsolidadoScreenState();
}

class _PainelTaticoConsolidadoScreenState
    extends State<PainelTaticoConsolidadoScreen> {
  final _repoCusto = CustoUnidadeImportacaoRepository();
  final _repoUnidades = UnidadeHospitalarRepository();
  final _repoGestao = GabineteGestaoHospitalarRepository();

  bool _carregando = true;
  String? _erro;
  List<UnidadeHospitalarModel> _unidades = [];
  List<CustoUnidadeImportacaoModel> _custo = [];

  /// null = todas as unidades da gestão.
  String? _filtroUnidadeId;
  int? _ano;
  bool _comRh = true;

  static final _fmtMoeda =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 2);
  static final _fmtDataRodape = DateFormat('dd/MM/yyyy', 'pt_BR');

  static const _mesesLabel = [
    'Jan',
    'Fev',
    'Mar',
    'Abr',
    'Mai',
    'Jun',
    'Jul',
    'Ago',
    'Set',
    'Out',
    'Nov',
    'Dez',
  ];

  static const _coresGrafico = [
    Color(0xFF1B4965),
    Color(0xFF2E6B8A),
    Color(0xFF5FA8D3),
    Color(0xFF78B6D4),
  ];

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
        _repoGestao.getUnidadeIds(),
        _repoCusto.getAll(),
      ]);
      final todas = results[0] as List<UnidadeHospitalarModel>;
      final idsGestao = (results[1] as List<String>).toSet();
      final custo = results[2] as List<CustoUnidadeImportacaoModel>;
      final unidades = todas
          .where((u) => u.id != null && idsGestao.contains(u.id!))
          .toList()
        ..sort((a, b) => a.nome.compareTo(b.nome));
      final custoF =
          custo.where((e) => idsGestao.contains(e.unidadeId)).toList();
      final anosBase = custoF.map((e) => e.anoCompetencia).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
      const refSgs = RelatorioCustosHospitalaresSgs2025.anoCompetencia;
      final anosPick = {...anosBase, refSgs}.toList()
        ..sort((a, b) => b.compareTo(a));
      if (!mounted) return;
      setState(() {
        _unidades = unidades;
        _custo = custoF;
        // Abre preferindo o ano do relatório oficial SGS (PDF) quando existir na lista.
        _ano = anosPick.contains(refSgs)
            ? refSgs
            : (anosPick.isNotEmpty ? anosPick.first : null);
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

  Set<String> get _idsEscopo {
    if (_filtroUnidadeId != null) return {_filtroUnidadeId!};
    return _unidades.map((u) => u.id!).toSet();
  }

  List<UnidadeHospitalarModel> get _unidadesNoRelatorio {
    final ids = _idsEscopo;
    return _unidades.where((u) => u.id != null && ids.contains(u.id!)).toList();
  }

  List<CustoUnidadeImportacaoModel> _importacoesEscopo() {
    final ano = _ano;
    if (ano == null) return [];
    final ids = _idsEscopo;
    return _custo
        .where((e) => e.anoCompetencia == ano && ids.contains(e.unidadeId))
        .toList();
  }

  String _sigla(UnidadeHospitalarModel u) {
    final s = u.sigla?.trim();
    if (s != null && s.isNotEmpty) return s.toUpperCase();
    if (u.nome.length <= 10) return u.nome.toUpperCase();
    return '${u.nome.substring(0, 8).trim()}…';
  }

  List<int> get _anosDisponiveis {
    final a = _custo.map((e) => e.anoCompetencia).toSet().toList()
      ..sort((x, y) => y.compareTo(x));
    const y = RelatorioCustosHospitalaresSgs2025.anoCompetencia;
    if (!a.contains(y)) {
      a.add(y);
      a.sort((x, y) => y.compareTo(x));
    }
    return a;
  }

  /// Cruza o escopo com o relatório SGS 2025: inclui só hospitais reconhecidos
  /// (uma linha por chave); unidades sem match ou duplicadas de mesmo hospital
  /// ficam listadas para aviso.
  _Sgs2025Escopo? _resultadoSgs2025() {
    if (_ano != RelatorioCustosHospitalaresSgs2025.anoCompetencia) return null;
    final scope = _unidadesNoRelatorio;
    if (scope.isEmpty) return null;
    final out = <HospitalSgs2025Linha>[];
    final chaves = <String>{};
    final semCorr = <String>[];
    final dup = <String>[];
    for (final u in scope) {
      final l =
          RelatorioCustosHospitalaresSgs2025.linhaPorCadastro(u.sigla, u.nome);
      if (l == null) {
        semCorr.add(u.nome);
        continue;
      }
      if (chaves.contains(l.chave)) {
        dup.add(u.nome);
        continue;
      }
      chaves.add(l.chave);
      out.add(l);
    }
    return _Sgs2025Escopo(
      linhas: out,
      unidadesSemCorrespondencia: semCorr,
      unidadesMesmoHospitalDuplicado: dup,
    );
  }

  /// Linhas usadas nos gráficos/PDF: com «Todas as unidades», sempre os 9
  /// hospitais do PDF SES; com uma unidade filtrada, só o escopo reconhecido.
  List<HospitalSgs2025Linha>? _linhasSgs2025ParaCalculo() {
    if (_ano != RelatorioCustosHospitalaresSgs2025.anoCompetencia) return null;
    if (_filtroUnidadeId == null) {
      return RelatorioCustosHospitalaresSgs2025.linhasOficiais9();
    }
    return _resultadoSgs2025()?.linhas;
  }

  DadosAgregadosSgs2025? _agregadoSgs2025() {
    final linhas = _linhasSgs2025ParaCalculo();
    if (linhas == null || linhas.isEmpty) return null;
    return RelatorioCustosHospitalaresSgs2025.agregar(
      linhas,
      _comRh,
      usarTotaisOficiais:
          RelatorioCustosHospitalaresSgs2025.coberturaCompletaPdf(linhas),
    );
  }

  List<({String nome, double valor})> _dadosCategoriasAgg(
      List<CustoUnidadeImportacaoModel> imps) {
    final p =
        PainelTaticoConsolidadoLogic.somarCategoria(imps, 'Pessoal', _comRh);
    final m = PainelTaticoConsolidadoLogic.somarCategoria(
        imps, 'Material de Consumo', _comRh);
    final s = PainelTaticoConsolidadoLogic.somarCategoria(
        imps, 'Serviços de Terceiros', _comRh);
    final d = PainelTaticoConsolidadoLogic.somarCategoria(
        imps, 'Despesas Gerais', _comRh);
    final out = <({String nome, double valor})>[];
    if (p > 0) out.add((nome: 'Pessoal', valor: p));
    if (m > 0) out.add((nome: 'Material de Consumo', valor: m));
    if (s > 0) out.add((nome: 'Serviços de Terceiros', valor: s));
    if (d > 0) out.add((nome: 'Despesas Gerais', valor: d));
    return out;
  }

  void _abrirPreviewPdf(Uint8List bytes, String filename) {
    if (!mounted) return;
    final size = MediaQuery.sizeOf(context);
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: min(size.width - 24, 1100),
            height: min(size.height - 24, 900),
            child: PdfPreview(
              build: (_) async => bytes,
              pdfFileName: filename,
              canChangePageFormat: false,
              canChangeOrientation: false,
              allowPrinting: true,
              allowSharing: true,
            ),
          ),
        );
      },
    );
  }

  Future<void> _exportarPdf() async {
    final imps = _importacoesEscopo();
    final sgs = _resultadoSgs2025();
    final agregadoSgs = _agregadoSgs2025();
    final ano = _ano;
    if (ano == null || (agregadoSgs == null && imps.isEmpty)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Sem dados para o ano de competência e unidades selecionados.')),
      );
      return;
    }

    const refSgs = RelatorioCustosHospitalaresSgs2025.anoCompetencia;
    final modoPdfOficial9 = _filtroUnidadeId == null && ano == refSgs;

    try {
      late final Uint8List bytes;
      late final String filename;
      if (agregadoSgs != null) {
        final linhas = _linhasSgs2025ParaCalculo()!;
        final obs = <String>[
          if (modoPdfOficial9)
            'Consolidado conforme Relatório Custos Hosp. Jan-Dez $ano (SES-MT). '
                'Modo oficial 9 hospitais: mesmos totais do PDF quando aplicável.'
          else
            'Escopo: somente unidades da gestão reconhecidas no relatório SGS.',
          if (!modoPdfOficial9 &&
              sgs != null &&
              sgs.unidadesSemCorrespondencia.isNotEmpty)
            'Sem correspondência no SGS (não entram no total): '
                '${sgs.unidadesSemCorrespondencia.join('; ')}.',
          if (!modoPdfOficial9 &&
              sgs != null &&
              sgs.unidadesMesmoHospitalDuplicado.isNotEmpty)
            'Ignoradas (mesmo hospital já contado): '
                '${sgs.unidadesMesmoHospitalDuplicado.join('; ')}.',
        ];
        bytes =
            await RelatorioConsolidadoPdfService.gerarRelatorioCustosHospitalaresSgsSesPaisagem(
          anoCompetencia: ano,
          linhas: linhas,
          observacao: obs.join('\n'),
        );
        filename = 'relatorio-custos-hosp-$ano-sgs-paisagem.pdf';
      } else {
        final unidadesPdf = _unidadesNoRelatorio
            .map((u) => UnidadeEscopoPdf(nome: u.nome, sigla: _sigla(u)))
            .toList();
        final mensais = PainelTaticoConsolidadoLogic.somarMensais(imps, _comRh);
        final total =
            PainelTaticoConsolidadoLogic.somarTotalGeral(imps, _comRh);
        final p = PainelTaticoConsolidadoLogic.somarCategoria(
            imps, 'Pessoal', _comRh);
        final m = PainelTaticoConsolidadoLogic.somarCategoria(
            imps, 'Material de Consumo', _comRh);
        final s = PainelTaticoConsolidadoLogic.somarCategoria(
            imps, 'Serviços de Terceiros', _comRh);
        final d = PainelTaticoConsolidadoLogic.somarCategoria(
            imps, 'Despesas Gerais', _comRh);
        final dados = DadosTaticoConsolidadoPdf(
          unidades: unidadesPdf,
          ano: ano,
          comRh: _comRh,
          totalGeral: total,
          pessoal: p,
          material: m,
          servicos: s,
          despesas: d,
          mensais: mensais,
          observacao: imps.length > _unidadesNoRelatorio.length
              ? 'Foram somadas ${imps.length} importações no período (mais de uma por unidade/ano, se existir).'
              : null,
        );
        bytes =
            await RelatorioConsolidadoPdfService.gerarTaticoConsolidado(dados);
        filename = 'painel-tatico-consolidado-$ano.pdf';
      }
      if (!mounted) return;
      _abrirPreviewPdf(bytes, filename);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao gerar PDF: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Painel Tático consolidado'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        actions: [
          IconButton(
            tooltip: 'Visualizar PDF (paisagem SGS); depois salvar ou compartilhar',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _exportarPdf,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregar,
            tooltip: 'Atualizar',
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(child: SelectableText(_erro!))
              : _unidades.isEmpty
                  ? const Center(
                      child: Text(
                        'Nenhuma unidade na gestão hospitalar.',
                      ),
                    )
                  : _buildConteudo(context),
    );
  }

  Widget _buildConteudo(BuildContext context) {
    final imps = _importacoesEscopo();
    final sgs = _resultadoSgs2025();
    final agregadoSgs = _agregadoSgs2025();
    final ano = _ano ?? 0;
    final temDados = agregadoSgs != null || imps.isNotEmpty;

    final List<double> mensais;
    final double total;
    final double p;
    final double mat;
    final double serv;
    final double desp;
    final List<({String nome, double valor})> dadosCat;
    final bool fonteSgsPdf;

    if (agregadoSgs != null) {
      fonteSgsPdf = true;
      mensais = agregadoSgs.mensais;
      total = agregadoSgs.totalGeral;
      p = 0;
      mat = 0;
      serv = 0;
      desp = 0;
      dadosCat = [
        for (final h in _linhasSgs2025ParaCalculo()!)
          (nome: h.nomePdf, valor: h.totalAnual(_comRh)),
      ]..sort((a, b) => b.valor.compareTo(a.valor));
    } else {
      fonteSgsPdf = false;
      mensais = PainelTaticoConsolidadoLogic.somarMensais(imps, _comRh);
      total = PainelTaticoConsolidadoLogic.somarTotalGeral(imps, _comRh);
      p = PainelTaticoConsolidadoLogic.somarCategoria(imps, 'Pessoal', _comRh);
      mat = PainelTaticoConsolidadoLogic.somarCategoria(
          imps, 'Material de Consumo', _comRh);
      serv = PainelTaticoConsolidadoLogic.somarCategoria(
          imps, 'Serviços de Terceiros', _comRh);
      desp = PainelTaticoConsolidadoLogic.somarCategoria(
          imps, 'Despesas Gerais', _comRh);
      dadosCat = _dadosCategoriasAgg(imps);
    }

    final maxY = mensais.isEmpty
        ? 1.0
        : (mensais.reduce((a, b) => a > b ? a : b) * 1.1)
            .clamp(1.0, double.infinity);

    return ConstrainedContent(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Consolidado das unidades sob gestão hospitalar (Gabinete). '
              'Defina o ano de competência antes de analisar ou exportar: totais, '
              'gráficos e PDF usam somente esse ano. '
              'Escolha uma unidade ou todas; o PDF replica o escopo selecionado.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: DropdownButtonFormField<String?>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Unidades no relatório',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    initialValue: _filtroUnidadeId,
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Todas as unidades (gestão)'),
                      ),
                      ..._unidades.map(
                        (u) => DropdownMenuItem<String?>(
                          value: u.id,
                          child: Text(
                            '${_sigla(u)} — ${u.nome}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _filtroUnidadeId = v),
                  ),
                ),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Ano competência',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    initialValue: _ano,
                    items: _anosDisponiveis
                        .map((a) =>
                            DropdownMenuItem(value: a, child: Text('$a')))
                        .toList(),
                    onChanged: (v) => setState(() => _ano = v),
                  ),
                ),
                FilterChip(
                  selected: _comRh,
                  label: const Text('Com RH'),
                  onSelected: (v) => setState(() => _comRh = v),
                ),
                FilterChip(
                  selected: !_comRh,
                  label: const Text('Sem RH'),
                  onSelected: (v) => setState(() => _comRh = !v),
                ),
              ],
            ),
            if ((_ano ?? 0) !=
                RelatorioCustosHospitalaresSgs2025.anoCompetencia) ...[
              const SizedBox(height: 12),
              Text(
                'Os totais oficiais do PDF "Relatório Custos Hosp. Jan–Dez 2025" '
                'aparecem ao selecionar Ano competência: '
                '${RelatorioCustosHospitalaresSgs2025.anoCompetencia}. '
                'Outros anos usam apenas importações Apurasus (Pessoal, Material, etc.).',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.tertiary,
                    ),
              ),
            ],
            if ((_ano ?? 0) ==
                    RelatorioCustosHospitalaresSgs2025.anoCompetencia &&
                _filtroUnidadeId != null) ...[
              const SizedBox(height: 8),
              Text(
                'Com uma unidade selecionada, o consolidado é só dessa unidade. '
                'Volte a «Todas as unidades» para o relatório completo dos 9 hospitais (formato PDF SES).',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
            ],
            if (sgs != null &&
                sgs.temAvisos &&
                !(_filtroUnidadeId == null &&
                    _ano == RelatorioCustosHospitalaresSgs2025.anoCompetencia)) ...[
              const SizedBox(height: 16),
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.65),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: Theme.of(context).colorScheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Escopo parcial (relatório SGS 2025)',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (sgs.unidadesSemCorrespondencia.isNotEmpty)
                        Text(
                          'Sem correspondência no relatório (não entram no total SGS): '
                          '${sgs.unidadesSemCorrespondencia.join('; ')}.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (sgs.unidadesMesmoHospitalDuplicado.isNotEmpty) ...[
                        if (sgs.unidadesSemCorrespondencia.isNotEmpty)
                          const SizedBox(height: 6),
                        Text(
                          'Ignoradas por duplicar o mesmo hospital já contado: '
                          '${sgs.unidadesMesmoHospitalDuplicado.join('; ')}.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            if (!temDados)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Não há dados para o ano de competência $ano neste escopo '
                    '(importações Apurasus ou linhas reconhecidas do relatório SGS 2025).',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              )
            else ...[
              if (fonteSgsPdf) ...[
                Text(
                  'Visual no mesmo formato do PDF SES: tabelas TOTAL COM RH e '
                  'TOTAL SEM RH (hospitais × meses). Use o botão PDF para '
                  'exportar em paisagem.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
                const SizedBox(height: 16),
              ] else ...[
                Text(
                  'KPIs consolidados — Ano $ano',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final n = c.maxWidth > 900 ? 5 : (c.maxWidth > 600 ? 3 : 2);
                    return GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: n,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 2.2,
                      children: [
                        _kpi(context, 'Total Geral', total,
                            Icons.account_balance_wallet),
                        _kpi(context, 'Pessoal', p, Icons.people),
                        _kpi(context, 'Material', mat, Icons.inventory_2),
                        _kpi(context, 'Serviços de Terceiros', serv, Icons.build),
                        _kpi(
                            context, 'Despesas Gerais', desp, Icons.receipt_long),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
              ],
              if (fonteSgsPdf)
                _buildRelatorioSgsSesTabelas(
                  context,
                  _linhasSgs2025ParaCalculo()!,
                  ano,
                )
              else ...[
                Text(
                  'Custo mensal (consolidado)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 260,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          maxY: maxY,
                          titlesData: FlTitlesData(
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 28,
                                getTitlesWidget: (v, _) {
                                  final i = v.toInt();
                                  if (i >= 0 && i < 12) {
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(_mesesLabel[i],
                                          style: const TextStyle(fontSize: 10)),
                                    );
                                  }
                                  return const SizedBox.shrink();
                                },
                              ),
                            ),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 72,
                                getTitlesWidget: (v, _) => Text(
                                  _fmtMoeda.format(v),
                                  style: const TextStyle(fontSize: 9),
                                ),
                              ),
                            ),
                            topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                          ),
                          gridData: const FlGridData(
                              show: true, drawVerticalLine: false),
                          borderData: FlBorderData(show: false),
                          barGroups: List.generate(12, (i) {
                            return BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: mensais[i],
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 16,
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4)),
                                ),
                              ],
                            );
                          }),
                          barTouchData: BarTouchData(
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                                _fmtMoeda.format(rod.toY),
                                TextStyle(
                                  color:
                                      Theme.of(context).colorScheme.onPrimary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Distribuição por categoria',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    if (dadosCat.isEmpty) {
                      return const Text('Sem dados de categoria para exibir.');
                    }
                    final tot =
                        dadosCat.fold<double>(0, (a, e) => a + e.valor);
                    if (tot <= 0) {
                      return const Text('Sem valores para o gráfico.');
                    }
                    final wide = c.maxWidth > 800;
                    final pizza = SizedBox(
                      height: 220,
                      child: PieChart(
                        PieChartData(
                          sections: dadosCat.asMap().entries.map((e) {
                            return PieChartSectionData(
                              value: e.value.valor,
                              title:
                                  '${(e.value.valor / tot * 100).toStringAsFixed(0)}%',
                              color:
                                  _coresGrafico[e.key % _coresGrafico.length],
                              radius: 50,
                              titleStyle: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            );
                          }).toList(),
                          sectionsSpace: 2,
                          centerSpaceRadius: 32,
                        ),
                      ),
                    );
                    final legenda = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < dadosCat.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: _coresGrafico[
                                        i % _coresGrafico.length],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    dadosCat[i].nome,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                Text(
                                  _fmtMoeda.format(dadosCat[i].valor),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: pizza),
                          const SizedBox(width: 24),
                          Expanded(child: legenda),
                        ],
                      );
                    }
                    return Column(
                      children: [pizza, const SizedBox(height: 16), legenda],
                    );
                  },
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// Tabelas como no PDF «Relatório Custos Hosp. Jan–Dez» (SGS).
  Widget _buildRelatorioSgsSesTabelas(
    BuildContext context,
    List<HospitalSgs2025Linha> linhas,
    int anoCompetencia,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Relatório Custos Hosp. Janeiro a Dezembro de $anoCompetencia',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1B4965),
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Fonte: Sistema de Gestão em Saúde — SGS',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
        ),
        const SizedBox(height: 16),
        _tabelaSgsBloco(
          context,
          linhas,
          true,
          'TOTAL COM RH - SISTEMA SGS',
          anoCompetencia,
        ),
        const SizedBox(height: 20),
        _tabelaSgsBloco(
          context,
          linhas,
          false,
          'TOTAL SEM RH - SISTEMA SGS',
          anoCompetencia,
        ),
        const SizedBox(height: 20),
        _totaisApuradosResumo(context, linhas, anoCompetencia),
      ],
    );
  }

  /// Bloco final como no PDF SES (imagem «Totais apurados»).
  Widget _totaisApuradosResumo(
    BuildContext context,
    List<HospitalSgs2025Linha> linhas,
    int anoCompetencia,
  ) {
    final completo =
        RelatorioCustosHospitalaresSgs2025.coberturaCompletaPdf(linhas);
    final totalCom = completo
        ? RelatorioCustosHospitalaresSgs2025.totalGeralComRhOficial
        : RelatorioCustosHospitalaresSgs2025.somarMensaisColunas(linhas, true)
            .fold<double>(0, (a, b) => a + b);
    final mediaCom = completo
        ? RelatorioCustosHospitalaresSgs2025.mediaMensalComRhOficial
        : totalCom / 12.0;
    final totalSem = completo
        ? RelatorioCustosHospitalaresSgs2025.totalGeralSemRhOficial
        : RelatorioCustosHospitalaresSgs2025.somarMensaisColunas(linhas, false)
            .fold<double>(0, (a, b) => a + b);
    final mediaSem = completo
        ? RelatorioCustosHospitalaresSgs2025.mediaMensalSemRhOficial
        : totalSem / 12.0;
    final n = linhas.length;

    const azulSes = Color(0xFF1B4965);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
            color: azulSes,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              'Totais apurados nos últimos 12 meses',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 55,
                      child: _linhaResumoTotal(
                        context,
                        prefixo: 'Total ',
                        destaqueRh: 'com RH',
                        periodo:
                            '(Janeiro de $anoCompetencia a Dezembro de $anoCompetencia)',
                        valor: totalCom,
                      ),
                    ),
                    Expanded(
                      flex: 45,
                      child: _textoMedioMensal(context, n, mediaCom),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 55,
                      child: _linhaResumoTotal(
                        context,
                        prefixo: 'Total ',
                        destaqueRh: 'sem RH',
                        periodo:
                            '(Janeiro de $anoCompetencia a Dezembro de $anoCompetencia)',
                        valor: totalSem,
                      ),
                    ),
                    Expanded(
                      flex: 45,
                      child: _textoMedioMensal(context, n, mediaSem),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black87),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fonte: Sistema de Gestão em Saúde - SGS',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  'Atualizado em: ${_fmtDataRodape.format(DateTime.now())}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _textoMedioMensal(BuildContext context, int n, double media) {
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          'Média Mensal ( $n hospitais): ${_fmtMoeda.format(media)}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
          maxLines: 1,
          softWrap: false,
        ),
      ),
    );
  }

  Widget _linhaResumoTotal(
    BuildContext context, {
    required String prefixo,
    required String destaqueRh,
    required String periodo,
    required double valor,
  }) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: RichText(
        maxLines: 1,
        text: TextSpan(
          style: Theme.of(context).textTheme.bodyMedium,
          children: [
            TextSpan(text: prefixo),
            TextSpan(
              text: destaqueRh,
              style: const TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextSpan(text: ' $periodo: '),
            TextSpan(
              text: _fmtMoeda.format(valor),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabelaSgsBloco(
    BuildContext context,
    List<HospitalSgs2025Linha> linhas,
    bool comRh,
    String titulo,
    int anoCompetencia,
  ) {
    const azulSes = Color(0xFF1B4965);
    final headerStyle = Theme.of(context).textTheme.labelSmall!.copyWith(
          fontWeight: FontWeight.bold,
          color: Colors.white,
          fontSize: 11,
        );
    final soma = RelatorioCustosHospitalaresSgs2025.somarMensaisColunas(
      linhas,
      comRh,
    );
    final grandTotal = soma.fold<double>(0, (a, b) => a + b);
    final media = grandTotal / 12.0;
    final bold = Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.bold,
        );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
            color: azulSes,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              titulo,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
            ),
          ),
          ScrollConfiguration(
            behavior: _DragHorizontalScrollBehavior(),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
              border: TableBorder.all(color: Colors.grey.shade400),
              columnWidths: {
                0: const FixedColumnWidth(248),
                for (var i = 1; i <= 12; i++) i: const FixedColumnWidth(96),
                13: const FixedColumnWidth(118),
                14: const FixedColumnWidth(118),
              },
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: azulSes),
                  children: [
                    _cellTab(headerStyle, 'Hospitais',
                        align: TextAlign.left),
                    ...List.generate(
                      12,
                      (i) => _cellTab(
                        headerStyle,
                        RelatorioCustosHospitalaresSgs2025.etiquetaMesColuna(
                            anoCompetencia, i),
                        align: TextAlign.right,
                      ),
                    ),
                    _cellTab(headerStyle, 'Total', align: TextAlign.right),
                    _cellTab(headerStyle, 'Média 12 meses',
                        align: TextAlign.right),
                  ],
                ),
                ...linhas.asMap().entries.map((e) {
                  final idx = e.key;
                  final h = e.value;
                  final m = comRh ? h.mensaisComRh : h.mensaisSemRh;
                  final total = m.fold<double>(0, (a, b) => a + b);
                  final med = total / 12.0;
                  return TableRow(
                    decoration: BoxDecoration(
                      color: idx.isOdd ? Colors.grey.shade50 : null,
                    ),
                    children: [
                      _cellTab(null, h.nomePdf, align: TextAlign.left),
                      ...m.map((v) => _cellTab(
                            null,
                            _fmtMoeda.format(v),
                            align: TextAlign.right,
                            moedaUmaLinha: true,
                          )),
                      _cellTab(null, _fmtMoeda.format(total),
                          align: TextAlign.right, moedaUmaLinha: true),
                      _cellTab(null, _fmtMoeda.format(med),
                          align: TextAlign.right, moedaUmaLinha: true),
                    ],
                  );
                }),
                TableRow(
                  decoration: BoxDecoration(color: Colors.grey.shade200),
                  children: [
                    _cellTab(
                      bold,
                      comRh ? 'TOTAL COM RH' : 'TOTAL SEM RH',
                      align: TextAlign.left,
                    ),
                    ...soma.map((v) => _cellTab(
                          bold,
                          _fmtMoeda.format(v),
                          align: TextAlign.right,
                          moedaUmaLinha: true,
                        )),
                    _cellTab(
                      bold,
                      _fmtMoeda.format(grandTotal),
                      align: TextAlign.right,
                      moedaUmaLinha: true,
                    ),
                    _cellTab(
                      bold,
                      _fmtMoeda.format(media),
                      align: TextAlign.right,
                      moedaUmaLinha: true,
                    ),
                  ],
                ),
              ],
            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cellTab(
    TextStyle? style,
    String text, {
    required TextAlign align,
    bool moedaUmaLinha = false,
  }) {
    final baseStyle = style ?? const TextStyle(fontSize: 11);
    if (moedaUmaLinha) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Align(
          alignment: align == TextAlign.right
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: align == TextAlign.right
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              style: baseStyle,
              textAlign: align,
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Text(
        text,
        style: baseStyle,
        textAlign: align,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _kpi(BuildContext context, String label, double v, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon,
                    size: 18, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _fmtMoeda.format(v),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
