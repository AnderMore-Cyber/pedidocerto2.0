import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../modules/custo_unidade/services/custos_hospitalares_xlsx_parser.dart';

/// PDF em paisagem para o relatório «Custos hospitalares» carregado de planilha Excel.
class RelatorioCustosHospitalaresXlsxPdfService {
  RelatorioCustosHospitalaresXlsxPdfService._();

  static final _fmtDataHora =
      DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
  static final _fmtMoeda = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
    decimalDigits: 2,
  );

  /// Navy Macro Sigma-H (#002D62).
  static const PdfColor _pdfNavy =
      PdfColor(0, 45 / 255, 98 / 255);

  static const PdfColor _pdfFundoPendente =
      PdfColor(255 / 255, 248 / 255, 225 / 255);

  static const PdfColor _pdfTextoPendente =
      PdfColor(130 / 255, 61 / 255, 8 / 255);

  static String _moedaPdf(double v) =>
      _fmtMoeda.format(v.isFinite ? v : 0.0);

  static String _pdfTextoSeguro(String? s) {
    if (s == null || s.isEmpty) return '';
    return s
        .replaceAll('\u2014', ' - ')
        .replaceAll('\u2013', '-')
        .replaceAll('\u00A0', ' ')
        .replaceAll('\u00AB', '"')
        .replaceAll('\u00BB', '"');
  }

  /// Gera PDF A4 paisagem com tabela hospitais × meses (mesmo critério da tela).
  static Future<Uint8List> gerarPaisagem({
    required String titulo,
    required String? nomeArquivoOrigem,
    required String? nomeAba,
    required int? anoCompetencia,
    required String rotuloLinhaResumo,
    required List<CustosHospHospitalResumo> linhas,
    required List<String> rotulosMeses,
    List<CustosHospContaHierarquia> hierarquiaContaCusteio = const [],
    int? indiceUltimaLinhaInclusaCusteio,
  }) async {
    final nMeses = rotulosMeses.length;
    final totaisMes = List<double>.filled(nMeses, 0);
    var totalGeral = 0.0;
    for (final h in linhas) {
      for (var i = 0; i < nMeses; i++) {
        final v = i < h.valoresMeses.length ? h.valoresMeses[i] : null;
        if (v != null) totaisMes[i] += v;
      }
      if (h.totalAnual != null) totalGeral += h.totalAnual!;
    }

    final doc = pw.Document();
    final pageFormat = PdfPageFormat(
      PdfPageFormat.a4.height,
      PdfPageFormat.a4.width,
    );

    pw.Widget celNome(String t, double fs,
        {bool bold = false, bool pendente = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: pw.Align(
          alignment: pw.Alignment.centerLeft,
          child: pw.Text(
            _pdfTextoSeguro(t),
            maxLines: 2,
            style: pw.TextStyle(
              fontSize: fs,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: pendente ? _pdfTextoPendente : PdfColors.black,
            ),
          ),
        ),
      );
    }

    pw.Widget celMoeda(String t, double fs, {bool bold = false}) {
      return pw.Padding(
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
                fontSize: fs,
                fontWeight:
                    bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
        ),
      );
    }

    pw.Widget celCab(String t, double fs, {bool esquerda = false}) {
      final w = pw.Text(
        _pdfTextoSeguro(t),
        maxLines: 1,
        style: pw.TextStyle(
          fontSize: fs,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
      );
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: esquerda
            ? pw.Align(alignment: pw.Alignment.centerLeft, child: w)
            : pw.Align(alignment: pw.Alignment.centerRight, child: w),
      );
    }

    final header = <String>[
      'Hospitais',
      ...rotulosMeses,
      'Total',
    ];

    final cw = <int, pw.TableColumnWidth>{
      0: const pw.FlexColumnWidth(2.4),
      for (var i = 0; i < nMeses; i++) i + 1: const pw.FlexColumnWidth(1),
      nMeses + 1: const pw.FlexColumnWidth(1.15),
    };

    final tabela = pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.45),
      columnWidths: cw,
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _pdfNavy),
          children: [
            celCab(header[0], 5.5, esquerda: true),
            for (var i = 1; i < header.length; i++) celCab(header[i], 4.8),
          ],
        ),
        ...linhas.asMap().entries.map((e) {
          final h = e.value;
          final pend = h.pendente;
          final bg = pend ? _pdfFundoPendente : PdfColors.white;
          final nome = pend ? '${h.nomeHospital}  [PENDENTE]' : h.nomeHospital;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: bg),
            children: [
              celNome(nome, 5.2, bold: pend, pendente: pend),
              ...List.generate(nMeses, (i) {
                final v = i < h.valoresMeses.length ? h.valoresMeses[i] : null;
                final txt = v == null ? '-' : _moedaPdf(v);
                return celMoeda(txt, 4.8);
              }),
              celMoeda(
                h.totalAnual == null ? '-' : _moedaPdf(h.totalAnual!),
                5,
                bold: false,
              ),
            ],
          );
        }),
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            celNome('TOTAL', 5.5, bold: true),
            ...totaisMes.map((t) => celMoeda(_moedaPdf(t), 5, bold: true)),
            celMoeda(_moedaPdf(totalGeral), 5.2, bold: true),
          ],
        ),
      ],
    );

    final subtitulos = <String>[
      if (nomeArquivoOrigem != null && nomeArquivoOrigem.isNotEmpty)
        'Arquivo: $nomeArquivoOrigem',
      if (nomeAba != null && nomeAba.isNotEmpty) 'Aba: $nomeAba',
      if (anoCompetencia != null) 'Ano competência (cabeçalho): $anoCompetencia',
      'Linha de totais: ${_pdfTextoSeguro(rotuloLinhaResumo)}',
      if (indiceUltimaLinhaInclusaCusteio != null)
        'Coluna Conta: estrutura até custeio (linha $indiceUltimaLinhaInclusaCusteio; investimentos abaixo omitidos).',
    ];

    final blocoHierarquia = hierarquiaContaCusteio.isEmpty
        ? <pw.Widget>[]
        : <pw.Widget>[
            pw.Text(
              'Estrutura da planilha (coluna «Conta») — conjuntos e subconjuntos',
              style: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: _pdfNavy,
              ),
            ),
            pw.SizedBox(height: 4),
            ...hierarquiaContaCusteio.map(
              (h) => pw.Padding(
                padding: pw.EdgeInsets.only(
                  left: 2 + h.nivel * 10,
                  bottom: 1.5,
                ),
                child: pw.Text(
                  _pdfTextoSeguro(h.rotulo),
                  style: pw.TextStyle(
                    fontSize: 6.5,
                    fontWeight: h.isTotalOuSubtotal
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal,
                  ),
                ),
              ),
            ),
            pw.SizedBox(height: 10),
          ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Text(
            _pdfTextoSeguro(titulo),
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _pdfNavy,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Gerado em ${_fmtDataHora.format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
          ),
          if (subtitulos.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            ...subtitulos.map(
              (s) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 2),
                child: pw.Text(
                  _pdfTextoSeguro(s),
                  style: const pw.TextStyle(
                    fontSize: 7.5,
                    color: PdfColors.black,
                  ),
                ),
              ),
            ),
          ],
          ...blocoHierarquia,
          pw.SizedBox(height: 10),
          tabela,
          pw.SizedBox(height: 12),
          pw.Text(
            'Fonte: valores extraídos da planilha Excel carregada neste equipamento. '
            'Macro Sigma-H.',
            style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
          ),
        ],
      ),
    );

    return doc.save();
  }
}
