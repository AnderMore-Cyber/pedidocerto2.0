import 'liminar_models.dart';

/// Monta as 6 etapas do fluxo para a aba "Fluxo e prazos".
List<EtapaFluxoLiminar> etapasFluxoDe(Liminar l) {
  String sit(bool ok, bool emAnd, bool atras) {
    if (ok) return 'concluida';
    if (atras) return 'atrasada';
    if (emAnd) return 'em_andamento';
    return 'pendente';
  }

  final r1 = l.dataRecebimento;
  final r2 = l.dataRecebimentoAssessor;
  final docOk =
      l.documentoElaborado != null && l.documentoElaborado!.isNotEmpty;
  final enc = l.dataEncaminhamentoSetor;
  final ret = l.dataRetornoSetor;
  final cumpr = l.dataProtocoloCumprimento;

  final atrasGeral = l.status == StatusLiminar.atrasada && cumpr == null;

  return [
    EtapaFluxoLiminar(
      ordem: 1,
      titulo: 'Recebimento',
      subtitulo: '${r1.day}/${r1.month}/${r1.year} · ${l.meioRecebimento}',
      dataRealizada: r1,
      situacao: sit(true, false, false),
    ),
    EtapaFluxoLiminar(
      ordem: 2,
      titulo: 'Recebimento assessor',
      subtitulo: r2 != null
          ? '${r2.day}/${r2.month}/${r2.year} · ${l.assessorJuridicoNome}'
          : l.assessorJuridicoNome,
      dataRealizada: r2,
      situacao: sit(r2 != null, false, atrasGeral && r2 == null),
    ),
    EtapaFluxoLiminar(
      ordem: 3,
      titulo: 'Documento elaborado',
      subtitulo: docOk
          ? l.documentoElaborado!
          : 'Pendente · ${l.tecnicoResponsavelNome ?? '—'}',
      dataRealizada: docOk
          ? l.dataEncaminhamentoSetor?.subtract(const Duration(days: 1))
          : null,
      situacao: sit(docOk, !docOk && enc != null, atrasGeral && !docOk),
    ),
    EtapaFluxoLiminar(
      ordem: 4,
      titulo: 'Encaminhamento ao setor',
      subtitulo: enc != null
          ? '${enc.day}/${enc.month}/${enc.year} · ${l.setorCompetente ?? '—'} · prazo ${l.prazoDadoSetorDias ?? '—'} d'
          : l.setorCompetente ?? '—',
      dataPrevista: enc,
      dataRealizada: enc,
      situacao: sit(enc != null, enc == null && docOk,
          atrasGeral && enc == null && docOk),
    ),
    EtapaFluxoLiminar(
      ordem: 5,
      titulo: 'Retorno do setor',
      subtitulo: ret != null
          ? 'Retorno ${ret.day}/${ret.month}/${ret.year}'
          : 'Aguardando',
      dataRealizada: ret,
      situacao: sit(ret != null, enc != null && ret == null, false),
    ),
    EtapaFluxoLiminar(
      ordem: 6,
      titulo: 'Cumprimento',
      subtitulo:
          cumpr != null ? 'Protocolo ${l.numeroProtocolo ?? '—'}' : 'Pendente',
      dataRealizada: cumpr,
      situacao: sit(cumpr != null, false, atrasGeral && cumpr == null),
    ),
  ];
}
