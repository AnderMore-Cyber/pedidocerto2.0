import 'dart:math' show max, min;
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/relatorio_custos_hospitalares_sgs_2025.dart';

/// Unidade listada no cabeçalho do relatório (nome completo + sigla).
class UnidadeEscopoPdf {
  UnidadeEscopoPdf({required this.nome, required this.sigla});
  final String nome;
  final String sigla;
}

/// Dados para PDF do Painel Tático consolidado (Apurasus).
class DadosTaticoConsolidadoPdf {
  DadosTaticoConsolidadoPdf({
    required this.unidades,
    required this.ano,
    required this.comRh,
    required this.totalGeral,
    required this.pessoal,
    required this.material,
    required this.servicos,
    required this.despesas,
    required this.mensais,
    this.observacao,
    this.fonteRelatorioSgs = false,
    this.mediaMensal,
  });

  final List<UnidadeEscopoPdf> unidades;
  final int ano;
  final bool comRh;
  final double totalGeral;
  final double pessoal;
  final double material;
  final double servicos;
  final double despesas;

  /// 12 valores (jan..dez).
  final List<double> mensais;
  final String? observacao;

  /// Quando verdadeiro, totais/mensais refletem o relatório de referência embutido
  /// (não há discriminação por categoria no documento oficial).
  final bool fonteRelatorioSgs;
  final double? mediaMensal;
}

/// Linha resumo por unidade no PDF (consolidado ApuraSUS).
class LinhaSgsUnidadePdf {
  LinhaSgsUnidadePdf({
    required this.nomeUnidade,
    required this.sigla,
    required this.anoReferencia,
    required this.registros,
    required this.somaTotal,
  });
  final String nomeUnidade;
  final String sigla;
  final int anoReferencia;
  final int registros;
  final double somaTotal;
}

class DadosSgsConsolidadoPdf {
  DadosSgsConsolidadoPdf({
    required this.unidades,
    required this.linhas,
    this.mensaisAgregados,
    this.labelsMeses,
    this.observacao,
  });

  final List<UnidadeEscopoPdf> unidades;
  final List<LinhaSgsUnidadePdf> linhas;
  final List<double>? mensaisAgregados;
  final List<String>? labelsMeses;
  final String? observacao;
}

/// Uma linha do relatório comparativo ano a ano (PDF).
/// [valorAnoMenor] / [valorAnoMaior]: totais do ano cronologicamente menor e maior.
class LinhaComparativoAnualPdf {
  LinhaComparativoAnualPdf({
    required this.rotulo,
    this.valorAnoMenor,
    required this.valorAnoMaior,
    required this.variacaoPercentualTexto,
    this.destaque = false,
  });

  final String rotulo;
  final double? valorAnoMenor;
  final double valorAnoMaior;
  final String variacaoPercentualTexto;
  final bool destaque;
}

/// Gera PDFs profissionais para painéis consolidados.
class RelatorioConsolidadoPdfService {
  RelatorioConsolidadoPdfService._();

  static final _fmtData = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
  static final _fmtDataSomenteDia = DateFormat('dd/MM/yyyy', 'pt_BR');
  static final _fmtMoeda = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
    decimalDigits: 2,
  );

  /// Tom próximo ao PDF SES (títulos / cabeçalhos de tabela).
  static const PdfColor _pdfAzulSes =
      PdfColor(27 / 255, 73 / 255, 101 / 255);

  /// Mesmo tom da tela: unidade sem importação no ano (`[PENDENTE]`).
  static const PdfColor _pdfFundoLinhaPendente =
      PdfColor(255 / 255, 248 / 255, 225 / 255);

  static bool _linhaRelatorioPendente(String nomePdf) =>
      nomePdf.contains('[PENDENTE]');

  static String _moeda(double v) => _fmtMoeda.format(v);

  static String _moedaPdf(double v) =>
      _fmtMoeda.format(v.isFinite ? v : 0.0);

  /// Fonte Helvetica padrão do PDF não desenha travessões (U+2014) e alguns símbolos.
  static String _pdfTextoSeguro(String? s) {
    if (s == null || s.isEmpty) return '';
    return s
        .replaceAll('\u2014', ' - ')
        .replaceAll('\u2013', '-')
        .replaceAll('\u00A0', ' ')
        .replaceAll('\u2022', '-')
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u00B7', '-');
  }

  /// Helvetica do PDF falha com «—», «×» etc.; usar só ASCII no comparativo.
  static String _pdfAsciiComparativo(String s) {
    return _pdfTextoSeguro(s)
        .replaceAll(RegExp(r'[—–]'), '-')
        .replaceAll('×', 'x');
  }

  static pw.Widget _faixaAzulSesBarra(String titulo) => pw.Container(
        color: _pdfAzulSes,
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: pw.Text(
          _pdfTextoSeguro(titulo),
          style: pw.TextStyle(
            fontSize: 7.8,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        ),
      );

  static pw.TableRow _rowCabAzulSes(List<String> cols, {bool alinharFim = false}) {
    final fs = alinharFim ? 6.4 : 7.5;
    return pw.TableRow(
      decoration: const pw.BoxDecoration(color: _pdfAzulSes),
      children: cols.map((c) {
        final text = pw.Text(
          _pdfTextoSeguro(c),
          maxLines: 1,
          style: pw.TextStyle(
            fontSize: fs,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        );
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: alinharFim
              ? pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    alignment: pw.Alignment.centerRight,
                    child: text,
                  ),
                )
              : pw.Align(
                  alignment: pw.Alignment.centerLeft,
                  child: text,
                ),
        );
      }).toList(),
    );
  }

  static pw.TableRow _rowKpiPar(String indicador, String valor) => pw.TableRow(
        children: [
          pw.Padding(
            padding:
                const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
            child: pw.Text(
              _pdfTextoSeguro(indicador),
              style: const pw.TextStyle(fontSize: 7.5),
            ),
          ),
          pw.Padding(
            padding:
                const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
            child: pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(valor, style: const pw.TextStyle(fontSize: 7.5)),
            ),
          ),
        ],
      );

  static pw.Widget _celMoedaTaticoMensal(String t, {bool negrito = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 1, vertical: 2),
        child: pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.FittedBox(
            fit: pw.BoxFit.scaleDown,
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              t,
              maxLines: 1,
              style: pw.TextStyle(
                fontSize: 6.8,
                fontWeight:
                    negrito ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
        ),
      );

  static Future<Uint8List> gerarTaticoConsolidado(
      DadosTaticoConsolidadoPdf d) async {
    final doc = pw.Document();
    const meses = [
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
    final pageLand = PdfPageFormat(
      PdfPageFormat.a4.height,
      PdfPageFormat.a4.width,
    );
    const marginPdf = pw.EdgeInsets.fromLTRB(20, 8, 20, 14);
    final subtitle = d.fonteRelatorioSgs
        ? 'Indicadores consolidados — ApuraSUS (referência embutida) — Ano ${d.ano}'
        : 'Indicadores consolidados — importações Apurasus — Ano ${d.ano}';
    final obs = _pdfTextoSeguro(d.observacao);
    final mensaisSafe = d.mensais.length >= 12
        ? d.mensais
        : [
            ...d.mensais,
            ...List<double>.filled(12 - d.mensais.length, 0),
          ];
    final totalAno = mensaisSafe
        .take(12)
        .fold<double>(0, (a, b) => a + (b.isFinite ? b : 0));

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageLand,
        margin: marginPdf,
        build: (context) => [
          pw.Text(
            'Painel Tático - ApuraSUS (Consolidado)',
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: _pdfAzulSes,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            subtitle,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _pdfAzulSes,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            'Ano competência: ${d.ano}  |  Inclui RH (Pessoal): ${d.comRh ? "Sim" : "Não"}  |  '
            'Emitido em ${_fmtData.format(DateTime.now())} — Macro Sigma-H',
            style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800),
          ),
          if (obs.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              obs,
              style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800),
            ),
          ],
          pw.SizedBox(height: 4),
          _faixaAzulSesBarra('Unidades no relatório (${d.unidades.length})'),
          pw.SizedBox(height: 2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.45),
            columnWidths: const {
              0: pw.FlexColumnWidth(0.32),
              1: pw.FlexColumnWidth(1),
            },
            children: [
              _rowCabAzulSes(['Sigla', 'Unidade hospitalar']),
              ...d.unidades.map(
                (u) => pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(2.5),
                      child: pw.Text(
                        _pdfTextoSeguro(u.sigla),
                        style: const pw.TextStyle(fontSize: 7),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(2.5),
                      child: pw.Text(
                        _pdfTextoSeguro(u.nome),
                        style: const pw.TextStyle(fontSize: 7),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          _faixaAzulSesBarra('Indicadores consolidados (KPIs)'),
          pw.SizedBox(height: 2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.45),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.1),
              1: pw.FlexColumnWidth(0.9),
            },
            children: [
              _rowCabAzulSes(['Indicador', 'Valor']),
              _rowKpiPar('Total geral', _moedaPdf(d.totalGeral)),
              if (d.fonteRelatorioSgs && d.mediaMensal != null)
                _rowKpiPar(
                    'Média mensal (período)', _moedaPdf(d.mediaMensal!)),
              if (!d.fonteRelatorioSgs) ...[
                _rowKpiPar('Pessoal', _moedaPdf(d.pessoal)),
                _rowKpiPar('Material de consumo', _moedaPdf(d.material)),
                _rowKpiPar('Serviços de terceiros', _moedaPdf(d.servicos)),
                _rowKpiPar('Despesas gerais', _moedaPdf(d.despesas)),
              ],
              if (d.fonteRelatorioSgs)
                _rowKpiPar(
                  'Categorias (Pessoal / Material / Serviços / Despesas)',
                  'Não discriminadas neste relatório de referência',
                ),
            ],
          ),
          pw.SizedBox(height: 4),
          _faixaAzulSesBarra(
            d.fonteRelatorioSgs
                ? 'Evolução mensal (consolidado — ApuraSUS referência)'
                : 'Evolução mensal (total geral consolidado)',
          ),
          pw.SizedBox(height: 2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.45),
            columnWidths: {
              for (var i = 0; i < 13; i++) i: const pw.FlexColumnWidth(1),
            },
            children: [
              _rowCabAzulSes([...meses, 'Total ano'], alinharFim: true),
              pw.TableRow(
                children: [
                  for (var i = 0; i < 12; i++)
                    _celMoedaTaticoMensal(_moedaPdf(mensaisSafe[i])),
                  _celMoedaTaticoMensal(
                    _moedaPdf(totalAno),
                    negrito: true,
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            d.fonteRelatorioSgs
                ? 'Valores conforme relatório de referência (ApuraSUS) para o ano indicado. Macro Sigma-H.'
                : 'Valores somam importações Apurasus das unidades listadas. Macro Sigma-H.',
            style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
          ),
        ],
      ),
    );
    return doc.save();
  }

  /// Mesmo layout do PDF SES «Relatório Custos Hosp. Jan–Dez» (tabelas COM/SEM RH), **paisagem**.
  static Future<Uint8List> gerarRelatorioCustosHospitalaresSgsSesPaisagem({
    required int anoCompetencia,
    required List<HospitalSgs2025Linha> linhas,
    String? observacao,
  }) async {
    final doc = pw.Document();
    final pageLand = PdfPageFormat(
      PdfPageFormat.a4.height,
      PdfPageFormat.a4.width,
    );
    final obs = _pdfTextoSeguro(observacao);

    final completo =
        RelatorioCustosHospitalaresSgs2025.coberturaCompletaPdf(linhas);
    final totalComOficial = completo
        ? RelatorioCustosHospitalaresSgs2025.totalGeralComRhOficial
        : RelatorioCustosHospitalaresSgs2025.somarMensaisColunas(linhas, true)
            .fold<double>(0, (a, b) => a + b);
    final mediaComOficial = completo
        ? RelatorioCustosHospitalaresSgs2025.mediaMensalComRhOficial
        : totalComOficial / 12.0;
    final totalSemOficial = completo
        ? RelatorioCustosHospitalaresSgs2025.totalGeralSemRhOficial
        : RelatorioCustosHospitalaresSgs2025.somarMensaisColunas(linhas, false)
            .fold<double>(0, (a, b) => a + b);
    final mediaSemOficial = completo
        ? RelatorioCustosHospitalaresSgs2025.mediaMensalSemRhOficial
        : totalSemOficial / 12.0;
    final nHosp = linhas.length;

    pw.Widget celNomeHospital(
      String t,
      double fs, {
      bool bold = false,
      PdfColor? color,
    }) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: pw.Align(
            alignment: pw.Alignment.centerLeft,
            child: pw.Text(
              _pdfTextoSeguro(t),
              style: pw.TextStyle(
                fontSize: fs,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: color ?? PdfColors.black,
              ),
            ),
          ),
        );

    pw.Widget celMoeda(String t, double fs, {bool bold = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 1, vertical: 1.5),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                t,
                maxLines: 1,
                style: pw.TextStyle(
                  fontSize: fs.isFinite ? fs : 6,
                  fontWeight:
                      bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
            ),
          ),
        );

    pw.Widget celCab(String t, double fs) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                t,
                maxLines: 1,
                style: pw.TextStyle(
                  fontSize: fs,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
            ),
          ),
        );

    pw.Widget celCabEsquerda(String t, double fs) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: pw.Align(
            alignment: pw.Alignment.centerLeft,
            child: pw.Text(
              t,
              style: pw.TextStyle(
                fontSize: fs,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ),
        );

    pw.Table tabela(bool comRh) {
      final header = <String>[
        'Hospitais',
        for (var i = 0; i < 12; i++)
          RelatorioCustosHospitalaresSgs2025.etiquetaMesColuna(
              anoCompetencia, i),
        'Total',
        'Média 12 meses',
      ];
      final somaMensais =
          RelatorioCustosHospitalaresSgs2025.somarMensaisColunas(linhas, comRh);
      final grandTotal = somaMensais.fold<double>(0, (a, b) => a + b);
      final mediaGrand = grandTotal / 12.0;

      /// Largura total = área útil da página; colunas em proporção fixa (padrão relatório).
      final cw = <int, pw.TableColumnWidth>{
        0: const pw.FlexColumnWidth(2.35),
        for (var i = 1; i <= 12; i++) i: const pw.FlexColumnWidth(1),
        13: const pw.FlexColumnWidth(1.12),
        14: const pw.FlexColumnWidth(1.12),
      };

      return pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.45),
        columnWidths: cw,
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _pdfAzulSes),
            children: [
              celCabEsquerda(_pdfTextoSeguro(header[0]), 5.5),
              for (var i = 1; i < header.length; i++)
                celCab(_pdfTextoSeguro(header[i]), 5),
            ],
          ),
          ...linhas.asMap().entries.map((e) {
            final idx = e.key;
            final h = e.value;
            final pendente = _linhaRelatorioPendente(h.nomePdf);
            final m = comRh ? h.mensaisComRh : h.mensaisSemRh;
            final total = m.fold<double>(0, (a, b) => a + b);
            final media = total / 12.0;
            final zebra = idx.isOdd ? PdfColors.grey100 : PdfColors.white;
            final bg = pendente ? _pdfFundoLinhaPendente : zebra;
            const corAten = PdfColor(130 / 255, 61 / 255, 8 / 255);
            return pw.TableRow(
              decoration: pw.BoxDecoration(
                color: bg,
                border: pendente
                    ? const pw.Border(
                        left: pw.BorderSide(
                          color: PdfColors.orange800,
                          width: 3,
                        ),
                      )
                    : null,
              ),
              children: [
                celNomeHospital(
                  h.nomePdf,
                  5.5,
                  bold: pendente,
                  color: pendente ? corAten : null,
                ),
                ...m.map((v) => celMoeda(_moedaPdf(v), 5)),
                celMoeda(_moedaPdf(total), 5.5),
                celMoeda(_moedaPdf(media), 5.5),
              ],
            );
          }),
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            children: [
              celNomeHospital(
                  comRh ? 'TOTAL COM RH' : 'TOTAL SEM RH', 5.8,
                  bold: true),
              ...somaMensais.map((v) => celMoeda(_moedaPdf(v), 5, bold: true)),
              celMoeda(_moedaPdf(grandTotal), 5.8, bold: true),
              celMoeda(_moedaPdf(mediaGrand), 5.8, bold: true),
            ],
          ),
        ],
      );
    }

    pw.Widget resumoLinhaPdf({
      required String destaqueRh,
      required double total,
      required String periodoLabel,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(3),
        child: pw.RichText(
          text: pw.TextSpan(
            style: const pw.TextStyle(fontSize: 6.8, color: PdfColors.black),
            children: [
              const pw.TextSpan(text: 'Total '),
              pw.TextSpan(
                text: destaqueRh,
                style: pw.TextStyle(
                  color: PdfColors.red,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.TextSpan(text: ' $periodoLabel: '),
              pw.TextSpan(
                text: _moedaPdf(total),
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    final periodoLabel =
        '(Janeiro de $anoCompetencia a Dezembro de $anoCompetencia)';

    /// Topo mais estreito para caber tudo em uma página; laterais/rodapé estáveis.
    const marginPdf = pw.EdgeInsets.fromLTRB(20, 8, 20, 14);

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageLand,
        margin: marginPdf,
        build: (context) => [
          pw.Text(
            'Painel Tático - ApuraSUS (Consolidado)',
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: _pdfAzulSes,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Relatório Custos Hosp. Janeiro a Dezembro de $anoCompetencia',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _pdfAzulSes,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            'Fonte: referência embutida (SES-MT) — priorize importações ApuraSUS  |  '
            'Emitido em ${_fmtData.format(DateTime.now())} - Macro Sigma-H',
            style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800),
          ),
          if (obs.isNotEmpty) ...[
            pw.SizedBox(height: 3),
            pw.Text(
              obs,
              style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800),
            ),
          ],
          pw.SizedBox(height: 4),
          _faixaAzulSesBarra('TOTAL COM RH - APURASUS'),
          pw.SizedBox(height: 2),
          tabela(true),
          pw.SizedBox(height: 4),
          _faixaAzulSesBarra('TOTAL SEM RH - APURASUS'),
          pw.SizedBox(height: 2),
          tabela(false),
          pw.SizedBox(height: 3),
          pw.Text(
            'Atencao: linhas com fundo amarelo e borda laranja a esquerda = '
            'unidade pendente (sem importacao Apurasus no ano; nome com [PENDENTE]).',
            style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800),
          ),
          pw.SizedBox(height: 4),
          pw.Container(
            color: _pdfAzulSes,
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: pw.Text(
              'Totais apurados nos últimos 12 meses',
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.black, width: 0.5),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.2),
            },
            children: [
              pw.TableRow(
                children: [
                  resumoLinhaPdf(
                    destaqueRh: 'com RH',
                    total: totalComOficial,
                    periodoLabel: periodoLabel,
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(2),
                    child: pw.Text(
                      'Média Mensal ( $nHosp hospitais): ${_moedaPdf(mediaComOficial)}',
                      style: pw.TextStyle(
                        fontSize: 6.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              pw.TableRow(
                children: [
                  resumoLinhaPdf(
                    destaqueRh: 'sem RH',
                    total: totalSemOficial,
                    periodoLabel: periodoLabel,
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(2),
                    child: pw.Text(
                      'Média Mensal ( $nHosp hospitais): ${_moedaPdf(mediaSemOficial)}',
                      style: pw.TextStyle(
                        fontSize: 6.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 3),
            padding: const pw.EdgeInsets.all(4),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: 0.5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Fonte: referência embutida (SES-MT) — priorize importações ApuraSUS',
                  style: const pw.TextStyle(fontSize: 6.8),
                ),
                pw.SizedBox(height: 1),
                pw.Text(
                  'Atualizado em: ${_fmtDataSomenteDia.format(DateTime.now())}',
                  style: const pw.TextStyle(fontSize: 6.8),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Totais apurados nos últimos 12 meses. '
            'SECRETARIA DE ESTADO DE SAÚDE DE MATO GROSSO - '
            'SECRETARIA ADJUNTA DE GESTÃO HOSPITALAR ($nHosp hospitais no escopo).',
            style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700),
          ),
        ],
      ),
    );
    return doc.save();
  }

  static pw.TableRow _rowComparativoPdf(
    String rotulo,
    String colAnoMenor,
    String colAnoMaior,
    String colPct, {
    bool destaque = false,
    bool pendente = false,
  }) {
    final fs = destaque ? 7.2 : 6.9;
    final w = destaque || pendente ? pw.FontWeight.bold : pw.FontWeight.normal;
    const corNomePend = PdfColor(130 / 255, 61 / 255, 8 / 255);
    return pw.TableRow(
      decoration: pendente
          ? const pw.BoxDecoration(
              color: _pdfFundoLinhaPendente,
              border: pw.Border(
                left: pw.BorderSide(
                  color: PdfColors.orange800,
                  width: 3,
                ),
              ),
            )
          : null,
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
          child: pw.Text(
            _pdfTextoSeguro(rotulo),
            style: pw.TextStyle(
              fontSize: fs,
              fontWeight: w,
              color: pendente ? corNomePend : PdfColors.black,
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              _pdfAsciiComparativo(colAnoMenor),
              style: pw.TextStyle(fontSize: fs, fontWeight: w),
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              _pdfAsciiComparativo(colAnoMaior),
              style: pw.TextStyle(fontSize: fs, fontWeight: w),
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              _pdfAsciiComparativo(colPct),
              style: pw.TextStyle(fontSize: fs, fontWeight: w),
            ),
          ),
        ),
      ],
    );
  }

  /// Comparativo de totais anuais (COM RH e SEM RH), paisagem — mesmo padrão visual SES.
  static Future<Uint8List> gerarComparativoAnualPaisagem({
    required int anoAtual,
    required int anoAnterior,
    required List<LinhaComparativoAnualPdf> linhasComRh,
    required List<LinhaComparativoAnualPdf> linhasSemRh,
    String? observacao,
  }) async {
    final doc = pw.Document();
    final pageLand = PdfPageFormat(
      PdfPageFormat.a4.height,
      PdfPageFormat.a4.width,
    );
    const marginPdf = pw.EdgeInsets.fromLTRB(20, 8, 20, 14);
    final obs = _pdfTextoSeguro(observacao);
    final anoMenor = min(anoAtual, anoAnterior);
    final anoMaior = max(anoAtual, anoAnterior);

    pw.Widget blocoComparativo(
      String faixa,
      List<LinhaComparativoAnualPdf> linhas,
    ) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _faixaAzulSesBarra(faixa),
          pw.SizedBox(height: 2),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.45),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.35),
              1: pw.FlexColumnWidth(0.82),
              2: pw.FlexColumnWidth(0.82),
              3: pw.FlexColumnWidth(0.55),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _pdfAzulSes),
                children: [
                  pw.Padding(
                    padding:
                        const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: pw.Text(
                      'Unidade / indicador',
                      style: pw.TextStyle(
                        fontSize: 7.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.Padding(
                    padding:
                        const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: pw.Align(
                      alignment: pw.Alignment.centerRight,
                      child: pw.Text(
                        'Total $anoMenor',
                        style: pw.TextStyle(
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                  ),
                  pw.Padding(
                    padding:
                        const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: pw.Align(
                      alignment: pw.Alignment.centerRight,
                      child: pw.Text(
                        'Total $anoMaior',
                        style: pw.TextStyle(
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                  ),
                  pw.Padding(
                    padding:
                        const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: pw.Align(
                      alignment: pw.Alignment.centerRight,
                      child: pw.Text(
                        'Variação',
                        style: pw.TextStyle(
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              ...linhas.map(
                (l) {
                  final pendente =
                      !l.destaque && _linhaRelatorioPendente(l.rotulo);
                  return _rowComparativoPdf(
                    l.rotulo,
                    l.valorAnoMenor == null ? '-' : _moedaPdf(l.valorAnoMenor!),
                    _moedaPdf(l.valorAnoMaior),
                    l.variacaoPercentualTexto,
                    destaque: l.destaque,
                    pendente: pendente,
                  );
                },
              ),
            ],
          ),
        ],
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageLand,
        margin: marginPdf,
        build: (context) => [
          pw.Text(
            'Painel Tático - ApuraSUS (Consolidado)',
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: _pdfAzulSes,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Comparativo $anoMenor x $anoMaior (totais anuais consolidados)',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _pdfAzulSes,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            'Variação: (total $anoMaior - total $anoMenor) / total $anoMenor. '
            'Emitido em ${_fmtData.format(DateTime.now())} - Macro Sigma-H',
            style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800),
          ),
          if (obs.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              obs,
              style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800),
            ),
          ],
          pw.SizedBox(height: 5),
          blocoComparativo(
            'COMPARATIVO - TOTAL COM RH (ano civil)',
            linhasComRh,
          ),
          pw.SizedBox(height: 5),
          blocoComparativo(
            'COMPARATIVO - TOTAL SEM RH (ano civil)',
            linhasSemRh,
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Célula "-" na coluna do ano menor ou percentual "-" = sem base ou divisão por zero (não aplicável).',
            style: const pw.TextStyle(fontSize: 6.8, color: PdfColors.grey600),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Linhas com fundo amarelo e borda laranja: unidade sem importação ApuraSUS no ano ([PENDENTE]).',
            style: const pw.TextStyle(fontSize: 6.8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> gerarSgsConsolidado(DadosSgsConsolidadoPdf d) async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          _titulo('Macro Sigma-H - Painel ApuraSUS consolidado'),
          pw.SizedBox(height: 6),
          pw.Text(
            'Emitido em ${_fmtData.format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Unidades incluídas (${d.unidades.length})',
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 6),
          ...d.unidades.map(
            (u) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.Bullet(
                  text: '${u.sigla} - ${_pdfTextoSeguro(u.nome)}'),
            ),
          ),
          if (d.observacao != null && d.observacao!.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(_pdfTextoSeguro(d.observacao),
                style: const pw.TextStyle(fontSize: 9)),
          ],
          pw.SizedBox(height: 16),
          pw.Text(
            'Resumo por unidade e ano de referência',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            children: [
              _rowCab(
                  ['Unidade', 'Sigla', 'Ano ref.', 'Registros', 'Soma total']),
              ...d.linhas.map(
                (l) => pw.TableRow(
                  children: [
                    _cell(l.nomeUnidade, 8),
                    _cell(l.sigla, 8),
                    _cell('${l.anoReferencia}', 8),
                    _cell('${l.registros}', 8),
                    _cell(_moeda(l.somaTotal), 8),
                  ],
                ),
              ),
            ],
          ),
          if (d.mensaisAgregados != null &&
              d.mensaisAgregados!.isNotEmpty &&
              d.labelsMeses != null &&
              d.labelsMeses!.length == d.mensaisAgregados!.length) ...[
            pw.SizedBox(height: 20),
            pw.Text(
              'Totais por período (soma das unidades no escopo)',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              children: [
                pw.TableRow(
                  children: [
                    for (final lb in d.labelsMeses!)
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Text(
                          lb,
                          style: pw.TextStyle(
                            fontSize: 7,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    for (final v in d.mensaisAgregados!)
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Text(
                          _moeda(v),
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
          pw.SizedBox(height: 24),
          pw.Text(
            'Rodapé: totais ApuraSUS calculados a partir das importações por unidade. '
            'Macro Sigma-H.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _titulo(String s) => pw.Text(
        s,
        style: pw.TextStyle(
          fontSize: 16,
          fontWeight: pw.FontWeight.bold,
        ),
      );

  static pw.TableRow _rowCab(List<String> cols) => pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey300),
        children: cols
            .map(
              (c) => pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(
                  c,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            )
            .toList(),
      );

  static pw.Widget _cell(String t, double fontSize) => pw.Padding(
        padding: const pw.EdgeInsets.all(4),
        child: pw.Text(t, style: pw.TextStyle(fontSize: fontSize)),
      );
}


