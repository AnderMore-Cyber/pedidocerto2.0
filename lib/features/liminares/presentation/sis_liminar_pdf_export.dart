import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_fluxo_pasta.dart';
import '../domain/liminar_historico_visual.dart';
import '../domain/liminar_models.dart';
import '../domain/sis_liminar_visibilidade.dart';

/// Cores institucionais (PDF não usa o tema Flutter).
const PdfColor _pdfAzulCabecalho = PdfColor.fromInt(0xFF0D47A1);
const PdfColor _pdfCinzaBorda = PdfColor.fromInt(0xFFB0BEC5);
const PdfColor _pdfCinzaFundo = PdfColor.fromInt(0xFFF5F7FA);
const PdfColor _pdfCinzaTexto = PdfColor.fromInt(0xFF546E7A);

/// Títulos sem setas Unicode (→); separador `|` e palavra "para" evitam glifos ausentes em alguns viewers.
String _tituloHistoricoPdf(HistoricoAlteracaoLiminar h) {
  final c = h.campo;
  if (c == 'cadastro.troca_vara_comarca') return 'Troca de comarca e vara';
  if (c == 'cadastro.inclusao_item') return 'Inclusão de item ao pedido';
  if (c.startsWith('tramite.pasta.')) {
    final m = RegExp(r'tramite\.pasta\.(\d+)\.(.+)').firstMatch(c);
    final n = m?.group(1) ?? '?';
    final ac = m?.group(2) ?? '';
    if (ac == 'notificar_assessor') {
      return 'Trâmite | Pasta $n | envio ao assessor';
    }
    if (ac == 'assessor_para_setor') {
      return 'Trâmite | Pasta $n | assessor para setor';
    }
    if (ac == 'setor_para_assessor') {
      return 'Trâmite | Pasta $n | setor para assessor';
    }
    if (ac == 'setor_inicio_sem_envio_assessor') {
      return 'Trâmite | Pasta $n | setor iniciou sem envio do assessor';
    }
    return 'Trâmite | Pasta $n';
  }
  if (c == 'cadastro') return 'Cadastro inicial';
  if (c == 'cadastro.edicao') return 'Edição de cadastro';
  if (c == 'cumprimento') return 'Cumprimento protocolado';
  if (c.startsWith('cumprimento.pasta.')) {
    final m = RegExp(r'cumprimento\.pasta\.(\d+)').firstMatch(c);
    final n = m?.group(1) ?? '?';
    return 'Cumprimento | pasta $n';
  }
  if (c == 'chat.interno') return 'Chat interno da pasta';
  if (c.startsWith('fluxo.envio_assessor')) return 'Envio ao assessor jurídico';
  if (c.startsWith('fluxo.comunicacao_pasta_')) return 'Comunicação na pasta';
  if (c == 'atendimento.transferir_pasta') {
    return 'Item solicitado · transferência de competência entre pastas';
  }
  final emCump = RegExp(r'^fluxo\.pasta\.(\d+)\.em_cumprimento$').firstMatch(c);
  if (emCump != null) {
    return 'Trâmite | Pasta ${emCump.group(1)} | em cumprimento';
  }
  if (c.startsWith('fluxo')) return 'Fluxo';
  return c;
}

String _protocolosAdministrativosPorPastaPdf(Liminar l) {
  final partes = <String>[];
  for (final t in l.fluxoPastas) {
    final p = t.processoSesProPasta?.trim();
    if (p != null && p.isNotEmpty) {
      partes.add('Pasta ${t.pasta.numero}: $p');
    }
  }
  if (partes.isEmpty) {
    return 'Nenhum protocolo administrativo (SES-PRO) registrado nas pastas — use o trâmite de cada pasta.';
  }
  return partes.join(' · ');
}

String _sufixoMatriculaPdf(String? m) {
  final t = m?.trim();
  if (t == null || t.isEmpty) return '';
  return ' | Mat.: $t';
}

PdfColor _corBarraLateralHistoricoPdf(HistoricoAlteracaoLiminar h) {
  final c = h.campo;
  if (c.startsWith('tramite.pasta.')) {
    final n = numeroPastaEmCampoHistorico(c);
    return PdfColor.fromInt(corPrimariaHistoricoPorPastaNumero(n));
  }
  if (c == 'atendimento.transferir_pasta') {
    final d = liminarHistoricoBlocoVisualDe(h).pastaDestinoTransferencia;
    return PdfColor.fromInt(corPrimariaHistoricoPorPastaNumero(d));
  }
  if (RegExp(r'^fluxo\.pasta\.(\d+)\.em_cumprimento$').hasMatch(c)) {
    final m = RegExp(r'^fluxo\.pasta\.(\d+)\.em_cumprimento$').firstMatch(c);
    final n = int.tryParse(m?.group(1) ?? '');
    return PdfColor.fromInt(corPrimariaHistoricoPorPastaNumero(n));
  }
  if (c.startsWith('cumprimento.pasta.')) {
    final n = numeroPastaEmCampoHistorico(c);
    return PdfColor.fromInt(corPrimariaHistoricoPorPastaNumero(n));
  }
  return _pdfAzulCabecalho;
}

/// Gera PDF com dados da liminar, itens, trâmites por pasta e histórico.
///
/// [emitidoPorNome] / [emitidoPorMatricula]: quem acionou a geracao deste PDF (acima da data/hora).
Future<Uint8List> gerarPdfLiminarResumo(
  Liminar l, {
  String? emitidoPorNome,
  String? emitidoPorMatricula,
  List<LiminarSetor> setoresTitulosPastas = const [],
}) async {
  final fontBase = await PdfGoogleFonts.notoSansRegular();
  final fontBold = await PdfGoogleFonts.notoSansBold();
  final temaPdf = pw.ThemeData.withFont(
    base: fontBase,
    bold: fontBold,
    italic: fontBase,
    boldItalic: fontBold,
  );

  final df = DateFormat('dd/MM/yyyy', 'pt_BR');
  final dtf = DateFormat('dd/MM/yyyy HH:mm:ss', 'pt_BR');
  final moeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$ ');
  final agoraGeracao = DateTime.now();

  final nomeEmissao = emitidoPorNome?.trim();
  final matEmissao = emitidoPorMatricula?.trim();

  pw.TextStyle tTituloSec([double size = 11]) => pw.TextStyle(
        fontSize: size,
        fontWeight: pw.FontWeight.bold,
        color: _pdfAzulCabecalho,
      );

  pw.Widget faixaCabecalhoDocumento() {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: const pw.BoxDecoration(
        color: _pdfAzulCabecalho,
        borderRadius: pw.BorderRadius.vertical(bottom: pw.Radius.circular(6)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'SisLiminar',
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Resumo para impressão',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.white),
          ),
        ],
      ),
    );
  }

  pw.Widget cartaoEmitenteEData() {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 12, bottom: 8),
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _pdfCinzaFundo,
        border: pw.Border.all(color: _pdfCinzaBorda, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (nomeEmissao != null && nomeEmissao.isNotEmpty) ...[
            pw.Text(
              'Emitido por: $nomeEmissao${_sufixoMatriculaPdf(matEmissao)}',
              style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey900),
            ),
          ] else ...[
            pw.Text(
              'Emitido por: (não identificado no sistema)',
              style: const pw.TextStyle(fontSize: 9, color: _pdfCinzaTexto),
            ),
          ],
          pw.SizedBox(height: 6),
          pw.Text(
            'Data e hora de geração: ${dtf.format(agoraGeracao)}',
            style: const pw.TextStyle(fontSize: 9, color: _pdfCinzaTexto),
          ),
        ],
      ),
    );
  }

  pw.Widget bloco(String titulo, List<pw.Widget> linhas) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: 14),
        pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 4),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.blue200, width: 1.2)),
          ),
          child: pw.Text(titulo, style: tTituloSec(12)),
        ),
        pw.SizedBox(height: 8),
        ...linhas,
      ],
    );
  }

  pw.Widget linha(String k, String v) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 155,
            child: pw.Text('$k:',
                style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _pdfCinzaTexto)),
          ),
          pw.Expanded(
              child: pw.Text(v,
                  style: const pw.TextStyle(
                      fontSize: 9.5, color: PdfColors.black))),
        ],
      ),
    );
  }

  final hist = List<HistoricoAlteracaoLiminar>.from(l.historico)
    ..sort((a, b) => b.quando.compareTo(a.quando));

  final doc = pw.Document(theme: temaPdf);
  doc.addPage(
    pw.MultiPage(
      theme: temaPdf,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 28, 36, 36),
      footer: (ctx) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(top: 8),
        child: pw.Text(
          'Pag. ${ctx.pageNumber} / ${ctx.pagesCount} | SisLiminar',
          style: const pw.TextStyle(fontSize: 7.5, color: _pdfCinzaTexto),
        ),
      ),
      build: (context) {
        return [
          faixaCabecalhoDocumento(),
          cartaoEmitenteEData(),
          bloco('Identificação', [
            if (l.processoSigadoc.trim().isNotEmpty)
              linha(
                'Protocolo administrativo (legado no cadastro)',
                l.processoSigadoc.trim(),
              ),
            linha(
              'Protocolos administrativos (por pasta)',
              _protocolosAdministrativosPorPastaPdf(l),
            ),
            linha(
                'Processo judicial (CNJ)',
                l.processoJudicial.trim().isEmpty
                    ? '-'
                    : l.processoJudicial.trim()),
            if (l.numeroOficio != null && l.numeroOficio!.trim().isNotEmpty)
              linha('Número do ofício', l.numeroOficio!.trim()),
            linha('Paciente', l.nomePacientesParaListagens),
            if (l.cpfCns != null && l.cpfCns!.trim().isNotEmpty)
              linha('CPF/CNS', l.cpfCns!.trim()),
            linha('Comarca', l.comarca.trim()),
            linha('Vara', l.vara.trim()),
            linha('Prioridade', l.prioridade.labelPt),
            if (l.protocoloRegistro != null &&
                l.protocoloRegistro!.trim().isNotEmpty)
              linha('Protocolo de registro', l.protocoloRegistro!.trim()),
            linha('Data/hora recebimento', dtf.format(l.dataRecebimento)),
            if (l.prazoFinal != null)
              linha('Prazo final', df.format(l.prazoFinal!)),
            linha('Valor da causa', moeda.format(l.valorCausa ?? 0)),
          ]),
          bloco('Itens de atendimento solicitados', [
            if (l.atendimentoItens.isEmpty)
              pw.Text('Nenhum item.', style: const pw.TextStyle(fontSize: 9))
            else
              pw.Table(
                border: pw.TableBorder.all(color: _pdfCinzaBorda, width: 0.5),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.blue50),
                    children: [
                      _cellPdf('Categoria', true),
                      _cellPdf('Descrição', true),
                    ],
                  ),
                  for (final i in l.atendimentoItens)
                    pw.TableRow(
                      children: [
                        _cellPdf(categoriaExibicaoLiminarItem(i), false),
                        _cellPdf(detalheDescricaoLiminarItem(i), false),
                      ],
                    ),
                ],
              ),
          ]),
          bloco('Trâmites e fluxo por pasta', [
            if (l.fluxoPastas.isEmpty)
              pw.Text('Sem pastas citadas nesta liminar.',
                  style: const pw.TextStyle(fontSize: 9))
            else
              ...l.fluxoPastas.map((t) => _blocoTrilhaPdf(t, dtf, setoresTitulosPastas)),
          ]),
          bloco('Histórico de eventos (mais recente primeiro)', [
            if (hist.isEmpty)
              pw.Text('Sem registros de histórico.',
                  style: const pw.TextStyle(fontSize: 9))
            else
              ...hist.take(80).map((h) => _blocoHistoricoPdf(h, dtf)),
            if (hist.length > 80)
              pw.Text(
                '... e mais ${hist.length - 80} evento(s). Consulte o sistema para a lista completa.',
                style:
                    const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
              ),
          ]),
        ];
      },
    ),
  );

  return doc.save();
}

pw.Widget _cellPdf(String t, bool header) {
  return pw.Container(
    color: header ? PdfColors.blue50 : null,
    padding: const pw.EdgeInsets.all(6),
    child: pw.Text(
      t,
      style: pw.TextStyle(
        fontSize: header ? 9 : 8,
        fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    ),
  );
}

pw.Widget _blocoTrilhaPdf(
  LiminarTrilhaPasta t,
  DateFormat dtf,
  List<LiminarSetor> setores,
) {
  final p = t.pasta;
  final tituloLinha =
      'Pasta ${p.numero} - ${p.tituloParaExibicao(setores)}';
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 10),
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(
      color: _pdfCinzaFundo,
      border: pw.Border.all(color: _pdfCinzaBorda, width: 0.6),
      borderRadius: pw.BorderRadius.circular(4),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          tituloLinha,
          style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: _pdfAzulCabecalho),
        ),
        pw.SizedBox(height: 6),
        if (t.processoSesProPasta != null &&
            t.processoSesProPasta!.trim().isNotEmpty)
          pw.Text(
            'Protocolo administrativo (SES-PRO desta pasta): ${t.processoSesProPasta!.trim()}',
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _pdfCinzaTexto,
            ),
          ),
        if (t.processoSesProPasta != null &&
            t.processoSesProPasta!.trim().isNotEmpty)
          pw.SizedBox(height: 4),
        pw.Text('Situação cumprimento: ${t.situacaoCumprimento.labelPt}',
            style: const pw.TextStyle(fontSize: 8)),
        if (t.tramiteProcessoRef != null &&
            t.tramiteProcessoRef!.trim().isNotEmpty)
          pw.Text('Último processo (ref.): ${t.tramiteProcessoRef}',
              style: const pw.TextStyle(fontSize: 8)),
        if (t.tramiteSituacaoProcesso != null &&
            t.tramiteSituacaoProcesso!.trim().isNotEmpty)
          pw.Text('Situação do processo: ${t.tramiteSituacaoProcesso}',
              style: const pw.TextStyle(fontSize: 8)),
        if (t.tramiteObservacaoAssessor != null &&
            t.tramiteObservacaoAssessor!.trim().isNotEmpty)
          pw.Text('Obs. assessor: ${t.tramiteObservacaoAssessor}',
              style: const pw.TextStyle(fontSize: 8)),
        if (t.tramiteObservacaoSetor != null &&
            t.tramiteObservacaoSetor!.trim().isNotEmpty)
          pw.Text('Obs. setor: ${t.tramiteObservacaoSetor}',
              style: const pw.TextStyle(fontSize: 8)),
        if (t.tramiteUltimoEnvioAoSetorEm != null)
          pw.Text(
            'Último envio ao setor: ${dtf.format(t.tramiteUltimoEnvioAoSetorEm!.toLocal())}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        if (t.tramiteUltimoRetornoAoAssessorEm != null)
          pw.Text(
            'Último retorno ao assessor: ${dtf.format(t.tramiteUltimoRetornoAoAssessorEm!.toLocal())}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        if (t.comunicacaoLog.isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Text('Comunicações (${t.comunicacaoLog.length}):',
              style: const pw.TextStyle(fontSize: 8)),
          for (final c in t.comunicacaoLog.take(12))
            pw.Text(
              '- ${dtf.format(c.quando.toLocal())} | ${c.papel} | ${c.usuarioNome}: ${c.texto}',
              style: const pw.TextStyle(fontSize: 7),
            ),
        ],
      ],
    ),
  );
}

pw.Widget _blocoHistoricoPdf(HistoricoAlteracaoLiminar h, DateFormat dtf) {
  final tit = _tituloHistoricoPdf(h);
  final vis = liminarHistoricoBlocoVisualDe(h);
  final corBarra = _corBarraLateralHistoricoPdf(h);
  final detalhesFiltrados = h.campo == 'atendimento.transferir_pasta'
      ? h.detalhes
          .where((d) => !historicoDetalheEhPastaOrigemOuDestinoTransferencia(d))
          .toList()
      : h.detalhes;
  final det =
      detalhesFiltrados.map((d) => '${d.rotulo}: ${d.valor}').join(' | ');

  final faixaTransf = (vis.exibirFaixaTransferencia &&
          vis.pastaOrigemTransferencia != null &&
          vis.pastaDestinoTransferencia != null)
      ? pw.Padding(
          padding: const pw.EdgeInsets.only(top: 6, bottom: 4),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.blue50,
                    borderRadius: pw.BorderRadius.circular(4),
                    border: pw.Border.all(color: _pdfCinzaBorda, width: 0.4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Origem (envia)',
                        style: pw.TextStyle(
                          fontSize: 7,
                          fontWeight: pw.FontWeight.bold,
                          color: _pdfCinzaTexto,
                        ),
                      ),
                      pw.Text(
                        '${siglaMarcaDaguaPorNumeroPasta(vis.pastaOrigemTransferencia)} · P${vis.pastaOrigemTransferencia}',
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(5, 10, 5, 0),
                child: pw.Text(
                  '>',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: _pdfAzulCabecalho,
                  ),
                ),
              ),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    color: const PdfColor.fromInt(0xFFE8F5E9),
                    borderRadius: pw.BorderRadius.circular(4),
                    border: pw.Border.all(
                        color: const PdfColor.fromInt(0xFF81C784), width: 0.5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Destino (recebe)',
                        style: pw.TextStyle(
                          fontSize: 7,
                          fontWeight: pw.FontWeight.bold,
                          color: _pdfAzulCabecalho,
                        ),
                      ),
                      pw.Text(
                        '${siglaMarcaDaguaPorNumeroPasta(vis.pastaDestinoTransferencia)} · P${vis.pastaDestinoTransferencia}',
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        )
      : null;

  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 8),
    decoration: pw.BoxDecoration(
      border: pw.Border(
        left: pw.BorderSide(color: corBarra, width: 3),
      ),
      color: PdfColors.white,
      boxShadow: const [
        pw.BoxShadow(
          color: PdfColors.grey300,
          offset: PdfPoint(0, 1),
          blurRadius: 2,
        ),
      ],
    ),
    child: pw.Stack(
      children: [
        pw.Positioned(
          right: 6,
          bottom: 8,
          child: pw.Opacity(
            opacity: 0.1,
            child: pw.Text(
              vis.textoMarcaDagua,
              style: pw.TextStyle(
                fontSize: 26,
                fontWeight: pw.FontWeight.bold,
                color: corBarra,
              ),
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(10),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Responsável: ${h.usuario}${_sufixoMatriculaPdf(h.usuarioMatricula)}',
                style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey900),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Data e hora do evento: ${dtf.format(h.quando.toLocal())}',
                style: const pw.TextStyle(fontSize: 8.5, color: _pdfCinzaTexto),
              ),
              pw.SizedBox(height: 4),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (vis.exibirCheckCumprimento)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(right: 5, top: 0),
                      child: pw.Text(
                        String.fromCharCode(0x2713),
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: const PdfColor.fromInt(0xFF2E7D32),
                        ),
                      ),
                    ),
                  pw.Expanded(
                    child: pw.Text(
                      'Evento: $tit',
                      style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: corBarra),
                    ),
                  ),
                ],
              ),
              if (faixaTransf != null) faixaTransf,
              if (h.valorNovo.trim().isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(h.valorNovo,
                    style: const pw.TextStyle(fontSize: 8.5, height: 1.25)),
              ],
              if (det.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(det,
                    style: const pw.TextStyle(
                        fontSize: 7.5, color: PdfColors.grey800, height: 1.3)),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}
