import 'liminar_models.dart';
import 'liminar_rules.dart';

/// Monta as etapas do fluxo (linha do tempo estratégica) a partir dos campos da liminar.
List<EtapaFluxoLiminar> etapasFluxoDe(Liminar l, [DateTime? agoraRef]) {
  final agora = agoraRef ?? DateTime.now();

  String sit(bool ok, bool emAnd, bool atras) {
    if (ok) return 'concluida';
    if (atras) return 'atrasada';
    if (emAnd) return 'em_andamento';
    return 'pendente';
  }

  final r1 = l.dataRecebimento;
  final env = l.enviadaAssessorEm;
  final r2 = l.dataRecebimentoAssessor;
  final docOk =
      l.documentoElaborado != null && l.documentoElaborado!.isNotEmpty;
  final enc = l.dataEncaminhamentoSetor;
  final setorAbriu = l.setorRecebeuEncaminhamentoEm;
  final ret = l.dataRetornoSetor;
  final cumpr = l.dataProtocoloCumprimento;

  final atrasGeral =
      calcularStatusAutomatico(l, agora) == StatusLiminar.atrasada &&
          cumpr == null;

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
      titulo: 'Envio ao assessor jurídico',
      subtitulo: env != null
          ? 'Enviado em ${env.day}/${env.month}/${env.year} ${env.hour.toString().padLeft(2, '0')}:${env.minute.toString().padLeft(2, '0')}'
          : 'Aguardando envio (use Salvar e enviar no cadastro)',
      dataRealizada: env,
      situacao: sit(env != null, false, atrasGeral && env == null && r2 == null),
    ),
    EtapaFluxoLiminar(
      ordem: 3,
      titulo: 'Recebimento pelo assessor',
      subtitulo: r2 != null
          ? '${r2.day}/${r2.month}/${r2.year} ${r2.hour.toString().padLeft(2, '0')}:${r2.minute.toString().padLeft(2, '0')} · ${l.assessorJuridicoNome}'
          : l.assessorJuridicoNome,
      dataRealizada: r2,
      situacao: sit(
        r2 != null,
        env != null && r2 == null,
        atrasGeral && env != null && r2 == null,
      ),
    ),
    EtapaFluxoLiminar(
      ordem: 4,
      titulo: 'Documento elaborado',
      subtitulo: docOk
          ? l.documentoElaborado!
          : 'Pendente · ${l.tecnicoResponsavelNome ?? '—'}',
      dataRealizada: docOk ? enc : null,
      situacao: sit(docOk, r2 != null && !docOk, atrasGeral && r2 != null && !docOk),
    ),
    EtapaFluxoLiminar(
      ordem: 5,
      titulo: 'Encaminhamento ao setor',
      subtitulo: enc != null
          ? '${enc.day}/${enc.month}/${enc.year} · ${l.setorCompetente ?? '—'} · prazo ${l.prazoDadoSetorDias ?? '—'} d'
          : l.setorCompetente ?? '—',
      dataRealizada: enc,
      situacao: sit(
        enc != null,
        docOk && enc == null,
        atrasGeral && docOk && enc == null,
      ),
    ),
    EtapaFluxoLiminar(
      ordem: 6,
      titulo: 'Recebimento pelo setor',
      subtitulo: setorAbriu != null
          ? 'Aberto em ${setorAbriu.day}/${setorAbriu.month}/${setorAbriu.year} ${setorAbriu.hour.toString().padLeft(2, '0')}:${setorAbriu.minute.toString().padLeft(2, '0')}'
          : (enc != null ? 'Aguardando abertura pelo setor competente' : '—'),
      dataRealizada: setorAbriu,
      situacao: sit(
        setorAbriu != null,
        enc != null && setorAbriu == null,
        false,
      ),
    ),
    EtapaFluxoLiminar(
      ordem: 7,
      titulo: 'Retorno / manifestação do setor',
      subtitulo: ret != null
          ? 'Retorno ${ret.day}/${ret.month}/${ret.year}'
          : 'Aguardando',
      dataRealizada: ret,
      situacao: sit(ret != null, setorAbriu != null && ret == null, false),
    ),
    EtapaFluxoLiminar(
      ordem: 8,
      titulo: 'Cumprimento',
      subtitulo:
          cumpr != null ? 'Protocolo ${l.numeroProtocolo ?? '—'}' : 'Pendente',
      dataRealizada: cumpr,
      situacao: sit(cumpr != null, false, atrasGeral && cumpr == null),
    ),
  ];
}
