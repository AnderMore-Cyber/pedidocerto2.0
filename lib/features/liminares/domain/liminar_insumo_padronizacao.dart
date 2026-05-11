import 'liminar_atendimento_item.dart';
import 'liminar_models.dart';
import 'paciente_classificacao_etaria_vinculo_liminar.dart';

/// Substitui a descrição de insumo quando coincide exatamente (após trim) com [descricaoAtual].
List<LiminarAtendimentoItem> aplicarPadronizacaoDescricaoInsumo(
  List<LiminarAtendimentoItem> itens,
  String descricaoAtual,
  String descricaoNova,
) {
  final a = descricaoAtual.trim();
  final n = descricaoNova.trim();
  if (a.isEmpty || n.isEmpty || a == n) return itens;
  return itens.map((item) {
    if (item.tipo != LiminarAtendimentoTipo.insumoCatmat) return item;
    if ((item.catmatDescricaoItem ?? '').trim() != a) return item;
    final j = Map<String, dynamic>.from(item.toJson());
    j['catmat_descricao_item'] = n;
    return LiminarAtendimentoItem.fromJson(j);
  }).toList();
}

/// Estatísticas para padronização de um texto de insumo.
class InsumoPadronizacaoPreview {
  const InsumoPadronizacaoPreview({
    required this.liminaresAfetadas,
    required this.ocorrenciasItens,
  });

  final int liminaresAfetadas;
  final int ocorrenciasItens;
}

InsumoPadronizacaoPreview previewPadronizacaoDescricaoInsumo(
  Iterable<Liminar> liminares,
  String descricaoAtual,
) {
  final a = descricaoAtual.trim();
  if (a.isEmpty) {
    return const InsumoPadronizacaoPreview(liminaresAfetadas: 0, ocorrenciasItens: 0);
  }
  var lims = 0;
  var itens = 0;
  for (final l in liminares) {
    var hit = false;
    for (final i in l.atendimentoItens) {
      if (i.tipo == LiminarAtendimentoTipo.insumoCatmat &&
          (i.catmatDescricaoItem ?? '').trim() == a) {
        itens++;
        hit = true;
      }
    }
    if (hit) lims++;
  }
  return InsumoPadronizacaoPreview(liminaresAfetadas: lims, ocorrenciasItens: itens);
}

/// Agrega descrições de insumo já usadas nas liminares carregadas no repositório.
Map<String, ({int liminares, int ocorrencias})> mapaDescricoesInsumoEmLiminares(
  Iterable<Liminar> liminares,
) {
  final porDesc = <String, ({Set<String> limIds, int ocs})>{};
  for (final l in liminares) {
    for (final i in l.atendimentoItens) {
      if (i.tipo != LiminarAtendimentoTipo.insumoCatmat) continue;
      final d = (i.catmatDescricaoItem ?? '').trim();
      if (d.isEmpty) continue;
      final cur = porDesc[d];
      if (cur == null) {
        porDesc[d] = (limIds: {l.id}, ocs: 1);
      } else {
        final ids = Set<String>.from(cur.limIds)..add(l.id);
        porDesc[d] = (limIds: ids, ocs: cur.ocs + 1);
      }
    }
  }
  return {
    for (final e in porDesc.entries)
      e.key: (liminares: e.value.limIds.length, ocorrencias: e.value.ocs),
  };
}

extension LiminarListaAtendimentoRecalculada on Liminar {
  /// Nova instância com [atendimentoItens] substituídos e colunas de resumo recalculadas.
  Liminar comListaAtendimentoRecalculada(List<LiminarAtendimentoItem> novos) {
    final resEsp = resumoEspecialidadesColuna(novos).trim();
    final resProc = resumoProcedimentosColuna(novos).trim();
    return Liminar(
      id: id,
      processoSigadoc: processoSigadoc,
      processoApenso: processoApenso,
      processoInicial: processoInicial,
      valorCausa: valorCausa,
      nomePaciente: nomePaciente,
      cpfCns: cpfCns,
      sexoPaciente: sexoPaciente,
      pacienteId: pacienteId,
      representante: representante,
      componente: componente,
      especialidade: resEsp.isEmpty ? '—' : resEsp,
      procedimento: resProc.isEmpty ? '—' : resProc,
      prioridade: prioridade,
      prioridadeDpEstadual: prioridadeDpEstadual,
      prioridadeDpP0Horas: prioridadeDpP0Horas,
      faixaEtaria: faixaEtaria,
      processoJudicial: processoJudicial,
      numeroOficio: numeroOficio,
      natureza: natureza,
      patrono: patrono,
      vara: vara,
      comarca: comarca,
      assessorJuridicoId: assessorJuridicoId,
      assessorJuridicoNome: assessorJuridicoNome,
      tecnicoResponsavelId: tecnicoResponsavelId,
      tecnicoResponsavelNome: tecnicoResponsavelNome,
      setorCompetente: setorCompetente,
      setorCompetenteId: setorCompetenteId,
      classificacaoStatus: classificacaoStatus,
      classificacaoSituacao: classificacaoSituacao,
      classificacaoSituacaoComplemento: classificacaoSituacaoComplemento,
      enviadaAssessorEm: enviadaAssessorEm,
      setorRecebeuEncaminhamentoEm: setorRecebeuEncaminhamentoEm,
      dataRecebimento: dataRecebimento,
      meioRecebimento: meioRecebimento,
      situacaoGeral: situacaoGeral,
      registradoEm: registradoEm,
      registranteNome: registranteNome,
      registranteMatricula: registranteMatricula,
      cadastranteUsuarioId: cadastranteUsuarioId,
      dataRecebimentoAssessor: dataRecebimentoAssessor,
      prazoFinal: prazoFinal,
      documentoElaborado: documentoElaborado,
      dataEncaminhamentoSetor: dataEncaminhamentoSetor,
      prazoDadoSetorDias: prazoDadoSetorDias,
      dataRetornoSetor: dataRetornoSetor,
      manifestacaoSetor: manifestacaoSetor,
      status: status,
      andamento: andamento,
      situacaoAtual: situacaoAtual,
      dataProtocoloCumprimento: dataProtocoloCumprimento,
      tipoCumprimento: tipoCumprimento,
      numeroProtocolo: numeroProtocolo,
      observacoesCumprimento: observacoesCumprimento,
      dataManifestacaoAutos: dataManifestacaoAutos,
      protocoloRegistro: protocoloRegistro,
      urgencia: urgencia,
      ligadaSecretarioSaudeMt: ligadaSecretarioSaudeMt,
      categoriaRegistro: categoriaRegistro,
      pacientesTodosIdsOrdenados: List<String>.from(pacientesTodosIdsOrdenados),
      pacientesClassEtariaPorPacienteId:
          Map<String, PacienteClassificacaoEtariaVinculoLiminar>.from(
              pacientesClassEtariaPorPacienteId),
      atendimentoItens: novos,
      anexos: anexos,
      historico: historico,
      fluxoPastas: fluxoPastas,
      chatInterno: chatInterno,
    );
  }
}

/// Resultado após persistir a padronização.
class InsumoPadronizacaoResultado {
  const InsumoPadronizacaoResultado({
    required this.liminaresAtualizadas,
    required this.itensAlterados,
  });

  final int liminaresAtualizadas;
  final int itensAlterados;
}
