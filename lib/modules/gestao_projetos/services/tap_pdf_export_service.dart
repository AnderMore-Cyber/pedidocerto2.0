import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../shared/brazil_figma_map_data.dart';
import '../models/gestao_projetos_models.dart';
import 'tap_hierarquia_codigo.dart';

/// Gera PDF do Termo de Abertura (dados do TAP + plano hierárquico + equipe RACI).
class TapPdfExportService {
  TapPdfExportService._();

  /// Fontes PDF padrão (Helvetica) não cobrem setas, travessão tipográfico, etc. — normaliza para ASCII.
  static String _pdfSafe(String? text) {
    if (text == null || text.isEmpty) return '';
    return text
        .replaceAll('\u2192', '->')
        .replaceAll('\u2190', '<-')
        .replaceAll('\u2026', '...')
        .replaceAll('\u2014', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u00B7', ' | ')
        .replaceAll('\u2022', '-')
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u00A0', ' ')
        .replaceAll('\uFEFF', '');
  }

  static String _fmtData(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static String _fmtPeriodo(DateTime ini, DateTime fim) =>
      '${_fmtData(ini)} a ${_fmtData(fim)}';

  static String _tipoLabel(ProjectModel p) {
    final t = TipoProjetoPublico.fromDb(p.tipoProjeto);
    if (t != null) return _pdfSafe(TipoProjetoPublico.label(t));
    return p.tipoProjeto?.isNotEmpty == true ? _pdfSafe(p.tipoProjeto) : '-';
  }

  /// Marca d’água: mapa do Brasil (fronteiras estaduais) em todas as páginas A4.
  ///
  /// Cada PNG é carregado com tolerância a falha (Web/deploy/cache): estados ausentes
  /// são omitidos para o PDF não quebrar inteiro.
  static Future<pw.Widget> _marcaDaguaBrasilA4() async {
    final sorted = [...kBrazilFigmaStates]..sort((a, b) => b.area.compareTo(a.area));

    const fmt = PdfPageFormat.a4;
    final pageW = fmt.width;
    final pageH = fmt.height;
    const vm = kBrazilFigmaLayoutVw;
    const vh = kBrazilFigmaLayoutVh;
    final scale = (pageW / vm < pageH / vh ? pageW / vm : pageH / vh) * 0.82;
    final originX = (pageW - vm * scale) / 2;
    final originY = (pageH - vh * scale) / 2;

    final children = <pw.Widget>[
      pw.Positioned.fill(
        child: pw.Container(color: PdfColor(232 / 255, 238 / 255, 244 / 255)),
      ),
    ];
    for (final e in sorted) {
      pw.ImageProvider? provider;
      try {
        final bd = await rootBundle.load(e.assetPath);
        if (bd.lengthInBytes > 0) {
          provider = pw.MemoryImage(bd.buffer.asUint8List());
        }
      } catch (err, st) {
        if (kDebugMode) {
          debugPrint(
            'TAP PDF: ignorando asset de mapa "${e.assetPath}" ($err)',
          );
          debugPrint('$st');
        }
      }
      if (provider == null) continue;

      final cx = brazilFigmaLonToX(e.lon);
      final cy = brazilFigmaLatToY(e.lat);
      final dw = e.srcW * kBrazilFigmaPieceScale * scale;
      final dh = e.srcH * kBrazilFigmaPieceScale * scale;
      final left = originX + (cx - e.srcW * kBrazilFigmaPieceScale / 2) * scale;
      final top = originY + (cy - e.srcH * kBrazilFigmaPieceScale / 2) * scale;
      children.add(
        pw.Positioned(
          left: left,
          top: top,
          child: pw.Opacity(
            opacity: e.isMatoGrosso ? 0.34 : 0.17,
            child: pw.SizedBox(
              width: dw,
              height: dh,
              child: pw.Image(
                provider,
                fit: pw.BoxFit.contain,
              ),
            ),
          ),
        ),
      );
    }
    return pw.Stack(children: children);
  }

  /// Retorna bytes do PDF (A4, multi-página).
  static Future<Uint8List> gerar({
    required ProjectModel projeto,
    required ProjectTree? arvore,
    required List<ProjectTeamMemberModel> equipe,
  }) async {
    final marcaDagua = await _marcaDaguaBrasilA4();

    final doc = pw.Document(
      author: 'SES Projetos',
      title: 'TAP - ${projeto.nome}',
    );

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          buildBackground: (pw.Context context) => pw.FullPage(
            ignoreMargins: true,
            child: marcaDagua,
          ),
        ),
        build: (context) => [
          pw.Text(
            'Governo do Estado de Mato Grosso | Secretaria de Estado de Saúde | SES Projetos',
            style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 4),
          pw.Header(
            level: 0,
            child: pw.Text(
              'Termo de Abertura de Projeto (TAP)',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            _pdfSafe(projeto.nome),
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Status: ${_pdfSafe(StatusProjetoPublico.labelPt(projeto.status))} | '
            'Tipo: ${_tipoLabel(projeto)}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 12),
          _bloco(
            'Identificação e prazos',
            [
              _linhaOpt('Órgão / unidade', projeto.orgaoUnidade),
              _linhaOpt(
                'Período',
                '${_fmtData(projeto.dataInicio)} a ${_fmtData(projeto.dataFim)}',
              ),
              if (projeto.orcamentoEstimado != null)
                _linhaOpt(
                  'Orçamento estimado (R\$)',
                  projeto.orcamentoEstimado!.toStringAsFixed(2),
                ),
            ].whereType<pw.Widget>().toList(),
          ),
          _bloco(
            'Descrição',
            [
              if (projeto.descricao != null && projeto.descricao!.trim().isNotEmpty)
                pw.Text(_pdfSafe(projeto.descricao), style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
          _bloco(
            'Justificativa',
            [
              if (projeto.justificativa != null && projeto.justificativa!.trim().isNotEmpty)
                pw.Text(_pdfSafe(projeto.justificativa), style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
          _bloco(
            'Objetivos',
            [
              if (projeto.objetivos != null && projeto.objetivos!.trim().isNotEmpty)
                pw.Text(_pdfSafe(projeto.objetivos), style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
          _bloco(
            'Escopo',
            [
              if (projeto.escopo != null && projeto.escopo!.trim().isNotEmpty)
                pw.Text(_pdfSafe(projeto.escopo), style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
          _bloco(
            'Alinhamento estratégico',
            [
              if (projeto.alinhamentoEstrategico != null &&
                  projeto.alinhamentoEstrategico!.trim().isNotEmpty)
                pw.Text(_pdfSafe(projeto.alinhamentoEstrategico), style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
          if (projeto.riscosIniciais.isNotEmpty)
            _bloco(
              'Riscos iniciais',
              projeto.riscosIniciais
                  .map(
                    (r) => pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 4),
                      child: pw.Text('- ${_pdfSafe(r.descricao)}', style: const pw.TextStyle(fontSize: 10)),
                    ),
                  )
                  .toList(),
            ),
          pw.NewPage(),
          pw.Header(level: 1, text: 'Plano executivo (etapas -> entregas -> tarefas)'),
          pw.SizedBox(height: 8),
          pw.Text(
            'Numeração: etapa n.0; entregas n.1, n.2, ...; tarefas n.m.1, n.m.2, ...',
            style: pw.TextStyle(fontSize: 9, fontStyle: pw.FontStyle.italic),
          ),
          pw.SizedBox(height: 8),
          if (arvore == null || arvore.areas.isEmpty)
            pw.Text('Nenhuma etapa cadastrada.', style: const pw.TextStyle(fontSize: 10))
          else
            ..._planoPdf(arvore),
          pw.NewPage(),
          pw.Header(level: 1, text: 'Equipe envolvida no projeto'),
          pw.SizedBox(height: 6),
          pw.Text(
            'Pessoas designadas para o TAP e execucao, com funcao e codigo de participacao na governanca (R/A/C/I).',
            style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700, fontStyle: pw.FontStyle.italic),
          ),
          pw.SizedBox(height: 10),
          if (equipe.isEmpty)
            pw.Text('Nenhum membro cadastrado na equipe do projeto.', style: const pw.TextStyle(fontSize: 10))
          else
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(2.2),
                1: const pw.FlexColumnWidth(1.4),
                2: const pw.FlexColumnWidth(0.6),
                3: const pw.FlexColumnWidth(1.2),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                  children: [
                    _celCab('Nome'),
                    _celCab('Funcao / papel'),
                    _celCab('Cod. R A C I'),
                    _celCab('Portaria'),
                  ],
                ),
                ...equipe.map(
                  (m) => pw.TableRow(
                    children: [
                      _cel(_pdfSafe(m.usuarioNome ?? m.usuarioId)),
                      _cel(_pdfSafe(m.papel)),
                      _cel(m.raciCodigo.dbValue),
                      _cel(
                        m.portariaDesignacao == null || m.portariaDesignacao!.trim().isEmpty
                            ? '-'
                            : _pdfSafe(m.portariaDesignacao),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Documento gerado para impressão. Integrações SEI/PNCP (quando houver): '
            'SEI ${projeto.seiNumeroProcesso?.trim().isNotEmpty == true ? _pdfSafe(projeto.seiNumeroProcesso) : '-'} | '
            'PNCP ${projeto.pncpIdentificador?.trim().isNotEmpty == true ? _pdfSafe(projeto.pncpIdentificador) : '-'}',
            style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _celCab(String t) => pw.Padding(
        padding: const pw.EdgeInsets.all(4),
        child: pw.Text(
          t,
          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
        ),
      );

  static pw.Widget _cel(String t) => pw.Padding(
        padding: const pw.EdgeInsets.all(4),
        child: pw.Text(t, style: const pw.TextStyle(fontSize: 9)),
      );

  static List<pw.Widget> _planoPdf(ProjectTree arvore) {
    final out = <pw.Widget>[];
    for (var ai = 0; ai < arvore.areas.length; ai++) {
      final at = arvore.areas[ai];
      final ce = TapHierarquiaCodigo.etapa(ai + 1);
      final a = at.area;
      final linhaEtapa = <String>[
        'Período: ${_fmtPeriodo(a.dataInicio, a.dataFim)}',
        if (a.teamNome != null && a.teamNome!.trim().isNotEmpty) 'Time: ${_pdfSafe(a.teamNome)}',
        if (a.responsavelNome != null && a.responsavelNome!.trim().isNotEmpty)
          'Resp.: ${_pdfSafe(a.responsavelNome)}',
      ].join(' | ');

      out.add(
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey500, width: 0.75),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            color: PdfColors.grey100,
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.RichText(
                text: pw.TextSpan(
                  children: [
                    pw.TextSpan(
                      text: 'ETAPA ',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey800,
                      ),
                    ),
                    pw.TextSpan(
                      text: '$ce  ${_pdfSafe(a.nome)}',
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(linhaEtapa, style: const pw.TextStyle(fontSize: 9)),
            ],
          ),
        ),
      );
      for (var di = 0; di < at.demands.length; di++) {
        final dt = at.demands[di];
        final cd = TapHierarquiaCodigo.entrega(ai + 1, di + 1);
        final d = dt.demand;
        final linhaEnt = <String>[
          _fmtPeriodo(d.dataInicio, d.dataFim),
          if (d.responsavelNome != null && d.responsavelNome!.trim().isNotEmpty)
            'Resp.: ${_pdfSafe(d.responsavelNome)}',
        ].join(' | ');

        out.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 8, bottom: 8),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 0),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5)),
                  ),
                  child: pw.RichText(
                    text: pw.TextSpan(
                      children: [
                        pw.TextSpan(
                          text: 'Entrega ',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.teal800,
                          ),
                        ),
                        pw.TextSpan(
                          text: '$cd  ${_pdfSafe(d.nome)}',
                          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4, left: 2),
                  child: pw.Text(linhaEnt, style: const pw.TextStyle(fontSize: 8)),
                ),
              ],
            ),
          ),
        );
        for (var ti = 0; ti < dt.tasks.length; ti++) {
          final tk = dt.tasks[ti];
          final ct = TapHierarquiaCodigo.tarefa(ai + 1, di + 1, ti + 1);
          final linhaTar = <String>[
            _fmtPeriodo(tk.dataInicio, tk.dataFim),
            if (tk.responsavelNome != null && tk.responsavelNome!.trim().isNotEmpty)
              _pdfSafe(tk.responsavelNome),
          ].join(' | ');

          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 22, bottom: 6),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    margin: const pw.EdgeInsets.only(top: 3, right: 6),
                    width: 5,
                    height: 5,
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey600,
                      shape: pw.BoxShape.circle,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.RichText(
                          text: pw.TextSpan(
                            children: [
                              pw.TextSpan(
                                text: 'Tarefa ',
                                style: pw.TextStyle(
                                  fontSize: 7,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.grey700,
                                ),
                              ),
                              pw.TextSpan(
                                text: '$ct  ${_pdfSafe(tk.titulo)}',
                                style: const pw.TextStyle(fontSize: 9),
                              ),
                            ],
                          ),
                        ),
                        pw.Text(
                          linhaTar,
                          style: pw.TextStyle(fontSize: 8, color: PdfColors.grey800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      }
    }
    return out;
  }

  static pw.Widget? _linhaOpt(String rotulo, String? valor) {
    if (valor == null || valor.trim().isEmpty) return null;
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$rotulo: ',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.TextSpan(text: _pdfSafe(valor), style: const pw.TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _bloco(String titulo, List<pw.Widget> children) {
    if (children.isEmpty) return pw.SizedBox();
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 12),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            titulo,
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          ...children,
        ],
      ),
    );
  }
}
