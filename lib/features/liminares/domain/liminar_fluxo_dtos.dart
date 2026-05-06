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

/// Observação na trilha da pasta (assessor ↔ setor), persistida em [LiminarTrilhaPasta.comunicacaoLog].
class RegistroComunicacaoTrilhaDto {
  const RegistroComunicacaoTrilhaDto({
    required this.liminarId,
    required this.pastaNumero,
    required this.papel,
    required this.texto,
    required this.usuarioNome,
    this.documentoElaborado,
    this.situacao,
    this.numerosDocumento = const [],
    this.solicitadoProvidenciasSetor = false,
    this.liminarConcluida,
    this.observacaoSetor,
    this.acompanhamentoPaciente,
  });

  final String liminarId;
  final int pastaNumero;
  /// `assessor` ou `setor`
  final String papel;
  /// Detalhe / parecer principal (pode ser vazio se houver outros campos preenchidos).
  final String texto;
  final String usuarioNome;

  final String? documentoElaborado;
  final String? situacao;
  final List<String> numerosDocumento;
  final bool solicitadoProvidenciasSetor;
  final bool? liminarConcluida;
  final String? observacaoSetor;
  /// `alta`, `obito` ou null.
  final String? acompanhamentoPaciente;
}

/// Há conteúdo mínimo para gravar um registro de comunicação na trilha.
bool registroComunicacaoTrilhaDtoTemConteudo(RegistroComunicacaoTrilhaDto dto) {
  if (dto.texto.trim().isNotEmpty) return true;
  if (dto.documentoElaborado?.trim().isNotEmpty == true) return true;
  if (dto.situacao?.trim().isNotEmpty == true) return true;
  for (final n in dto.numerosDocumento) {
    if (n.trim().isNotEmpty) return true;
  }
  if (dto.solicitadoProvidenciasSetor) return true;
  if (dto.liminarConcluida != null) return true;
  if (dto.observacaoSetor?.trim().isNotEmpty == true) return true;
  if (dto.acompanhamentoPaciente?.trim().isNotEmpty == true) return true;
  return false;
}

String _legendaAcompanhamentoPt(String codigo) {
  switch (codigo.trim().toLowerCase()) {
    case 'alta':
      return 'Alta hospitalar';
    case 'obito':
    case 'óbito':
      return 'Óbito';
    default:
      return codigo.trim();
  }
}

/// Texto único gravado em [ComunicacaoTrilhaEntrada.texto] (detalhe ou síntese dos campos).
String comunicacaoTrilhaTextoPersistido(RegistroComunicacaoTrilhaDto dto) {
  final base = dto.texto.trim();
  if (base.isNotEmpty) return base;
  final p = dto.papel.trim().toLowerCase();
  final parts = <String>[];
  if (p == 'setor') {
    if (dto.observacaoSetor?.trim().isNotEmpty == true) {
      parts.add('Observação: ${dto.observacaoSetor!.trim()}');
    }
    if (dto.liminarConcluida != null) {
      parts.add(
        dto.liminarConcluida!
            ? 'Informe: liminar concluída nesta pasta.'
            : 'Informe: liminar ainda não cumprida integralmente nesta pasta.',
      );
    }
    final ap = dto.acompanhamentoPaciente?.trim();
    if (ap != null && ap.isNotEmpty) {
      parts.add('Acompanhamento do paciente: ${_legendaAcompanhamentoPt(ap)}');
    }
    final nums = dto.numerosDocumento.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (nums.isNotEmpty) {
      parts.add('Nº documento(s): ${nums.join(', ')}');
    }
  } else {
    final de = dto.documentoElaborado?.trim();
    if (de != null && de.isNotEmpty) parts.add('Documento elaborado: $de');
    final sit = dto.situacao?.trim();
    if (sit != null && sit.isNotEmpty) parts.add('Situação: $sit');
    final nums = dto.numerosDocumento.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (nums.isNotEmpty) parts.add('Nº documento(s): ${nums.join(', ')}');
    if (dto.solicitadoProvidenciasSetor) {
      parts.add('Solicitado providências ao setor responsável.');
    }
  }
  return parts.join('\n');
}

/// Evita repetir no histórico o mesmo texto que já está representado pelos campos estruturados.
String? textoComunicacaoHistoricoSemDuplicarSintese(ComunicacaoTrilhaEntrada e) {
  final t = e.texto.trim();
  if (t.isEmpty) return null;
  final dto = RegistroComunicacaoTrilhaDto(
    liminarId: '',
    pastaNumero: 0,
    papel: e.papel,
    texto: '',
    usuarioNome: '',
    documentoElaborado: e.documentoElaborado,
    situacao: e.situacao,
    numerosDocumento: e.numerosDocumento,
    solicitadoProvidenciasSetor: e.solicitadoProvidenciasSetor,
    liminarConcluida: e.liminarConcluida,
    observacaoSetor: e.observacaoSetor,
    acompanhamentoPaciente: e.acompanhamentoPaciente,
  );
  final apenasSintese = comunicacaoTrilhaTextoPersistido(dto).trim();
  if (apenasSintese.isNotEmpty && t == apenasSintese) return null;
  return t;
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

/// Primeiro passo após cadastro: notifica o assessor da pasta (trâmite simplificado).
class TramiteNotificarAssessorPastaDto {
  const TramiteNotificarAssessorPastaDto({
    required this.liminarId,
    required this.pastaNumero,
    required this.usuarioNome,
    this.usuarioMatricula,
  });

  final String liminarId;
  final int pastaNumero;
  final String usuarioNome;
  final String? usuarioMatricula;
}

/// Assessor preenche processo / situação / observação e envia ao setor competente da pasta.
class TramiteAssessorEnviarSetorDto {
  const TramiteAssessorEnviarSetorDto({
    required this.liminarId,
    required this.pastaNumero,
    required this.usuarioNome,
    this.usuarioMatricula,
    this.usuarioId,
    required this.processoRef,
    required this.situacaoProcesso,
    required this.observacao,
    this.enviarVisivelTodoSetor = false,
    this.destinatariosResponsavelUsuarioIds = const [],
    this.destinatariosResponsavelNomes = const [],
  });

  final String liminarId;
  final int pastaNumero;
  final String usuarioNome;
  final String? usuarioMatricula;
  final String? usuarioId;
  final String processoRef;
  final String situacaoProcesso;
  final String observacao;

  /// Quando `true`, o envio fica visível a todos os responsáveis do setor na pasta (sem citação direcionada).
  final bool enviarVisivelTodoSetor;

  /// Subconjunto de UUIDs em [LiminarSetor.responsaveisSetorUsuarioIds] citados como destinatários.
  /// Ignorado se [enviarVisivelTodoSetor] é `true`.
  final List<String> destinatariosResponsavelUsuarioIds;

  /// Nomes para o histórico (mesma ordem que [destinatariosResponsavelUsuarioIds]).
  final List<String> destinatariosResponsavelNomes;
}

/// Define destino efetivo do envio ao setor conforme cadastro de responsáveis.
({bool visivelTodos, List<String> destinatarioIds}) resolverDestinoEnvioAssessorAoSetor({
  required List<String> responsaveisCadastradosIds,
  required bool pedidoVisivelTodoSetor,
  required List<String> pedidoDestinatariosIds,
}) {
  final resp = responsaveisCadastradosIds
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  if (resp.isEmpty || pedidoVisivelTodoSetor) {
    return (visivelTodos: true, destinatarioIds: <String>[]);
  }
  final set = pedidoDestinatariosIds
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toSet();
  if (set.isEmpty) {
    throw StateError(
      'Selecione ao menos um responsável pelo setor ou marque «Visível para todo o setor».',
    );
  }
  final respSet = resp.toSet();
  for (final id in set) {
    if (!respSet.contains(id)) {
      throw StateError('Um dos responsáveis selecionados não pertence ao setor desta pasta.');
    }
  }
  return (visivelTodos: false, destinatarioIds: set.toList());
}

/// Setor devolve ao assessor da pasta com observação.
class TramiteSetorEnviarAssessorDto {
  const TramiteSetorEnviarAssessorDto({
    required this.liminarId,
    required this.pastaNumero,
    required this.usuarioNome,
    this.usuarioMatricula,
    this.usuarioId,
    required this.observacao,
  });

  final String liminarId;
  final int pastaNumero;
  final String usuarioNome;
  final String? usuarioMatricula;
  final String? usuarioId;
  final String observacao;
}

/// Setor responsável inicia o trâmite sem aguardar o preenchimento/envio do assessor da pasta.
class TramiteSetorInicioSemEnvioAssessorDto {
  const TramiteSetorInicioSemEnvioAssessorDto({
    required this.liminarId,
    required this.pastaNumero,
    required this.usuarioNome,
    this.usuarioMatricula,
  });

  final String liminarId;
  final int pastaNumero;
  final String usuarioNome;
  final String? usuarioMatricula;
}

/// Retificação de texto em um item de [HistoricoAlteracaoLiminar.detalhes] (trâmite por pasta).
class RetificarHistoricoTramiteDetalheDto {
  const RetificarHistoricoTramiteDetalheDto({
    required this.liminarId,
    required this.historicoEventoId,
    required this.detalheRotulo,
    required this.textoCorrigido,
    required this.operadorNome,
    this.operadorMatricula,
    this.operadorUsuarioId,
    this.operadorEhGerenteModuloSisLiminar = false,
  });

  final String liminarId;
  final String historicoEventoId;
  final String detalheRotulo;
  final String textoCorrigido;
  final String operadorNome;
  final String? operadorMatricula;
  final String? operadorUsuarioId;
  final bool operadorEhGerenteModuloSisLiminar;
}
