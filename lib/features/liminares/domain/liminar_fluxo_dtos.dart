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

/// Setor atualiza marcador unificado, cumprimento **por pasta** (e agrega [situacao_geral]) e opcionalmente protocolo.
class SetorAtualizacaoFluxoDto {
  const SetorAtualizacaoFluxoDto({
    required this.liminarId,
    required this.usuarioNome,
    required this.marcador,
    required this.situacaoCumprimentoPorPasta,
    this.situacaoGeralQuandoSemPastas,
    this.classificacaoSituacaoComplemento,
    this.numeroProtocolo,
    this.dataProtocoloCumprimento,
  });

  final String liminarId;
  final String usuarioNome;
  final MarcadorUnificadoFluxo marcador;

  /// Número da pasta (1–5) → situação informada pelo setor competente daquela competência.
  final Map<int, SituacaoGeralLiminar> situacaoCumprimentoPorPasta;

  /// Quando a liminar não tem trilhas em [fluxo_pastas_json], aplica só em `situacao_geral`.
  final SituacaoGeralLiminar? situacaoGeralQuandoSemPastas;

  final String? classificacaoSituacaoComplemento;
  final String? numeroProtocolo;
  final DateTime? dataProtocoloCumprimento;
}
