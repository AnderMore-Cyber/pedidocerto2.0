import 'dart:math' show max, min;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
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

/// Resultado do cruzamento do escopo com o relatório de referência embutido 2025 (parcial permitido).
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

/// Painel Tático consolidado de **custos** (fonte: importações **ApuraSUS**; referência SES pode complementar).
/// Indicadores SGS ficam em [PainelSgsConsolidadoScreen].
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

  static final _fmtMoeda =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 2);
  static final _fmtPctTabela =
      NumberFormat('#,##0.00', 'pt_BR');
  static final _fmtDataRodape = DateFormat('dd/MM/yyyy', 'pt_BR');

  /// Peso da linha no total anual consolidado da tabela (soma de todas as unidades).
  static String _pctPesoNoTotal(double parte, double totalConsolidado) {
    if (totalConsolidado <= 0 || !parte.isFinite) return '0,00%';
    final p = 100.0 * parte / totalConsolidado;
    if (!p.isFinite) return '—';
    return '${_fmtPctTabela.format(p)}%';
  }

  /// Destaque para unidade sem importação no ano (contraste legível no branco/cinza).
  static const _corLinhaPendente = Color(0xFFFFF8E1);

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
        // Abre preferindo o ano do relatório de referência (PDF) quando existir na lista.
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

  List<CustoUnidadeImportacaoModel> _importacoesParaAno(int ano) {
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

  /// Cruza o escopo com o relatório de referência do [ano] (apenas [anoCompetencia] oficial).
  _Sgs2025Escopo? _resultadoSgs2025ParaAno(int ano) {
    if (ano != RelatorioCustosHospitalaresSgs2025.anoCompetencia) return null;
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

  _Sgs2025Escopo? _resultadoSgs2025() {
    final a = _ano;
    if (a == null) return null;
    return _resultadoSgs2025ParaAno(a);
  }

  /// Linhas do relatório de referência embutido para o [ano] indicado.
  List<HospitalSgs2025Linha>? _linhasSgsEmbutidasParaAno(int ano) {
    if (ano != RelatorioCustosHospitalaresSgs2025.anoCompetencia) return null;
    if (_filtroUnidadeId == null) {
      return RelatorioCustosHospitalaresSgs2025.linhasOficiais9();
    }
    return _resultadoSgs2025ParaAno(ano)?.linhas;
  }

  DadosAgregadosSgs2025? _agregadoSgsParaAno(int ano) {
    final linhas = _linhasSgsEmbutidasParaAno(ano);
    if (linhas == null || linhas.isEmpty) return null;
    return RelatorioCustosHospitalaresSgs2025.agregar(
      linhas,
      true,
      usarTotaisOficiais:
          RelatorioCustosHospitalaresSgs2025.coberturaCompletaPdf(linhas),
    );
  }

  /// Monta o mesmo relatório exibido/exportado para qualquer ano de competência.
  ({
    List<HospitalSgs2025Linha> linhas,
    bool relatorioSgsEmbutido,
    String subtituloRelatorio,
    String textoFonteTopo,
    String textoFonteRodape,
  }) _montarRelatorioParaAno(int ano) {
    final imps = _importacoesParaAno(ano);
    final agregado = _agregadoSgsParaAno(ano);
    final linhas = <HospitalSgs2025Linha>[];
    var embutido = false;
    var sub = '';
    var top = '';
    var rod = '';
    // Regra principal: sempre priorizar dados reais alimentados no sistema
    // (importações Apurasus) para o ano/escopo selecionados.
    if (imps.isNotEmpty) {
      linhas.addAll(_linhasImportacoesComoSgs(imps));
      sub = 'Consolidado importações Apurasus — Janeiro a Dezembro de $ano';
      top = 'Fonte: importações Apurasus (unidades em gestão)';
      rod = 'Fonte: importações Apurasus (custos consolidados por unidade).';
    } else if (agregado != null) {
      // Fallback apenas quando não existe alimentação Apurasus no escopo.
      final linhasSgs = _linhasSgsEmbutidasParaAno(ano);
      if (linhasSgs != null && linhasSgs.isNotEmpty) {
        linhas.addAll(linhasSgs);
        embutido = true;
        sub = 'Relatório Custos Hosp. Janeiro a Dezembro de $ano';
        top = 'Fonte: referência embutida (SES-MT) — priorize importações no sistema';
        rod = top;
      }
    }
    return (
      linhas: linhas,
      relatorioSgsEmbutido: embutido,
      subtituloRelatorio: sub,
      textoFonteTopo: top,
      textoFonteRodape: rod,
    );
  }

  /// Total no [anoAnterior] alinhado à linha do ano atual (Apurasus por unidade ou referência agregada).
  double? _totalAnoAnteriorParaLinha(
    HospitalSgs2025Linha linhaAtual,
    List<HospitalSgs2025Linha> linhasAnt,
    bool comRh,
  ) {
    if (linhasAnt.isEmpty) return null;
    if (linhaAtual.chave.startsWith('apur_')) {
      final id = linhaAtual.chave.substring(5);
      for (final l in linhasAnt) {
        if (l.chave == linhaAtual.chave || l.chave == 'apur_$id') {
          return l.totalAnual(comRh);
        }
      }
      return null;
    }
    var sum = 0.0;
    var any = false;
    for (final u in _unidadesNoRelatorio) {
      if (u.id == null) continue;
      final m =
          RelatorioCustosHospitalaresSgs2025.linhaPorCadastro(u.sigla, u.nome);
      if (m?.chave != linhaAtual.chave) continue;
      for (final l in linhasAnt) {
        if (l.chave == 'apur_${u.id}') {
          sum += l.totalAnual(comRh);
          any = true;
          break;
        }
      }
    }
    if (any) return sum;
    for (final l in linhasAnt) {
      if (l.chave == linhaAtual.chave) {
        return l.totalAnual(comRh);
      }
    }
    return null;
  }

  double _somaTotaisAnuais(List<HospitalSgs2025Linha> linhas, bool comRh) {
    return linhas.fold<double>(
      0,
      (s, l) => s + l.totalAnual(comRh),
    );
  }

  /// Texto da coluna «Variação»: quando não há base no ano anterior, informa explicitamente (não só «—»).
  static String _textoVariacaoPercentual(double atual, double? anterior) {
    if (anterior == null || !anterior.isFinite) {
      return 'Sem dado no ano anterior';
    }
    if (anterior.abs() < 1e-9) {
      if (!atual.isFinite || atual.abs() < 1e-9) return '0,0%';
      return 'Sem base no ano anterior';
    }
    final p = (atual - anterior) / anterior * 100;
    if (!p.isFinite) return 'Sem base no ano anterior';
    final prefix = p > 0 ? '+' : '';
    return '$prefix${p.toStringAsFixed(1).replaceAll('.', ',')}%';
  }

  List<LinhaComparativoAnualPdf> _montarLinhasComparativoPdf({
    required List<HospitalSgs2025Linha> linhasAtual,
    required List<HospitalSgs2025Linha> linhasAnt,
    required bool comRh,
  }) {
    final out = <LinhaComparativoAnualPdf>[];
    for (final l in linhasAtual) {
      final ta = l.totalAnual(comRh);
      final tAnt = _totalAnoAnteriorParaLinha(l, linhasAnt, comRh);
      out.add(LinhaComparativoAnualPdf(
        rotulo: l.nomePdf,
        valorAnoMenor: tAnt,
        valorAnoMaior: ta,
        variacaoPercentualTexto: _textoVariacaoPercentual(ta, tAnt),
        destaque: false,
      ));
    }
    final gAtual = _somaTotaisAnuais(linhasAtual, comRh);
    final gAnt =
        linhasAnt.isEmpty ? null : _somaTotaisAnuais(linhasAnt, comRh);
    out.add(LinhaComparativoAnualPdf(
      rotulo: 'TOTAL GERAL (consolidado)',
      valorAnoMenor: gAnt,
      valorAnoMaior: gAtual,
      variacaoPercentualTexto: _textoVariacaoPercentual(gAtual, gAnt),
      destaque: true,
    ));
    return out;
  }

  /// Uma linha por unidade; soma várias importações do mesmo [unidadeId] no ano.
  List<HospitalSgs2025Linha> _linhasImportacoesComoSgs(
      List<CustoUnidadeImportacaoModel> imps) {
    final byUnidade = <String, List<CustoUnidadeImportacaoModel>>{};
    for (final imp in imps) {
      byUnidade.putIfAbsent(imp.unidadeId, () => []).add(imp);
    }
    final out = <HospitalSgs2025Linha>[];
    for (final unit in _unidadesNoRelatorio) {
      final id = unit.id;
      if (id == null) continue;
      final list = byUnidade[id] ?? const <CustoUnidadeImportacaoModel>[];
      final semImportacao = list.isEmpty;
      final mensaisCom = semImportacao
          ? List<double>.filled(12, 0)
          : PainelTaticoConsolidadoLogic.somarMensais(list, true);
      final mensaisSem = semImportacao
          ? List<double>.filled(12, 0)
          : PainelTaticoConsolidadoLogic.somarMensais(list, false);
      final nomePdf = semImportacao
          ? '${_sigla(unit)} — ${unit.nome} [PENDENTE]'
          : '${_sigla(unit)} — ${unit.nome}';
      out.add(HospitalSgs2025Linha(
        chave: 'apur_$id',
        nomePdf: nomePdf,
        mensaisComRh: mensaisCom,
        mensaisSemRh: mensaisSem,
      ));
    }
    out.sort((a, b) => a.nomePdf.compareTo(b.nomePdf));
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
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: min(size.width - 32, 1100),
            height: min(size.height - 40, 900),
            child: PdfPreview(
              build: (_) async => bytes,
              pdfFileName: filename,
              initialPageFormat: PdfPageFormat.a4.landscape,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              allowPrinting: true,
              allowSharing: true,
              previewPageMargin: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              actionBarTheme: const PdfActionBarTheme(
                alignment: WrapAlignment.center,
                actionSpacing: 24,
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _exportarPdf() async {
    final ano = _ano;
    if (ano == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Sem dados para o ano de competência e unidades selecionados.')),
      );
      return;
    }
    final pacote = _montarRelatorioParaAno(ano);
    if (pacote.linhas.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Sem dados para o ano de competência e unidades selecionados.')),
      );
      return;
    }

    try {
      final obs = <String>[
        if (pacote.relatorioSgsEmbutido)
          'Sem importações de custo para o escopo/ano; exibindo dados de referência embutidos.'
        else
          'Consolidado a partir das importações no sistema (ano e unidades selecionados).',
      ];
      final bytes =
          await RelatorioConsolidadoPdfService.gerarRelatorioCustosHospitalaresSgsSesPaisagem(
        anoCompetencia: ano,
        linhas: pacote.linhas,
        observacao: obs.join('\n'),
      );
      final filename = pacote.relatorioSgsEmbutido
          ? 'relatorio-custos-hosp-$ano-ref-embutida-paisagem.pdf'
          : 'relatorio-custos-hosp-$ano-sgs-paisagem.pdf';
      if (!mounted) return;
      _abrirPreviewPdf(bytes, filename);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao gerar PDF: $e')),
      );
    }
  }

  Future<void> _exportarPdfComparativo() async {
    final ano = _ano;
    if (ano == null) return;
    final pacote = _montarRelatorioParaAno(ano);
    if (pacote.linhas.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sem dados no ano selecionado para gerar o comparativo.',
          ),
        ),
      );
      return;
    }
    final anoAnt = ano - 1;
    final ant = _montarRelatorioParaAno(anoAnt);
    try {
      final com = _montarLinhasComparativoPdf(
        linhasAtual: pacote.linhas,
        linhasAnt: ant.linhas,
        comRh: true,
      );
      final sem = _montarLinhasComparativoPdf(
        linhasAtual: pacote.linhas,
        linhasAnt: ant.linhas,
        comRh: false,
      );
      final obs = <String>[
        if (_filtroUnidadeId == null)
          'Escopo: todas as unidades (gestão).'
        else
          'Escopo: uma unidade selecionada.',
        if (ant.linhas.isEmpty)
          'Sem dados consolidados no ano $anoAnt; colunas do ano menor e percentuais podem aparecer como "-".',
      ];
      final bytes =
          await RelatorioConsolidadoPdfService.gerarComparativoAnualPaisagem(
        anoAtual: ano,
        anoAnterior: anoAnt,
        linhasComRh: com,
        linhasSemRh: sem,
        observacao: obs.join('\n'),
      );
      if (!mounted) return;
      final menor = min(ano, anoAnt);
      final maior = max(ano, anoAnt);
      _abrirPreviewPdf(
        bytes,
        'comparativo-custos-$menor-vs-$maior-paisagem.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao gerar PDF comparativo: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Painel Tático - ApuraSUS (custos)'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        actions: [
          IconButton(
            tooltip:
                'PDF em paisagem (formato relatório SES); salvar ou compartilhar',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _exportarPdf,
          ),
          IconButton(
            tooltip:
                'PDF comparativo com o ano anterior (percentuais por unidade e total)',
            icon: const Icon(Icons.compare_arrows),
            onPressed: _exportarPdfComparativo,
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
    final escopoRef = _resultadoSgs2025();
    final ano = _ano ?? 0;

    final pacote = _montarRelatorioParaAno(ano);
    final linhasRelatorio = pacote.linhas;
    final relatorioSgsEmbutido = pacote.relatorioSgsEmbutido;
    final subtituloRelatorio = pacote.subtituloRelatorio;
    final textoFonteTopo = pacote.textoFonteTopo;
    final textoFonteRodape = pacote.textoFonteRodape;

    final temDados = linhasRelatorio.isNotEmpty;
    final anoAnt = ano - 1;
    final pacoteAnt = _montarRelatorioParaAno(anoAnt);
    final linhasAnt = pacoteAnt.linhas;
    final podeComparar = temDados;
    final anoMenorCmp = min(ano, anoAnt);
    final anoMaiorCmp = max(ano, anoAnt);

    return ConstrainedContent(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Consolidado das unidades sob gestão hospitalar (Gabinete). '
              'Defina o ano de competência antes de analisar ou exportar: totais e PDF '
              'usam somente esse ano. '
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
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Layout padrão SES (tabelas mensais COM RH e SEM RH). '
              'A fonte principal é sempre o que foi alimentado no sistema (importações de custo) para o ano/escopo selecionados. '
              'Somente sem dados importados é aplicada a referência embutida.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.tertiary,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Unidades sem importação no ano selecionado aparecem com marcador [PENDENTE], '
              'fundo amarelo, borda laranja à esquerda e nome em destaque. '
              'No comparativo anual, se não houver dado no ano anterior para calcular variação, a coluna «Variação» indica «Sem dado no ano anterior» ou «Sem base no ano anterior».',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            if (relatorioSgsEmbutido &&
                (_ano ?? 0) ==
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
            if (relatorioSgsEmbutido &&
                escopoRef != null &&
                escopoRef.temAvisos &&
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
                            'Escopo parcial (referência embutida 2025)',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (escopoRef.unidadesSemCorrespondencia.isNotEmpty)
                        Text(
                          'Sem correspondência no relatório de referência (não entram no total): '
                          '${escopoRef.unidadesSemCorrespondencia.join('; ')}.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (escopoRef.unidadesMesmoHospitalDuplicado.isNotEmpty) ...[
                        if (escopoRef.unidadesSemCorrespondencia.isNotEmpty)
                          const SizedBox(height: 6),
                        Text(
                          'Ignoradas por duplicar o mesmo hospital já contado: '
                          '${escopoRef.unidadesMesmoHospitalDuplicado.join('; ')}.',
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
                    '(importe os dados de custo ou use o ano com referência embutida disponível).',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              )
            else ...[
              Text(
                relatorioSgsEmbutido
                    ? 'Visual no mesmo formato do PDF SES: tabelas TOTAL COM RH e '
                        'TOTAL SEM RH (hospitais × meses). Use o botão PDF para exportar em paisagem.'
                    : 'Mesmo formato de tabela do relatório SES (COM RH / SEM RH). '
                        'Valores das importações de custo para o ano e unidades selecionados; PDF em paisagem.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
              const SizedBox(height: 16),
              _buildRelatorioSgsSesTabelas(
                context,
                linhasRelatorio,
                ano,
                subtituloRelatorio: subtituloRelatorio,
                textoFonteTopo: textoFonteTopo,
                textoFonteRodape: textoFonteRodape,
              ),
              if (podeComparar)
                _buildComparativoAnoAnterior(
                  context,
                  anoReferenciaPainel: ano,
                  anoComparado: anoAnt,
                  anoMenorColuna: anoMenorCmp,
                  anoMaiorColuna: anoMaiorCmp,
                  linhasAtual: linhasRelatorio,
                  linhasAnterior: linhasAnt,
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildComparativoAnoAnterior(
    BuildContext context, {
    required int anoReferenciaPainel,
    required int anoComparado,
    required int anoMenorColuna,
    required int anoMaiorColuna,
    required List<HospitalSgs2025Linha> linhasAtual,
    required List<HospitalSgs2025Linha> linhasAnterior,
  }) {
    const azul = Color(0xFF1B4965);
    final temAnoAnt = linhasAnterior.isNotEmpty;
    return Card(
      margin: const EdgeInsets.only(top: 28),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
            color: azul,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.compare_arrows, color: Colors.white, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Comparativo $anoMenorColuna x $anoMaiorColuna',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                IconButton(
                  onPressed: _exportarPdfComparativo,
                  icon: const Icon(
                    Icons.picture_as_pdf_outlined,
                    color: Colors.white,
                  ),
                  tooltip: 'PDF comparativo (paisagem)',
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!temAnoAnt)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Não há dados consolidados no ano $anoComparado para este escopo; '
                      'a coluna do ano menor e a variação mostram aviso (ex.: «Sem dado no ano anterior»).',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.tertiary,
                          ),
                    ),
                  ),
                Text(
                  'Ano do painel: $anoReferenciaPainel (comparado com $anoComparado). '
                  'Colunas na ordem cronológica: total $anoMenorColuna, total $anoMaiorColuna. '
                  'Variação: (total $anoMaiorColuna − total $anoMenorColuna) ÷ total $anoMenorColuna.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Linhas com fundo amarelo e borda laranja: unidade sem importação de custo no ano ([PENDENTE]). '
                  'Sem histórico para comparar: coluna «Variação» com «Sem dado no ano anterior» ou «Sem base no ano anterior» (ex.: total 0 no ano menor e valor no ano maior).',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
                const SizedBox(height: 14),
                _tituloBlocoComparativo(context, 'TOTAL COM RH'),
                const SizedBox(height: 8),
                ScrollConfiguration(
                  behavior: _DragHorizontalScrollBehavior(),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: _tabelaComparativoUi(
                      context,
                      linhasAtual,
                      linhasAnterior,
                      true,
                      anoMenorColuna,
                      anoMaiorColuna,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _tituloBlocoComparativo(context, 'TOTAL SEM RH'),
                const SizedBox(height: 8),
                ScrollConfiguration(
                  behavior: _DragHorizontalScrollBehavior(),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: _tabelaComparativoUi(
                      context,
                      linhasAtual,
                      linhasAnterior,
                      false,
                      anoMenorColuna,
                      anoMaiorColuna,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tituloBlocoComparativo(BuildContext context, String t) {
    return Text(
      t,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: const Color(0xFF1B4965),
          ),
    );
  }

  Widget _tabelaComparativoUi(
    BuildContext context,
    List<HospitalSgs2025Linha> linhasAtual,
    List<HospitalSgs2025Linha> linhasAnt,
    bool comRh,
    int anoMenor,
    int anoMaior,
  ) {
    final hdrStyle = Theme.of(context).textTheme.labelSmall!.copyWith(
          fontWeight: FontWeight.bold,
          color: Colors.white,
          fontSize: 11,
        );
    const azul = Color(0xFF1B4965);
    final rows = <TableRow>[
      TableRow(
        decoration: const BoxDecoration(color: azul),
        children: [
          _celCabComparativo(hdrStyle, 'Unidade', right: false),
          _celCabComparativo(hdrStyle, 'Total $anoMenor', right: true),
          _celCabComparativo(hdrStyle, 'Total $anoMaior', right: true),
          _celCabComparativo(hdrStyle, 'Variação', right: true),
        ],
      ),
    ];
    for (final l in linhasAtual) {
      final ta = l.totalAnual(comRh);
      final tAnt = _totalAnoAnteriorParaLinha(l, linhasAnt, comRh);
      final pendente = l.nomePdf.contains('[PENDENTE]');
      rows.add(TableRow(
        decoration: BoxDecoration(
          color: pendente ? _corLinhaPendente : null,
          border: pendente
              ? const Border(
                  left: BorderSide(
                    color: Color(0xFFEF6C00),
                    width: 4,
                  ),
                )
              : null,
        ),
        children: [
          _celDadoComparativo(
            context,
            l.nomePdf,
            nomePendente: pendente,
          ),
          _celDadoComparativo(
            context,
            tAnt == null ? '-' : _fmtMoeda.format(tAnt),
            right: true,
          ),
          _celDadoComparativo(context, _fmtMoeda.format(ta), right: true),
          _celDadoComparativo(
            context,
            _textoVariacaoPercentual(ta, tAnt),
            right: true,
            destacarSinal: true,
          ),
        ],
      ));
    }
    final gAtual = _somaTotaisAnuais(linhasAtual, comRh);
    final gAnt =
        linhasAnt.isEmpty ? null : _somaTotaisAnuais(linhasAnt, comRh);
    rows.add(TableRow(
      decoration: BoxDecoration(color: Colors.grey.shade200),
      children: [
        _celDadoComparativo(context, 'TOTAL GERAL (consolidado)', negrito: true),
        _celDadoComparativo(
          context,
          gAnt == null ? '-' : _fmtMoeda.format(gAnt),
          right: true,
          negrito: true,
        ),
        _celDadoComparativo(context, _fmtMoeda.format(gAtual),
            right: true, negrito: true),
        _celDadoComparativo(
          context,
          _textoVariacaoPercentual(gAtual, gAnt),
          right: true,
          negrito: true,
          destacarSinal: true,
        ),
      ],
    ));
    return Table(
      border: TableBorder.all(color: Colors.grey.shade400),
      columnWidths: const {
        0: FixedColumnWidth(288),
        1: FixedColumnWidth(128),
        2: FixedColumnWidth(128),
        3: FixedColumnWidth(132),
      },
      children: rows,
    );
  }

  Widget _celCabComparativo(TextStyle style, String t, {required bool right}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: right
          ? Align(
              alignment: Alignment.centerRight,
              child: Text(t, style: style, textAlign: TextAlign.right),
            )
          : Text(t, style: style),
    );
  }

  Widget _celDadoComparativo(
    BuildContext context,
    String t, {
    bool right = false,
    bool negrito = false,
    bool destacarSinal = false,
    bool nomePendente = false,
  }) {
    var cor = destacarSinal && t.startsWith('+')
        ? const Color(0xFF1B5E20)
        : destacarSinal && t.startsWith('-')
            ? const Color(0xFFC62828)
            : null;
    if (destacarSinal &&
        (t == '0,0%' ||
            t.startsWith('Sem ') ||
            t == '-')) {
      cor = null;
    }
    if (nomePendente) {
      cor = const Color(0xFF823D08);
    }
    final base = Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: 12,
          fontWeight: negrito
              ? FontWeight.w600
              : nomePendente
                  ? FontWeight.w700
                  : FontWeight.normal,
          color: cor,
        );
    final child = Text(
      t,
      style: base,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      textAlign: right ? TextAlign.right : TextAlign.start,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child:
          right ? Align(alignment: Alignment.centerRight, child: child) : child,
    );
  }

  /// Tabelas como no PDF «Relatório Custos Hosp. Jan–Dez» (layout SES).
  Widget _buildRelatorioSgsSesTabelas(
    BuildContext context,
    List<HospitalSgs2025Linha> linhas,
    int anoCompetencia, {
    required String subtituloRelatorio,
    required String textoFonteTopo,
    required String textoFonteRodape,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Painel Tático - ApuraSUS (custos)',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1B4965),
              ),
        ),
        const SizedBox(height: 6),
        Text(
          subtituloRelatorio,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1B4965),
              ),
        ),
        const SizedBox(height: 8),
        Text(
          textoFonteTopo,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          '«% do total» = participação do total anual da unidade no total consolidado da tabela.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
                fontSize: 11,
              ),
        ),
        const SizedBox(height: 12),
        _tabelaSgsBloco(
          context,
          linhas,
          true,
          'TOTAL COM RH - APURASUS',
          anoCompetencia,
        ),
        const SizedBox(height: 20),
        _tabelaSgsBloco(
          context,
          linhas,
          false,
          'TOTAL SEM RH - APURASUS',
          anoCompetencia,
        ),
        const SizedBox(height: 20),
        _totaisApuradosResumo(
          context,
          linhas,
          anoCompetencia,
          textoFonteRodape: textoFonteRodape,
        ),
      ],
    );
  }

  /// Bloco final como no PDF SES (imagem «Totais apurados»).
  Widget _totaisApuradosResumo(
    BuildContext context,
    List<HospitalSgs2025Linha> linhas,
    int anoCompetencia, {
    required String textoFonteRodape,
  }) {
    final totalCom =
        RelatorioCustosHospitalaresSgs2025.totalAnualConsolidadoLinhas(
      linhas,
      true,
    );
    final mediaCom = totalCom / 12.0;
    final totalSem =
        RelatorioCustosHospitalaresSgs2025.totalAnualConsolidadoLinhas(
      linhas,
      false,
    );
    final mediaSem = totalSem / 12.0;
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
                  textoFonteRodape,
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
    final grandTotal =
        RelatorioCustosHospitalaresSgs2025.totalAnualConsolidadoLinhas(
      linhas,
      comRh,
    );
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
                15: const FixedColumnWidth(100),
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
                    _cellTab(
                      headerStyle,
                      '% do total',
                      align: TextAlign.right,
                    ),
                  ],
                ),
                ...linhas.asMap().entries.map((e) {
                  final idx = e.key;
                  final h = e.value;
                  final pendente =
                      h.nomePdf.contains('[PENDENTE]');
                  final m = comRh ? h.mensaisComRh : h.mensaisSemRh;
                  final total = m.fold<double>(0, (a, b) => a + b);
                  final med = total / 12.0;
                  return TableRow(
                    decoration: BoxDecoration(
                      color: pendente
                          ? _corLinhaPendente
                          : (idx.isOdd ? Colors.grey.shade50 : null),
                      border: pendente
                          ? const Border(
                              left: BorderSide(
                                color: Color(0xFFEF6C00),
                                width: 4,
                              ),
                            )
                          : null,
                    ),
                    children: [
                      _cellTab(
                        pendente
                            ? const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF823D08),
                              )
                            : null,
                        h.nomePdf,
                        align: TextAlign.left,
                      ),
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
                      _cellTab(
                        null,
                        _pctPesoNoTotal(total, grandTotal),
                        align: TextAlign.right,
                        moedaUmaLinha: true,
                      ),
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
                    _cellTab(
                      bold,
                      grandTotal > 0 ? '100,00%' : '—',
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

}


