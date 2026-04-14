import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../shared/brazil_figma_map_data.dart';
import '../models/gestao_projetos_models.dart';
import 'tap_hierarquia_codigo.dart';

/// Gera PDF do Termo de Abertura (dados do TAP + plano hierárquico + responsáveis e pré-requisitos).
class TapPdfExportService {
  TapPdfExportService._();

  /// Fontes PDF padrão (Helvetica) não cobrem setas, travessão tipográfico, emoji, etc.
  static String _pdfSafe(String? text) {
    if (text == null || text.isEmpty) return '';
    var s = text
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
    return _removerRunesSemSuporteHelvetica(s);
  }

  /// Evita quadrados (tofu) no PDF: remove emoji e pictogramas fora da fonte base.
  static String _removerRunesSemSuporteHelvetica(String s) {
    final out = StringBuffer();
    for (final r in s.runes) {
      if (_runeIndesejadoPdf(r)) continue;
      out.writeCharCode(r);
    }
    return out.toString().replaceAll(RegExp(r' {2,}'), ' ').trim();
  }

  static bool _runeIndesejadoPdf(int r) {
    if (r == 0x200D || r == 0xFE0F || r == 0xFE0E) return true;
    if (r >= 0x1F000 && r <= 0x1FAFF) return true;
    if (r >= 0x2600 && r <= 0x27BF) return true;
    if (r >= 0x2300 && r <= 0x23FF) return true;
    if (r >= 0x2B00 && r <= 0x2BFF) return true;
    return false;
  }

  static const pw.TextStyle _estiloCorpo =
      pw.TextStyle(fontSize: 9.5, lineSpacing: 0.12);
  static const pw.TextStyle _estiloCorpoPeq =
      pw.TextStyle(fontSize: 8.8, lineSpacing: 0.1);
  static pw.TextStyle get _estiloTituloSecao => pw.TextStyle(
        fontSize: 10.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.teal900,
      );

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
    final sorted = [...kBrazilFigmaStates]
      ..sort((a, b) => b.area.compareTo(a.area));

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
        child: pw.Container(
            color: const PdfColor(232 / 255, 238 / 255, 244 / 255)),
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
            // Alinhado ao PortalMapaFundo (~80% transparência no conjunto do mapa).
            opacity: e.isMatoGrosso ? 0.105 : 0.052,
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
  ///
  /// [nomePatrocinador] e [nomeGerente]: nomes já resolvidos (usuário da base ou manual no TAP).
  static Future<Uint8List> gerar({
    required ProjectModel projeto,
    required ProjectTree? arvore,
    String? nomePatrocinador,
    String? nomeGerente,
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
          margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 30),
          buildBackground: (pw.Context context) => pw.FullPage(
            ignoreMargins: true,
            child: marcaDagua,
          ),
        ),
        header: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 5),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.35),
            ),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  'SES Projetos · MT',
                  style: const pw.TextStyle(
                      fontSize: 7.2, color: PdfColors.grey600),
                ),
              ),
              pw.Expanded(
                child: pw.Text(
                  _pdfSafe(projeto.nome),
                  textAlign: pw.TextAlign.right,
                  maxLines: 2,
                  style: pw.TextStyle(
                    fontSize: 7.2,
                    color: PdfColors.grey800,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.only(top: 6),
          child: pw.Text(
            'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          pw.Text(
            'Governo do Estado de Mato Grosso | Secretaria de Estado de Saúde | SES Projetos',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 3),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.only(bottom: 6),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.teal700, width: 1.2),
              ),
            ),
            child: pw.Text(
              'Termo de Abertura de Projeto (TAP)',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.teal900,
              ),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            _pdfSafe(projeto.nome),
            style: pw.TextStyle(
              fontSize: 12.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            'Status: ${_pdfSafe(StatusProjetoPublico.labelPt(projeto.status))} | '
            'Tipo: ${_tipoLabel(projeto)}',
            style: _estiloCorpoPeq,
          ),
          pw.SizedBox(height: 8),
          _secaoIdentificacao(
            projeto,
            nomePatrocinador: nomePatrocinador,
            nomeGerente: nomeGerente,
          ),
          _secaoParagrafoRich('Descrição', projeto.descricao),
          _secaoParagrafoRich('Justificativa', projeto.justificativa),
          _secaoParagrafoRich('Objetivos', projeto.objetivos),
          _secaoEscopoPdf(projeto),
          _secaoSolicitacoesAltaGestaoPdf(projeto),
          _secaoParagrafoRich(
              'Alinhamento estratégico', projeto.alinhamentoEstrategico),
          _secaoRiscos(projeto),
          pw.NewPage(),
          pw.Inseparable(
            canSpan: false,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  'Plano executivo (etapas -> entregas -> tarefas -> checklist)',
                  style: _estiloTituloSecao,
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'Numeração: etapa n.0; entregas n.1, n.2, ...; tarefas n.m.1, n.m.2, ...; '
                  'abaixo de cada tarefa, itens de checklist ativos (quando houver).',
                  style: pw.TextStyle(
                    fontSize: 8.2,
                    fontStyle: pw.FontStyle.italic,
                    color: PdfColors.grey700,
                    lineSpacing: 0.08,
                  ),
                ),
                pw.SizedBox(height: 4),
                if (arvore != null && arvore.areas.isNotEmpty)
                  _responsaveisNoPlanoPdf(arvore),
                pw.SizedBox(height: 6),
                if (arvore == null || arvore.areas.isEmpty)
                  pw.Text('Nenhuma etapa cadastrada.', style: _estiloCorpo),
              ],
            ),
          ),
          if (arvore != null && arvore.areas.isNotEmpty) ..._planoPdf(arvore),
          if (arvore != null && arvore.areas.isNotEmpty)
            _secaoDependenciasResumoPdf(arvore),
          pw.SizedBox(height: 10),
          pw.Text(
            'Documento gerado para impressão. Integrações SEI/PNCP (quando houver): '
            'SEI ${projeto.seiNumeroProcesso?.trim().isNotEmpty == true ? _pdfSafe(projeto.seiNumeroProcesso) : '-'} | '
            'PNCP ${projeto.pncpIdentificador?.trim().isNotEmpty == true ? _pdfSafe(projeto.pncpIdentificador) : '-'}',
            style: const pw.TextStyle(
                fontSize: 7.5, color: PdfColors.grey700, lineSpacing: 0.06),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _barraTituloSecao(String titulo) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.only(bottom: 3),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: PdfColors.teal600, width: 0.65),
          ),
        ),
        child: pw.Text(titulo, style: _estiloTituloSecao),
      );

  static pw.Widget _secaoIdentificacao(
    ProjectModel projeto, {
    String? nomePatrocinador,
    String? nomeGerente,
  }) {
    final lines = <pw.Widget?>[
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
      _linhaIdentificacaoSempre('Patrocinador', nomePatrocinador),
      _linhaIdentificacaoSempre('Gerente do projeto', nomeGerente),
    ].whereType<pw.Widget>().toList();
    if (lines.isEmpty) return pw.SizedBox();
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: pw.Inseparable(
        canSpan: false,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _barraTituloSecao('Identificação e prazos'),
            pw.SizedBox(height: 3),
            ...lines,
          ],
        ),
      ),
    );
  }

  static pw.Widget _secaoEscopoPdf(ProjectModel projeto) {
    final inc = projeto.escopoInclui?.trim();
    final exc = projeto.escopoExclui?.trim();
    final leg = projeto.escopo?.trim();
    final incTxt = inc ?? '';
    final excTxt = exc ?? '';
    final temInc = incTxt.isNotEmpty;
    final temExc = excTxt.isNotEmpty;
    if (!temInc && !temExc) {
      if (leg != null && leg.isNotEmpty) {
        return _secaoParagrafoRich('Escopo', leg);
      }
      return pw.SizedBox();
    }
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (temInc) _secaoParagrafoRich('Escopo: o que será incluído', incTxt),
        if (temExc) _secaoParagrafoRich('Escopo: o que não será incluído', excTxt),
      ],
    );
  }

  static pw.Widget _secaoSolicitacoesAltaGestaoPdf(ProjectModel projeto) {
    final list = projeto.tapSolicitacoesAltaGestao;
    if (list.isEmpty) return pw.SizedBox();
    final fmt = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
    final children = <pw.Widget>[
      _barraTituloSecao('Solicitações da Alta Gestão (devoluções do TAP)'),
      pw.SizedBox(height: 4),
    ];
    for (final m in list) {
      final cit = m.citacoesCodigoTap.isEmpty
          ? ''
          : ' Citado: ${_pdfSafe(m.citacoesCodigoTap.join(', '))}.';
      children.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 5),
          child: pw.Text(
            '- ${_pdfSafe(m.autorNome)} (${fmt.format(m.emUtc.toLocal())}): '
            '${_pdfSafe(m.texto)}$cit',
            style: _estiloCorpo,
          ),
        ),
      );
    }
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  static pw.Widget _secaoParagrafoRich(String tituloSecao, String? texto) {
    if (texto == null || texto.trim().isEmpty) return pw.SizedBox();
    final corpo = _pdfSafe(texto);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(text: '$tituloSecao\n', style: _estiloTituloSecao),
            pw.TextSpan(text: corpo, style: _estiloCorpo),
          ],
        ),
        textAlign: pw.TextAlign.left,
        overflow: pw.TextOverflow.span,
      ),
    );
  }

  static String _riscoStatusPdf(String canonico) {
    switch (canonico) {
      case 'em_tratamento':
        return 'risco em tratamento';
      case 'resolvido':
        return 'risco resolvido';
      default:
        return 'risco nao ocorreu';
    }
  }

  static pw.Widget _secaoRiscos(ProjectModel projeto) {
    if (projeto.riscosIniciais.isEmpty) return pw.SizedBox();
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(text: 'Riscos iniciais\n', style: _estiloTituloSecao),
            for (final r in projeto.riscosIniciais)
              pw.TextSpan(
                text: '- ${_pdfSafe(r.descricao)}'
                    ' (P${r.probabilidade ?? '?'} I${r.impacto ?? '?'} '
                    'score ${r.score}; ${_pdfSafe(_riscoStatusPdf(r.statusCanonico))})\n',
                style: _estiloCorpo,
              ),
          ],
        ),
        overflow: pw.TextOverflow.span,
      ),
    );
  }

  /// Código TAP + nome da entrega referenciada (ex.: 1.2 Nome).
  static String? _legendaEntregaPredecessora(
      ProjectTree arvore, String? depId) {
    if (depId == null || depId.isEmpty) return null;
    for (var ai = 0; ai < arvore.areas.length; ai++) {
      final at = arvore.areas[ai];
      for (var di = 0; di < at.demands.length; di++) {
        if (at.demands[di].demand.id == depId) {
          final cod = TapHierarquiaCodigo.entrega(ai + 1, di + 1);
          return '$cod ${_pdfSafe(at.demands[di].demand.nome)}';
        }
      }
    }
    return null;
  }

  static pw.Widget _responsaveisNoPlanoPdf(ProjectTree arvore) {
    final nomes = <String>{};
    for (final at in arvore.areas) {
      final n = at.area.responsavelNome?.trim();
      if (n != null && n.isNotEmpty) nomes.add(_pdfSafe(n));
      for (final dt in at.demands) {
        final nd = dt.demand.responsavelNome?.trim();
        if (nd != null && nd.isNotEmpty) nomes.add(_pdfSafe(nd));
        for (final tk in dt.tasks) {
          final nt = tk.responsavelNome?.trim();
          if (nt != null && nt.isNotEmpty) nomes.add(_pdfSafe(nt));
        }
      }
    }
    if (nomes.isEmpty) return pw.SizedBox();
    final sorted = nomes.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return pw.Text(
      'Responsáveis citados no plano: ${sorted.join('; ')}',
      style: const pw.TextStyle(
          fontSize: 8.5, color: PdfColors.grey900, lineSpacing: 0.08),
    );
  }

  static pw.Widget _secaoDependenciasResumoPdf(ProjectTree arvore) {
    final linhas = <String>[];
    for (var ai = 0; ai < arvore.areas.length; ai++) {
      final at = arvore.areas[ai];
      final ce = TapHierarquiaCodigo.etapa(ai + 1);
      final depEt =
          _legendaEntregaPredecessora(arvore, at.area.dependsOnDemandId);
      if (depEt != null) {
        linhas.add('Etapa $ce depende da entrega $depEt');
      }
      for (var di = 0; di < at.demands.length; di++) {
        final dt = at.demands[di];
        final cd = TapHierarquiaCodigo.entrega(ai + 1, di + 1);
        final depD =
            _legendaEntregaPredecessora(arvore, dt.demand.dependsOnDemandId);
        if (depD != null) {
          linhas.add('Entrega $cd depende da entrega $depD');
        }
        for (var ti = 0; ti < dt.tasks.length; ti++) {
          final tk = dt.tasks[ti];
          final ct = TapHierarquiaCodigo.tarefa(ai + 1, di + 1, ti + 1);
          final depT =
              _legendaEntregaPredecessora(arvore, tk.dependsOnDemandId);
          if (depT != null) {
            linhas.add('Tarefa $ct depende da entrega $depT');
          }
        }
      }
    }
    if (linhas.isEmpty) return pw.SizedBox();
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 4, bottom: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Pré-requisitos (ordem entre entregas)',
            style: _estiloTituloSecao,
          ),
          pw.SizedBox(height: 4),
          ...linhas.map(
            (l) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2),
              child: pw.Text('- $l', style: _estiloCorpoPeq),
            ),
          ),
        ],
      ),
    );
  }

  static List<pw.Widget> _planoPdf(ProjectTree arvore) {
    final out = <pw.Widget>[];
    for (var ai = 0; ai < arvore.areas.length; ai++) {
      final at = arvore.areas[ai];
      final ce = TapHierarquiaCodigo.etapa(ai + 1);
      final a = at.area;
      final depEtLeg = _legendaEntregaPredecessora(arvore, a.dependsOnDemandId);
      final linhaEtapa = <String>[
        'Período: ${_fmtPeriodo(a.dataInicio, a.dataFim)}',
        if (a.teamNome != null && a.teamNome!.trim().isNotEmpty)
          'Time: ${_pdfSafe(a.teamNome)}',
        if (a.responsavelNome != null && a.responsavelNome!.trim().isNotEmpty)
          'Resp.: ${_pdfSafe(a.responsavelNome)}',
      ].join(' | ');

      out.add(
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 6),
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey500, width: 0.55),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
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
                        fontSize: 7.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey800,
                      ),
                    ),
                    pw.TextSpan(
                      text: '$ce  ${_pdfSafe(a.nome)}'
                          '${a.incluidoAltaGestao ? ' [Incluido pela Alta Gestao]' : ''}',
                      style: pw.TextStyle(
                        fontSize: 10.2,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal900,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                linhaEtapa,
                style: const pw.TextStyle(fontSize: 8.5, lineSpacing: 0.06),
              ),
              if (depEtLeg != null)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 3),
                  child: pw.Text(
                    'Pre-requisito: concluir antes a entrega $depEtLeg',
                    style: pw.TextStyle(
                      fontSize: 7.8,
                      fontStyle: pw.FontStyle.italic,
                      color: PdfColors.grey800,
                      lineSpacing: 0.05,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      for (var di = 0; di < at.demands.length; di++) {
        final dt = at.demands[di];
        final cd = TapHierarquiaCodigo.entrega(ai + 1, di + 1);
        final d = dt.demand;
        final depDLeg =
            _legendaEntregaPredecessora(arvore, d.dependsOnDemandId);
        final linhaEnt = <String>[
          _fmtPeriodo(d.dataInicio, d.dataFim),
          if (d.responsavelNome != null && d.responsavelNome!.trim().isNotEmpty)
            'Resp.: ${_pdfSafe(d.responsavelNome)}',
        ].join(' | ');

        out.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 6, bottom: 4),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.only(bottom: 2),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                        bottom: pw.BorderSide(
                            color: PdfColors.grey400, width: 0.45)),
                  ),
                  child: pw.RichText(
                    text: pw.TextSpan(
                      children: [
                        pw.TextSpan(
                          text: 'Entrega ',
                          style: pw.TextStyle(
                            fontSize: 7.5,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.teal800,
                          ),
                        ),
                        pw.TextSpan(
                          text: '$cd  ${_pdfSafe(d.nome)}'
                              '${d.incluidoAltaGestao ? ' [Incluido pela Alta Gestao]' : ''}',
                          style: pw.TextStyle(
                              fontSize: 9.3, fontWeight: pw.FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 2, left: 1),
                  child: pw.Text(
                    linhaEnt,
                    style: const pw.TextStyle(fontSize: 8, lineSpacing: 0.05),
                  ),
                ),
                if (depDLeg != null)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 2, left: 1),
                    child: pw.Text(
                      'Pre-requisito: concluir antes a entrega $depDLeg',
                      style: pw.TextStyle(
                        fontSize: 7.6,
                        fontStyle: pw.FontStyle.italic,
                        color: PdfColors.grey800,
                        lineSpacing: 0.05,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
        for (var ti = 0; ti < dt.tasks.length; ti++) {
          final tk = dt.tasks[ti];
          final ct = TapHierarquiaCodigo.tarefa(ai + 1, di + 1, ti + 1);
          final depTLeg =
              _legendaEntregaPredecessora(arvore, tk.dependsOnDemandId);
          final linhaTar = <String>[
            _fmtPeriodo(tk.dataInicio, tk.dataFim),
            if (tk.responsavelNome != null &&
                tk.responsavelNome!.trim().isNotEmpty)
              'Resp.: ${_pdfSafe(tk.responsavelNome)}',
          ].join(' | ');

          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 18, bottom: 3),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    margin: const pw.EdgeInsets.only(top: 2.5, right: 5),
                    width: 4,
                    height: 4,
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.teal700,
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
                                  fontSize: 6.8,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.grey700,
                                ),
                              ),
                              pw.TextSpan(
                                text: '$ct  ${_pdfSafe(tk.titulo)}'
                                    '${tk.incluidoAltaGestao ? ' [Incluido pela Alta Gestao]' : ''}',
                                style: const pw.TextStyle(
                                    fontSize: 8.6, lineSpacing: 0.06),
                              ),
                            ],
                          ),
                        ),
                        pw.Text(
                          linhaTar,
                          style: const pw.TextStyle(
                            fontSize: 7.8,
                            color: PdfColors.grey800,
                            lineSpacing: 0.04,
                          ),
                        ),
                        if (depTLeg != null)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 2),
                            child: pw.Text(
                              'Pre-requisito: concluir antes a entrega $depTLeg',
                              style: pw.TextStyle(
                                fontSize: 7.2,
                                fontStyle: pw.FontStyle.italic,
                                color: PdfColors.grey800,
                                lineSpacing: 0.04,
                              ),
                            ),
                          ),
                        ..._checklistTarefaPdf(tk),
                        ..._w2hTarefaPdf(tk),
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

  /// Itens de checklist ativos (nao arquivados), ordenados; marca [X]/[ ] em ASCII para o PDF.
  static List<pw.Widget> _checklistTarefaPdf(TaskProjetoModel tk) {
    final itens = tk.checklistItems.where((c) => c.arquivadoAt == null).toList()
      ..sort((a, b) => a.ordem.compareTo(b.ordem));
    if (itens.isEmpty) return <pw.Widget>[];

    final out = <pw.Widget>[
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 3),
        child: pw.Text(
          'Checklist:',
          style: pw.TextStyle(
            fontSize: 7,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey700,
            lineSpacing: 0.04,
          ),
        ),
      ),
    ];
    for (final c in itens) {
      final marca = c.concluido ? '[X]' : '[ ]';
      out.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 5, top: 1),
          child: pw.Text(
            '$marca ${_pdfSafe(c.titulo)}',
            style: const pw.TextStyle(
              fontSize: 7.35,
              color: PdfColors.grey800,
              lineSpacing: 0.04,
            ),
          ),
        ),
      );
    }
    return out;
  }

  static List<pw.Widget> _w2hTarefaPdf(TaskProjetoModel tk) {
    final out = <pw.Widget>[];
    void add(String rotulo, String? v) {
      if (v == null || v.trim().isEmpty) return;
      out.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 1.5),
          child: pw.Text(
            '$rotulo: ${_pdfSafe(v.trim())}',
            style: const pw.TextStyle(
              fontSize: 7.2,
              color: PdfColors.grey800,
              lineSpacing: 0.04,
            ),
          ),
        ),
      );
    }

    add('Por quê', tk.porQue);
    add('Onde', tk.onde);
    add('Como', tk.como);
    add(
      'Quanto',
      tk.quanto != null
          ? NumberFormat.currency(
              locale: 'pt_BR',
              symbol: r'R$',
              decimalDigits: 2,
            ).format(tk.quanto)
          : null,
    );
    return out;
  }

  static pw.Widget? _linhaOpt(String rotulo, String? valor) {
    if (valor == null || valor.trim().isEmpty) return null;
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2.5),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$rotulo: ',
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey900,
              ),
            ),
            pw.TextSpan(text: _pdfSafe(valor), style: _estiloCorpo),
          ],
        ),
      ),
    );
  }

  /// Sempre exibida no TAP (usa "—" se vazio).
  static pw.Widget _linhaIdentificacaoSempre(String rotulo, String? valor) {
    final v = (valor == null || valor.trim().isEmpty)
        ? '—'
        : _pdfSafe(valor.trim());
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2.5),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$rotulo: ',
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey900,
              ),
            ),
            pw.TextSpan(text: v, style: _estiloCorpo),
          ],
        ),
      ),
    );
  }
}
