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
  static final _fmtMoeda = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
    decimalDigits: 2,
  );

  static String _moeda(double v) => _fmtMoeda.format(v);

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
          _titulo('Pedido Certo — Painel Tático consolidado (Apurasus)'),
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
                text: '${u.sigla} — ${u.nome}',
              ),
            ),
          ),
          if (d.observacao != null && d.observacao!.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(d.observacao!, style: const pw.TextStyle(fontSize: 9)),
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
                ? 'Evolução mensal (consolidado — fonte SGS)'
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
                    'Dezembro de 2025 (Sistema de Gestão em Saúde — SGS), para o '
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

    pw.Widget cel(String t, double fs, {bool bold = false}) => pw.Padding(
          padding: const pw.EdgeInsets.all(3),
          child: pw.Text(
            t,
            style: pw.TextStyle(
              fontSize: fs,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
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
      cw[13] = const pw.FixedColumnWidth(56);
      cw[14] = const pw.FixedColumnWidth(56);

      return pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.45),
        columnWidths: cw,
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: header.map((h) => cel(h, 6.5, bold: true)).toList(),
          ),
          ...linhas.map((h) {
            final m = comRh ? h.mensaisComRh : h.mensaisSemRh;
            final total = m.fold<double>(0, (a, b) => a + b);
            final media = total / 12.0;
            return pw.TableRow(
              children: [
                cel(h.nomePdf, 6),
                ...m.map((v) => cel(_moeda(v), 5.5)),
                cel(_moeda(total), 6),
                cel(_moeda(media), 6),
              ],
            );
          }),
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            children: [
              cel(comRh ? 'TOTAL COM RH' : 'TOTAL SEM RH', 6.5, bold: true),
              ...somaMensais.map((v) => cel(_moeda(v), 5.5, bold: true)),
              cel(_moeda(grandTotal), 6.5, bold: true),
              cel(_moeda(mediaGrand), 6.5, bold: true),
            ],
          ),
        ],
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageLand,
        margin: const pw.EdgeInsets.all(22),
        build: (context) => [
          pw.Text(
            'Relatório Custos Hosp. Janeiro a Dezembro de $anoCompetencia',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Fonte: Sistema de Gestão em Saúde — SGS',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800),
          ),
          pw.Text(
            'Emitido em ${_fmtData.format(DateTime.now())} — Pedido Certo',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
          ),
          if (observacao != null && observacao.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Text(observacao,
                style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800)),
          ],
          pw.SizedBox(height: 10),
          pw.Text(
            'TOTAL COM RH - SISTEMA SGS',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          tabela(true),
          pw.SizedBox(height: 14),
          pw.Text(
            'TOTAL SEM RH - SISTEMA SGS',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          tabela(false),
          pw.SizedBox(height: 12),
          pw.Text(
            'Totais apurados nos últimos 12 meses. '
            'SECRETARIA DE ESTADO DE SAÚDE DE MATO GROSSO — '
            'SECRETARIA ADJUNTA DE GESTÃO HOSPITALAR (${linhas.length} hospitais no escopo).',
            style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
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
          _titulo('Pedido Certo — Painel SGS consolidado'),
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
              child: pw.Bullet(text: '${u.sigla} — ${u.nome}'),
            ),
          ),
          if (d.observacao != null && d.observacao!.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(d.observacao!, style: const pw.TextStyle(fontSize: 9)),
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
