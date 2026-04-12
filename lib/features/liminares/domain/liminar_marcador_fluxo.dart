import 'liminar_models.dart';

/// Marcador único na UI do setor: mapeia para [ClassificacaoStatusProcesso] e/ou [ClassificacaoSituacaoTipo].
enum MarcadorUnificadoFluxo {
  aguardandoDecisao('AGUARDANDO DECISÃO', MarcadorAlvo.status),
  aguardandoInformacoes('AGUARDANDO INFORMAÇÕES', MarcadorAlvo.status),
  analisado('ANALISADO', MarcadorAlvo.status),
  arquivado('ARQUIVADO', MarcadorAlvo.status),
  atendimentoInicialPrestado('ATENDIMENTO INICIAL PRESTADO', MarcadorAlvo.status),
  bloqueio('BLOQUEIO', MarcadorAlvo.status),
  sobrestado('SOBRESTADO', MarcadorAlvo.status),
  convenio('CONVÊNIO', MarcadorAlvo.situacao),
  depositoJudicial('DEPÓSITO JUDICIAL', MarcadorAlvo.situacao),
  desistencia('DESISTÊNCIA', MarcadorAlvo.situacao),
  obito('ÓBITO', MarcadorAlvo.situacao),
  privado('PRIVADO', MarcadorAlvo.situacao),
  sus('SUS', MarcadorAlvo.situacao);

  const MarcadorUnificadoFluxo(this.labelPt, this.alvo);
  final String labelPt;
  final MarcadorAlvo alvo;
}

enum MarcadorAlvo { status, situacao }

/// Aplica [MarcadorUnificadoFluxo] nos campos de classificação da liminar (memória).
void aplicarMarcadorUnificadoEmLiminar(
  Liminar l,
  MarcadorUnificadoFluxo marcador,
) {
  final p = classificacaoAposMarcador(l, marcador);
  l.classificacaoStatus = p.$1;
  l.classificacaoSituacao = p.$2;
}

/// Valores a persistir mantendo o outro eixo quando só um marcador muda.
(ClassificacaoStatusProcesso?, ClassificacaoSituacaoTipo?) classificacaoAposMarcador(
  Liminar l,
  MarcadorUnificadoFluxo marcador,
) {
  switch (marcador.alvo) {
    case MarcadorAlvo.status:
      return (_statusDe(marcador), l.classificacaoSituacao);
    case MarcadorAlvo.situacao:
      return (l.classificacaoStatus, _situacaoDe(marcador));
  }
}

ClassificacaoStatusProcesso _statusDe(MarcadorUnificadoFluxo m) {
  return switch (m) {
    MarcadorUnificadoFluxo.aguardandoDecisao =>
      ClassificacaoStatusProcesso.aguardandoDecisao,
    MarcadorUnificadoFluxo.aguardandoInformacoes =>
      ClassificacaoStatusProcesso.aguardandoInformacoes,
    MarcadorUnificadoFluxo.analisado => ClassificacaoStatusProcesso.analisado,
    MarcadorUnificadoFluxo.arquivado => ClassificacaoStatusProcesso.arquivado,
    MarcadorUnificadoFluxo.atendimentoInicialPrestado =>
      ClassificacaoStatusProcesso.atendimentoInicialPrestado,
    MarcadorUnificadoFluxo.bloqueio => ClassificacaoStatusProcesso.bloqueio,
    MarcadorUnificadoFluxo.sobrestado => ClassificacaoStatusProcesso.sobrestado,
    _ => ClassificacaoStatusProcesso.atendimentoInicialPrestado,
  };
}

ClassificacaoSituacaoTipo _situacaoDe(MarcadorUnificadoFluxo m) {
  return switch (m) {
    MarcadorUnificadoFluxo.convenio => ClassificacaoSituacaoTipo.convenio,
    MarcadorUnificadoFluxo.depositoJudicial =>
      ClassificacaoSituacaoTipo.depositoJudicial,
    MarcadorUnificadoFluxo.desistencia =>
      ClassificacaoSituacaoTipo.desistencia,
    MarcadorUnificadoFluxo.obito => ClassificacaoSituacaoTipo.obito,
    MarcadorUnificadoFluxo.privado => ClassificacaoSituacaoTipo.privado,
    MarcadorUnificadoFluxo.sus => ClassificacaoSituacaoTipo.sus,
    _ => ClassificacaoSituacaoTipo.sus,
  };
}
