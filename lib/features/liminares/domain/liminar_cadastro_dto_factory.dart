import 'liminar_atendimento_item.dart';
import 'liminar_faixa_etaria.dart';
import 'liminar_models.dart';
import 'paciente_classificacao_etaria_vinculo_liminar.dart';

/// Monta [LiminarCadastroDto] a partir de uma [Liminar] já persistida (edições pontuais / inclusões).
LiminarCadastroDto liminarCadastroDtoFromLiminar(
  Liminar l, {
  String? processoSigadoc,
  bool? ligadaSecretarioSaudeMt,
}) {
  final pid = l.pacienteId?.trim() ?? '';
  if (pid.isEmpty) {
    throw StateError('Liminar sem paciente vinculado.');
  }
  final fx = FaixaEtariaLiminar.fromDb(l.faixaEtaria);
  final faixaStr = fx?.dbValue ??
      (l.faixaEtaria != null && l.faixaEtaria!.trim().isNotEmpty
          ? l.faixaEtaria!.trim()
          : FaixaEtariaLiminar.adulto.dbValue);

  final mapAss = <int, String>{};
  final setDep = <int>{};
  for (final t in l.fluxoPastas) {
    if (t.definirAssessorPastaDepois) {
      setDep.add(t.pasta.numero);
    } else {
      final id = t.assessorDirecionadoUsuarioId?.trim();
      if (id != null && id.isNotEmpty) {
        mapAss[t.pasta.numero] = id;
      }
    }
  }

  return LiminarCadastroDto(
    processoSigadoc: (processoSigadoc ?? l.processoSigadoc).trim(),
    pacientesTodosIdsOrdenados: List<String>.from(l.pacientesIdsEfetivos),
    categoriaRegistro: l.categoriaRegistro,
    representante:
        l.representante == null || l.representante!.trim().isEmpty ? null : l.representante!.trim(),
    componente:
        l.componente == null || l.componente!.trim().isEmpty ? null : l.componente!.trim(),
    atendimentoItens: List<LiminarAtendimentoItem>.from(l.atendimentoItens),
    prioridade: l.prioridade,
    prioridadeDpEstadual: l.prioridadeDpEstadual,
    prioridadeDpP0Horas: l.prioridadeDpP0Horas,
    faixaEtaria: faixaStr,
    processoJudicial: l.processoJudicial.trim(),
    numeroOficio: (l.numeroOficio?.trim().isEmpty ?? true)
        ? ''
        : l.numeroOficio!.trim(),
    natureza: NaturezaLiminar.fromDb(l.natureza),
    patrono: l.patrono == null || l.patrono!.trim().isEmpty ? null : l.patrono!.trim(),
    vara: l.vara.trim(),
    comarca: l.comarca.trim(),
    assessorJuridicoId:
        l.assessorJuridicoId.trim().isEmpty ? null : l.assessorJuridicoId.trim(),
    assessorJuridicoNome:
        l.assessorJuridicoNome.trim().isEmpty ? '—' : l.assessorJuridicoNome.trim(),
    dataRecebimento: l.dataRecebimento,
    meioRecebimento: l.meioRecebimento.trim(),
    situacaoGeral: l.situacaoGeral,
    registradoEm: l.registradoEm ?? l.dataRecebimento,
    registranteNome: l.registranteNome?.trim() ?? '',
    registranteMatricula: l.registranteMatricula?.trim() ?? '',
    processoApenso: l.processoApenso == null || l.processoApenso!.trim().isEmpty
        ? null
        : l.processoApenso!.trim(),
    processoInicial:
        l.processoInicial == null || l.processoInicial!.trim().isEmpty
            ? null
            : l.processoInicial!.trim(),
    valorCausa: l.valorCausa,
    setorCompetente:
        l.setorCompetente == null || l.setorCompetente!.trim().isEmpty ? null : l.setorCompetente!.trim(),
    setorCompetenteId:
        l.setorCompetenteId == null || l.setorCompetenteId!.trim().isEmpty
            ? null
            : l.setorCompetenteId!.trim(),
    classificacaoSituacao: l.classificacaoSituacao,
    classificacaoSituacaoComplemento:
        l.classificacaoSituacaoComplemento == null ||
                l.classificacaoSituacaoComplemento!.trim().isEmpty
            ? null
            : l.classificacaoSituacaoComplemento!.trim(),
    urgencia: l.urgencia,
    ligadaSecretarioSaudeMt: ligadaSecretarioSaudeMt ?? l.ligadaSecretarioSaudeMt,
    notificarAssessorParaInicioFluxo: false,
    assessorPastaDirecionadoUsuarioId: mapAss,
    pastasDefinirAssessorDepois: setDep,
    pacientesClassEtariaPorPacienteId:
        Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
            l.pacientesClassEtariaPorPacienteId),
  );
}
