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

  /// Quando verdadeiro, totais/mensais refletem o relatório SGS (não há
  /// discriminação por categoria no documento oficial).
  final bool fonteRelatorioSgs;
  final double? mediaMensal;
}

/// Linha resumo SGS por unidade no PDF.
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
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          _titulo('Pedido Certo - Painel Tático consolidado (Apurasus)'),
          pw.SizedBox(height: 6),
          pw.Text(
            'Emitido em ${_fmtData.format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Parâmetros',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Bullet(
            text:
                'Ano de competência: ${d.ano}  |  Inclui RH (Pessoal): ${d.comRh ? "Sim" : "Não"}',
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Unidades incluídas no relatório (${d.unidades.length})',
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
                text: '${u.sigla} - ${_pdfTextoSeguro(u.nome)}',
              ),
            ),
          ),
          if (d.observacao != null && d.observacao!.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(_pdfTextoSeguro(d.observacao),
                style: const pw.TextStyle(fontSize: 9)),
          ],
          pw.SizedBox(height: 20),
          pw.Text(
            'Indicadores consolidados (KPIs)',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            children: [
              _rowCab(['Indicador', 'Valor']),
              _rowDados(['Total geral', _moeda(d.totalGeral)]),
              if (d.fonteRelatorioSgs && d.mediaMensal != null)
                _rowDados(
                    ['Média mensal (período)', _moeda(d.mediaMensal!)]),
              if (!d.fonteRelatorioSgs) ...[
                _rowDados(['Pessoal', _moeda(d.pessoal)]),
                _rowDados(['Material de consumo', _moeda(d.material)]),
                _rowDados(['Serviços de terceiros', _moeda(d.servicos)]),
                _rowDados(['Despesas gerais', _moeda(d.despesas)]),
              ],
              if (d.fonteRelatorioSgs)
                _rowDados([
                  'Categorias (Pessoal / Material / Serviços / Despesas)',
                  'Não discriminadas no relatório SGS deste período',
                ]),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            d.fonteRelatorioSgs
                ? 'Evolução mensal (consolidado - fonte SGS)'
                : 'Evolução mensal (TOTAL GERAL consolidado)',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            children: [
              _rowCab([...meses, 'Total ano']),
              pw.TableRow(
                children: [
                  for (var i = 0; i < 12; i++)
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        _moeda(d.mensais[i]),
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(4),
                    child: pw.Text(
                      _moeda(d.mensais.fold<double>(0, (a, b) => a + b)),
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 24),
          pw.Text(
            d.fonteRelatorioSgs
                ? 'Rodapé: valores conforme Relatório Custos Hosp. Janeiro a '
                    'Dezembro de 2025 (Sistema de Gestão em Saúde - SGS), para o '
                    'ano de competência indicado. Documento gerado pelo Pedido Certo.'
                : 'Rodapé: valores somam importações Apurasus das unidades listadas, '
                    'para o ano indicado. Documento gerado pelo sistema Pedido Certo.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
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

    pw.Widget celNomeHospital(String t, double fs, {bool bold = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          child: pw.Align(
            alignment: pw.Alignment.centerLeft,
            child: pw.Text(
              _pdfTextoSeguro(t),
              style: pw.TextStyle(
                fontSize: fs,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
        );

    pw.Widget celMoeda(String t, double fs, {bool bold = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 3),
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
          padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 4),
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
          padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 4),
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

      final cw = <int, pw.TableColumnWidth>{
        0: const pw.FixedColumnWidth(118),
      };
      for (var i = 1; i <= 12; i++) {
        cw[i] = const pw.FixedColumnWidth(48);
      }
      cw[13] = const pw.FixedColumnWidth(52);
      cw[14] = const pw.FixedColumnWidth(52);

      return pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.45),
        columnWidths: cw,
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: _pdfAzulSes),
            children: [
              celCabEsquerda(_pdfTextoSeguro(header[0]), 6),
              for (var i = 1; i < header.length; i++)
                celCab(_pdfTextoSeguro(header[i]), 5.5),
            ],
          ),
          ...linhas.asMap().entries.map((e) {
            final idx = e.key;
            final h = e.value;
            final m = comRh ? h.mensaisComRh : h.mensaisSemRh;
            final total = m.fold<double>(0, (a, b) => a + b);
            final media = total / 12.0;
            final zebra = idx.isOdd ? PdfColors.grey100 : PdfColors.white;
            return pw.TableRow(
              decoration: pw.BoxDecoration(color: zebra),
              children: [
                celNomeHospital(h.nomePdf, 6),
                ...m.map((v) => celMoeda(_moedaPdf(v), 5.5)),
                celMoeda(_moedaPdf(total), 6),
                celMoeda(_moedaPdf(media), 6),
              ],
            );
          }),
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            children: [
              celNomeHospital(
                  comRh ? 'TOTAL COM RH' : 'TOTAL SEM RH', 6.5,
                  bold: true),
              ...somaMensais.map((v) => celMoeda(_moedaPdf(v), 5.5, bold: true)),
              celMoeda(_moedaPdf(grandTotal), 6.5, bold: true),
              celMoeda(_moedaPdf(mediaGrand), 6.5, bold: true),
            ],
          ),
        ],
      );
    }

    pw.Widget faixaTituloBloco(String titulo) => pw.Container(
          color: _pdfAzulSes,
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: pw.Text(
            _pdfTextoSeguro(titulo),
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
        );

    pw.Widget resumoLinhaPdf({
      required String destaqueRh,
      required double total,
      required String periodoLabel,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(5),
        child: pw.RichText(
          text: pw.TextSpan(
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black),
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

    /// Largura intrínseca das tabelas (evita `double.infinity` sob constraints
    /// ilimitadas do [pw.FittedBox], que gerava escala NaN no pacote pdf).
    const contentPdfW =
        118.0 + 12 * 48.0 + 52.0 + 52.0;

    doc.addPage(
      pw.Page(
        pageFormat: pageLand,
        margin: const pw.EdgeInsets.all(8),
        build: (context) => pw.FittedBox(
          fit: pw.BoxFit.contain,
          alignment: pw.Alignment.topCenter,
          child: pw.SizedBox(
            width: contentPdfW,
            child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                'Relatório Custos Hosp. Janeiro a Dezembro de $anoCompetencia',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: _pdfAzulSes,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                'Fonte: Sistema de Gestão em Saúde - SGS',
                style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey800),
              ),
              pw.Text(
                'Emitido em ${_fmtData.format(DateTime.now())} - Pedido Certo',
                style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
              ),
              if (obs.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  obs,
                  style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800),
                ),
              ],
              pw.SizedBox(height: 3),
              faixaTituloBloco('TOTAL COM RH - SISTEMA SGS'),
              pw.SizedBox(height: 2),
              tabela(true),
              pw.SizedBox(height: 3),
              faixaTituloBloco('TOTAL SEM RH - SISTEMA SGS'),
              pw.SizedBox(height: 2),
              tabela(false),
              pw.SizedBox(height: 3),
              pw.Container(
                color: _pdfAzulSes,
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: pw.Text(
                  'Totais apurados nos últimos 12 meses',
                  style: pw.TextStyle(
                    fontSize: 8,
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
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Text(
                          'Média Mensal ( $nHosp hospitais): ${_moedaPdf(mediaComOficial)}',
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
                      resumoLinhaPdf(
                        destaqueRh: 'sem RH',
                        total: totalSemOficial,
                        periodoLabel: periodoLabel,
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Text(
                          'Média Mensal ( $nHosp hospitais): ${_moedaPdf(mediaSemOficial)}',
                          style: pw.TextStyle(
                            fontSize: 7,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              pw.Container(
                margin: const pw.EdgeInsets.only(top: 4),
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.black, width: 0.5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Fonte: Sistema de Gestão em Saúde - SGS',
                      style: const pw.TextStyle(fontSize: 7.5),
                    ),
                    pw.Text(
                      'Atualizado em: ${_fmtDataSomenteDia.format(DateTime.now())}',
                      style: const pw.TextStyle(fontSize: 7.5),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                'Totais apurados nos últimos 12 meses. '
                'SECRETARIA DE ESTADO DE SAÚDE DE MATO GROSSO - '
                'SECRETARIA ADJUNTA DE GESTÃO HOSPITALAR ($nHosp hospitais no escopo).',
                style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700),
              ),
            ],
            ),
          ),
        ),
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
          _titulo('Pedido Certo - Painel SGS consolidado'),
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
            'Rodapé: totais SGS calculados a partir das importações por unidade. '
            'Pedido Certo.',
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

  static pw.TableRow _rowDados(List<String> cols) => pw.TableRow(
        children: cols
            .map(
              (c) => pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(c, style: const pw.TextStyle(fontSize: 9)),
              ),
            )
            .toList(),
      );

  static pw.Widget _cell(String t, double fontSize) => pw.Padding(
        padding: const pw.EdgeInsets.all(4),
        child: pw.Text(t, style: pw.TextStyle(fontSize: fontSize)),
      );
}
