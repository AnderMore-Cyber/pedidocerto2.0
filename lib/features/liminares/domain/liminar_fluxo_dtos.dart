import 'liminar_marcador_fluxo.dart';
import 'liminar_models.dart';

/// Assessor elabora documento e encaminha ao setor competente com prazo.
class AssessorEncaminharSetorDto {
  const AssessorEncaminharSetorDto({
    required this.liminarId,
    required this.documentoElaborado,
    required this.prazoDadoSetorDias,
    required this.usuarioNome,
  });

  final String liminarId;
  final String documentoElaborado;
  final int prazoDadoSetorDias;
  final String usuarioNome;
}

/// Setor atualiza marcador unificado, situação geral e opcionalmente protocolo de cumprimento.
class SetorAtualizacaoFluxoDto {
  const SetorAtualizacaoFluxoDto({
    required this.liminarId,
    required this.usuarioNome,
    required this.marcador,
    required this.situacaoGeral,
    this.classificacaoSituacaoComplemento,
    this.numeroProtocolo,
    this.dataProtocoloCumprimento,
  });

  final String liminarId;
  final String usuarioNome;
  final MarcadorUnificadoFluxo marcador;
  final SituacaoGeralLiminar situacaoGeral;
  final String? classificacaoSituacaoComplemento;
  final String? numeroProtocolo;
  final DateTime? dataProtocoloCumprimento;
}
