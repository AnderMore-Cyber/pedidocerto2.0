import 'liminar_chat_interno.dart';
import 'liminar_fluxo_pasta.dart';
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

/// Registra um passo do fluxo operacional (estoque SAF, vaga SUS, rede privada, SPA, desfecho etc.).
class RegistroAcaoOperacionalTrilhaDto {
  const RegistroAcaoOperacionalTrilhaDto({
    required this.liminarId,
    required this.pastaNumero,
    required this.usuarioNome,
    required this.acao,
    this.textoManifestacaoCumprimentoParcial,
  });

  final String liminarId;
  final int pastaNumero;
  final String usuarioNome;
  final AcaoOperacionalTrilhaPasta acao;
  final String? textoManifestacaoCumprimentoParcial;
}

/// Nova mensagem no chat interno da liminar (persistida em `chat_interno_json`).
class EnviarMensagemChatInternoLiminarDto {
  const EnviarMensagemChatInternoLiminarDto({
    required this.liminarId,
    required this.texto,
    required this.usuarioNome,
    required this.usuarioMatricula,
    required this.pastaNumero,
    required this.papel,
  });

  final String liminarId;
  final String texto;
  final String usuarioNome;
  final String usuarioMatricula;
  final int pastaNumero;
  final LiminarChatPapel papel;
}
