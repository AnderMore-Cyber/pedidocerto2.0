import 'dart:convert';

import '../../../utils/input_formatters.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_chat_interno.dart';
import '../domain/liminar_fluxo_pasta.dart';
import '../domain/liminar_historico_detalhes.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_subpastas.dart';
import '../domain/paciente_classificacao_etaria_vinculo_liminar.dart';

DateTime? _parseTs(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  if (v is String) {
    final t = v.trim();
    if (t.isEmpty) return null;
    final iso = DateTime.tryParse(t);
    if (iso != null) return iso;
    final asInt = int.tryParse(t);
    if (asInt != null) return _dateFromUnixishInt(asInt);
    return null;
  }
  if (v is int) return _dateFromUnixishInt(v);
  if (v is double) return _dateFromUnixishInt(v.round());
  return null;
}

DateTime? _dateFromUnixishInt(int n) {
  if (n <= 0) return null;
  // Heurística: ms desde epoch típico > 1e12; segundos < 1e11
  if (n > 1000000000000) return DateTime.fromMillisecondsSinceEpoch(n, isUtc: true);
  if (n > 1000000000) {
    return DateTime.fromMillisecondsSinceEpoch(n * 1000, isUtc: true);
  }
  return null;
}

int? _parseDpP0Horas(dynamic v) {
  if (v == null) return null;
  final n = v is int ? v : int.tryParse(v.toString());
  if (n == null) return null;
  if (n == 2 || n == 6 || n == 12 || n == 24) return n;
  return null;
}

String? _uuidOuNull(dynamic v) {
  final s = v?.toString().trim();
  if (s == null || s.isEmpty) return null;
  return s;
}

List<String> _listaUuidJson(dynamic v) {
  if (v == null) return [];
  if (v is List) {
    return v.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
  }
  if (v is String) {
    final t = v.trim();
    if (t.isEmpty || t == '[]') return [];
    try {
      final dec = jsonDecode(t);
      if (dec is List) {
        return dec.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
      }
    } catch (_) {}
  }
  return [];
}

LiminarSetor liminarSetorFromSupabaseRow(Map<String, dynamic> row) {
  final so = row['sort_order'];
  final ap = row['assessoramento_pasta'];
  final pasta = ap is int ? ap : int.tryParse(ap?.toString() ?? '');
  var ass = _listaUuidJson(row['assessores_pasta_usuario_ids']);
  if (ass.isEmpty) {
    final one = _uuidOuNull(row['assessor_pasta_usuario_id'] ?? row['assessor_responsavel_usuario_id']);
    if (one != null) ass = [one];
  }
  var resp = _listaUuidJson(row['responsaveis_setor_usuario_ids']);
  if (resp.isEmpty) {
    final one = _uuidOuNull(row['responsavel_setor_usuario_id']);
    if (one != null) resp = [one];
  }
  final arn = row['assessor_responsavel_nome']?.toString().trim();
  final are = row['assessor_responsavel_email']?.toString().trim();
  final sub = parseLiminarSetorSubpastasJson(row['subpastas_json']);
  return LiminarSetor(
    id: row['id']?.toString() ?? '',
    sigla: row['sigla']?.toString() ?? '',
    descricao: row['descricao']?.toString() ?? '',
    competencias: row['competencias']?.toString() ?? '',
    categoria: row['categoria']?.toString(),
    ativo: row['ativo'] == true,
    sortOrder: so is int ? so : int.tryParse(so?.toString() ?? '') ?? 0,
    assessoramentoPasta: (pasta != null && pasta >= 1 && pasta <= 99) ? pasta : null,
    assessoresPastaUsuarioIds: ass,
    responsaveisSetorUsuarioIds: resp,
    assessorPastaContatoNome: (arn == null || arn.isEmpty) ? null : arn,
    assessorPastaContatoEmail: (are == null || are.isEmpty) ? null : are,
    subpastasAssessoramento: sub.assessoramento,
    subpastasSetor: sub.setor,
  );
}

double? _parseNum(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

List<LiminarTrilhaPasta> parseFluxoPastasJson(dynamic v) {
  if (v == null) return [];
  if (v is! List) return [];
  final out = <LiminarTrilhaPasta>[];
  for (final e in v) {
    if (e is! Map) continue;
    final m = Map<String, dynamic>.from(e);
    final pn = m['pasta'];
    final n = pn is int ? pn : int.tryParse(pn?.toString() ?? '');
    PastaAssessoramentoRef? pasta;
    if (n != null && n >= 1) {
      pasta = LiminarPastasCatalog.refPorNumero(n);
      if (pasta == null) {
        final tt = m['pasta_titulo']?.toString().trim() ?? '';
        final ss = m['pasta_sigla']?.toString().trim() ?? '';
        if (tt.isNotEmpty) {
          pasta = PastaAssessoramentoRef.extra(
            numero: n,
            titulo: tt,
            sigla: ss.isEmpty ? '—' : ss,
          );
        }
      }
    }
    if (pasta == null) continue;
    final t = LiminarTrilhaPasta(
      pasta: pasta,
      alertaGeradoEm: _parseTs(m['alerta_gerado_em']),
      assessorVisualizouEm: _parseTs(m['assessor_visualizou_em']),
      encaminhouAoSetorEm: _parseTs(m['encaminhou_ao_setor_em']),
      setorRecebeuEm: _parseTs(m['setor_recebeu_em']),
      setorManifestouEm: _parseTs(m['setor_manifestou_em']),
      textoManifestacao: m['texto_manifestacao']?.toString(),
      retornouAoAssessorEm: _parseTs(m['retornou_ao_assessor_em']),
      situacaoCumprimento:
          SituacaoGeralLiminar.fromDb(m['situacao_cumprimento']?.toString()),
      haEstoque: m['ha_estoque'] == null ? null : m['ha_estoque'] == true,
      fornecerRegistradoEm: _parseTs(m['fornecer_registrado_em']),
      certidaoGeradaOperacionalEm: _parseTs(m['certidao_gerada_operacional_em']),
      manifestacaoAutosSpaEm: _parseTs(m['manifestacao_autos_spa_em']),
      haVagaRedeSus: m['ha_vaga_rede_sus'] == null ? null : m['ha_vaga_rede_sus'] == true,
      cotacaoPrivadaEm: _parseTs(m['cotacao_privada_em']),
      empenhoRegistradoEm: _parseTs(m['empenho_registrado_em']),
      depositoRegistradoEm: _parseTs(m['deposito_registrado_em']),
      desfechoPacienteCodigo: m['desfecho_paciente_codigo']?.toString(),
      desfechoPacienteEm: _parseTs(m['desfecho_paciente_em']),
      informouAssessorDaPastaEm: _parseTs(m['informou_assessor_da_pasta_em']),
      manifestacaoCumprimentoParcialSetor:
          m['manifestacao_cumprimento_parcial_setor']?.toString(),
      manifestacaoCumprimentoParcialEm:
          _parseTs(m['manifestacao_cumprimento_parcial_em']),
      tramitePendencia: () {
        final s = (m['tramite_pendencia']?.toString() ?? '').trim();
        return s.isEmpty ? null : s;
      }(),
      tramiteSolicitacaoAoAssessorEm: _parseTs(m['tramite_solicitacao_ao_assessor_em']),
      tramiteUltimoEnvioAoSetorEm: _parseTs(m['tramite_ultimo_envio_ao_setor_em']),
      tramiteUltimoRetornoAoAssessorEm: _parseTs(m['tramite_ultimo_retorno_ao_assessor_em']),
      tramiteProcessoRef: m['tramite_processo_ref']?.toString(),
      processoSesProPasta: m['processo_ses_pro_pasta']?.toString(),
      tramiteSituacaoProcesso: m['tramite_situacao_processo']?.toString(),
      tramiteObservacaoAssessor: m['tramite_observacao_assessor']?.toString(),
      tramiteObservacaoSetor: m['tramite_observacao_setor']?.toString(),
      tramiteUltimoEnvioVisivelTodosSetor: () {
        final v = m['tramite_ultimo_envio_visivel_todos_setor'];
        if (v == null) return null;
        return v == true;
      }(),
      tramiteUltimoEnvioDestinatariosResponsavelIds: _parseStringList(
          m['tramite_ultimo_envio_destinatarios_responsavel_ids']),
      cumprimentoRegistradoEm: _parseTs(m['cumprimento_registrado_em']),
      cumprimentoProtocoloResumo: m['cumprimento_protocolo_resumo']?.toString(),
      comunicacaoLog: _parseComunicacaoLog(m['comunicacao_log']),
      assessorDirecionadoUsuarioId: _uuidOuNull(m['assessor_direcionado_usuario_id']),
      definirAssessorPastaDepois: m['definir_assessor_pasta_depois'] == true,
      subpastaFolhaId: () {
        final s = (m['subpasta_folha_id']?.toString() ?? '').trim();
        return s.isEmpty ? null : s;
      }(),
    );
    out.add(t);
  }
  return out;
}

List<String> _parseStringList(dynamic v) {
  if (v == null) return [];
  if (v is List) {
    return [
      for (final x in v)
        if (x != null) x.toString().trim(),
    ].where((s) => s.isNotEmpty).toList();
  }
  return [];
}

List<ComunicacaoTrilhaEntrada> _parseComunicacaoLog(dynamic v) {
  if (v == null || v is! List) return [];
  final out = <ComunicacaoTrilhaEntrada>[];
  for (final e in v) {
    if (e is! Map) continue;
    final em = Map<String, dynamic>.from(e);
    final q = _parseTs(em['quando']);
    if (q == null) continue;
    final lc = em['liminar_concluida'];
    bool? liminarConcluida;
    if (lc is bool) {
      liminarConcluida = lc;
    } else if (lc != null) {
      final s = lc.toString().toLowerCase();
      if (s == 'true' || s == '1') liminarConcluida = true;
      if (s == 'false' || s == '0') liminarConcluida = false;
    }
    out.add(
      ComunicacaoTrilhaEntrada(
        quando: q,
        papel: em['papel']?.toString() ?? 'assessor',
        texto: em['texto']?.toString() ?? '',
        usuarioNome: em['usuario_nome']?.toString() ?? '',
        documentoElaborado: em['documento_elaborado']?.toString(),
        situacao: em['situacao']?.toString(),
        numerosDocumento: _parseStringList(em['numeros_documento']),
        solicitadoProvidenciasSetor: em['solicitado_providencias_setor'] == true,
        liminarConcluida: liminarConcluida,
        observacaoSetor: em['observacao_setor']?.toString(),
        acompanhamentoPaciente: em['acompanhamento_paciente']?.toString(),
      ),
    );
  }
  return out;
}

List<LiminarMensagemChatInterno> parseChatInternoJson(dynamic v) {
  if (v == null || v is! List) return [];
  final out = <LiminarMensagemChatInterno>[];
  for (final e in v) {
    if (e is! Map) continue;
    final m = Map<String, dynamic>.from(e);
    final q = _parseTs(m['quando']);
    if (q == null) continue;
    final pn = m['pasta_numero'];
    final n = pn is int ? pn : int.tryParse(pn?.toString() ?? '');
    if (n == null) continue;
    out.add(
      LiminarMensagemChatInterno(
        id: m['id']?.toString() ?? '',
        texto: m['texto']?.toString() ?? '',
        usuarioNome: m['usuario_nome']?.toString() ?? '',
        usuarioMatricula: m['usuario_matricula']?.toString() ?? '',
        quando: q,
        pastaNumero: n,
        papel: LiminarChatPapel.fromDb(m['papel']?.toString()),
      ),
    );
  }
  return out;
}

List<Map<String, dynamic>> chatInternoToJsonList(List<LiminarMensagemChatInterno> list) {
  return [
    for (final c in list)
      <String, dynamic>{
        'id': c.id,
        'texto': c.texto,
        'usuario_nome': c.usuarioNome,
        'usuario_matricula': c.usuarioMatricula,
        'quando': c.quando.toUtc().toIso8601String(),
        'pasta_numero': c.pastaNumero,
        'papel': c.papel.dbValue,
      },
  ];
}

List<Map<String, dynamic>> fluxoPastasToJsonList(List<LiminarTrilhaPasta> list) {
  return [
    for (final t in list)
      <String, dynamic>{
        'pasta': t.pasta.numero,
        if (t.pasta.enumValueOrNull == null) ...{
          'pasta_titulo': t.pasta.tituloAmigavel,
          'pasta_sigla': t.pasta.marcaDaguaAssessoramento,
        },
        'alerta_gerado_em': t.alertaGeradoEm?.toUtc().toIso8601String(),
        'assessor_visualizou_em': t.assessorVisualizouEm?.toUtc().toIso8601String(),
        'encaminhou_ao_setor_em': t.encaminhouAoSetorEm?.toUtc().toIso8601String(),
        'setor_recebeu_em': t.setorRecebeuEm?.toUtc().toIso8601String(),
        'setor_manifestou_em': t.setorManifestouEm?.toUtc().toIso8601String(),
        'texto_manifestacao': t.textoManifestacao,
        'retornou_ao_assessor_em': t.retornouAoAssessorEm?.toUtc().toIso8601String(),
        'situacao_cumprimento': t.situacaoCumprimento.dbValue,
        if (t.haEstoque != null) 'ha_estoque': t.haEstoque,
        'fornecer_registrado_em': t.fornecerRegistradoEm?.toUtc().toIso8601String(),
        'certidao_gerada_operacional_em':
            t.certidaoGeradaOperacionalEm?.toUtc().toIso8601String(),
        'manifestacao_autos_spa_em': t.manifestacaoAutosSpaEm?.toUtc().toIso8601String(),
        if (t.haVagaRedeSus != null) 'ha_vaga_rede_sus': t.haVagaRedeSus,
        'cotacao_privada_em': t.cotacaoPrivadaEm?.toUtc().toIso8601String(),
        'empenho_registrado_em': t.empenhoRegistradoEm?.toUtc().toIso8601String(),
        'deposito_registrado_em': t.depositoRegistradoEm?.toUtc().toIso8601String(),
        'desfecho_paciente_codigo': t.desfechoPacienteCodigo,
        'desfecho_paciente_em': t.desfechoPacienteEm?.toUtc().toIso8601String(),
        'informou_assessor_da_pasta_em':
            t.informouAssessorDaPastaEm?.toUtc().toIso8601String(),
        'manifestacao_cumprimento_parcial_setor': t.manifestacaoCumprimentoParcialSetor,
        'manifestacao_cumprimento_parcial_em':
            t.manifestacaoCumprimentoParcialEm?.toUtc().toIso8601String(),
        if (t.tramitePendencia != null && t.tramitePendencia!.trim().isNotEmpty)
          'tramite_pendencia': t.tramitePendencia!.trim(),
        'tramite_solicitacao_ao_assessor_em':
            t.tramiteSolicitacaoAoAssessorEm?.toUtc().toIso8601String(),
        'tramite_ultimo_envio_ao_setor_em': t.tramiteUltimoEnvioAoSetorEm?.toUtc().toIso8601String(),
        'tramite_ultimo_retorno_ao_assessor_em':
            t.tramiteUltimoRetornoAoAssessorEm?.toUtc().toIso8601String(),
        if (t.tramiteProcessoRef?.trim().isNotEmpty == true)
          'tramite_processo_ref': t.tramiteProcessoRef!.trim(),
        if (t.processoSesProPasta?.trim().isNotEmpty == true)
          'processo_ses_pro_pasta': t.processoSesProPasta!.trim(),
        if (t.tramiteSituacaoProcesso?.trim().isNotEmpty == true)
          'tramite_situacao_processo': t.tramiteSituacaoProcesso!.trim(),
        if (t.tramiteObservacaoAssessor?.trim().isNotEmpty == true)
          'tramite_observacao_assessor': t.tramiteObservacaoAssessor!.trim(),
        if (t.tramiteObservacaoSetor?.trim().isNotEmpty == true)
          'tramite_observacao_setor': t.tramiteObservacaoSetor!.trim(),
        if (t.tramiteUltimoEnvioVisivelTodosSetor != null)
          'tramite_ultimo_envio_visivel_todos_setor':
              t.tramiteUltimoEnvioVisivelTodosSetor,
        if (t.tramiteUltimoEnvioDestinatariosResponsavelIds.isNotEmpty)
          'tramite_ultimo_envio_destinatarios_responsavel_ids':
              t.tramiteUltimoEnvioDestinatariosResponsavelIds,
        if (t.cumprimentoRegistradoEm != null)
          'cumprimento_registrado_em': t.cumprimentoRegistradoEm!.toUtc().toIso8601String(),
        if (t.cumprimentoProtocoloResumo?.trim().isNotEmpty == true)
          'cumprimento_protocolo_resumo': t.cumprimentoProtocoloResumo!.trim(),
        if (t.assessorDirecionadoUsuarioId != null &&
            t.assessorDirecionadoUsuarioId!.trim().isNotEmpty)
          'assessor_direcionado_usuario_id': t.assessorDirecionadoUsuarioId!.trim(),
        if (t.definirAssessorPastaDepois) 'definir_assessor_pasta_depois': true,
        if (t.subpastaFolhaId != null && t.subpastaFolhaId!.trim().isNotEmpty)
          'subpasta_folha_id': t.subpastaFolhaId!.trim(),
        if (t.comunicacaoLog.isNotEmpty)
          'comunicacao_log': [
            for (final c in t.comunicacaoLog)
              <String, dynamic>{
                'quando': c.quando.toUtc().toIso8601String(),
                'papel': c.papel,
                'texto': c.texto,
                'usuario_nome': c.usuarioNome,
                if (c.documentoElaborado?.trim().isNotEmpty == true)
                  'documento_elaborado': c.documentoElaborado!.trim(),
                if (c.situacao?.trim().isNotEmpty == true) 'situacao': c.situacao!.trim(),
                if (c.numerosDocumento.isNotEmpty) 'numeros_documento': c.numerosDocumento,
                if (c.solicitadoProvidenciasSetor) 'solicitado_providencias_setor': true,
                if (c.liminarConcluida != null) 'liminar_concluida': c.liminarConcluida,
                if (c.observacaoSetor?.trim().isNotEmpty == true)
                  'observacao_setor': c.observacaoSetor!.trim(),
                if (c.acompanhamentoPaciente?.trim().isNotEmpty == true)
                  'acompanhamento_paciente': c.acompanhamentoPaciente!.trim(),
              },
          ],
      },
  ];
}

List<HistoricoAlteracaoLiminar> _parseHistorico(dynamic v) {
  if (v == null) return [];
  if (v is String) {
    final s = v.trim();
    if (s.isEmpty || s == '[]') return [];
    try {
      final decoded = jsonDecode(s);
      return _parseHistorico(decoded);
    } catch (_) {
      return [];
    }
  }
  if (v is! List) return [];
  final out = <HistoricoAlteracaoLiminar>[];
  for (final e in v) {
    if (e is! Map) continue;
    final m = Map<String, dynamic>.from(e);
    final id = m['id']?.toString() ?? '';
    final q = _parseTs(m['quando']) ?? _parseTs(m['data']) ?? _parseTs(m['timestamp']);
    if (q == null) continue;
    final detRaw = m['detalhes'];
    final detalhes = <HistoricoDetalheItem>[];
    if (detRaw is List) {
      for (final d in detRaw) {
        if (d is! Map) continue;
        final dm = Map<String, dynamic>.from(d);
        final r = dm['rotulo']?.toString() ?? '';
        final v = dm['valor']?.toString() ?? '';
        if (r.isEmpty && v.isEmpty) continue;
        final retr = <HistoricoDetalheRetificacao>[];
        final retRaw = dm['retificacoes'];
        if (retRaw is List) {
          for (final x in retRaw) {
            if (x is! Map) continue;
            final xm = Map<String, dynamic>.from(x);
            final rq = _parseTs(xm['quando']);
            if (rq == null) continue;
            final ru = xm['usuario']?.toString() ?? '';
            final rmat = xm['usuario_matricula']?.toString().trim();
            final rv = xm['valor']?.toString() ?? '';
            if (rv.trim().isEmpty) continue;
            retr.add(HistoricoDetalheRetificacao(
              quando: rq,
              usuario: ru,
              usuarioMatricula:
                  (rmat != null && rmat.isNotEmpty) ? rmat : null,
              valor: rv.trim(),
            ));
          }
        }
        detalhes.add(HistoricoDetalheItem(rotulo: r, valor: v, retificacoes: retr));
      }
    }
    final matRaw = m['usuario_matricula'] ?? m['usuarioMatricula'];
    final matStr = matRaw?.toString().trim();
    final uidRaw = m['usuario_id'] ?? m['usuarioId'];
    final uidStr = uidRaw?.toString().trim();
    out.add(
      HistoricoAlteracaoLiminar(
        id: id,
        quando: q,
        usuario: m['usuario']?.toString() ?? '',
        usuarioMatricula: (matStr != null && matStr.isNotEmpty) ? matStr : null,
        usuarioId: (uidStr != null && uidStr.isNotEmpty) ? uidStr : null,
        campo: m['campo']?.toString() ?? '',
        valorAnterior: m['valor_anterior']?.toString() ?? m['valorAnterior']?.toString() ?? '',
        valorNovo: m['valor_novo']?.toString() ?? m['valorNovo']?.toString() ?? '',
        detalhes: detalhes,
      ),
    );
  }
  return out;
}

List<AnexoLiminar> _parseAnexos(dynamic v) {
  if (v == null) return [];
  if (v is! List) return [];
  final out = <AnexoLiminar>[];
  for (final e in v) {
    if (e is! Map) continue;
    final m = Map<String, dynamic>.from(e);
    final up = _parseTs(m['upload_em'] ?? m['uploadEm']);
    if (up == null) continue;
    out.add(
      AnexoLiminar(
        id: m['id']?.toString() ?? '',
        nome: m['nome']?.toString() ?? '',
        uploadEm: up,
        uploadPor: m['upload_por']?.toString() ?? m['uploadPor']?.toString() ?? '',
      ),
    );
  }
  return out;
}

/// Se [historico_json] vier vazio ou com itens sem data legível, gera ao menos o evento de cadastro.
List<HistoricoAlteracaoLiminar> _historicoOuSintese(Map<String, dynamic> row) {
  final parsed = _parseHistorico(row['historico_json']);
  if (parsed.isNotEmpty) return parsed;
  final id = row['id']?.toString() ?? '';
  final reg = _parseTs(row['registrado_em']);
  final dr = _parseTs(row['data_recebimento']);
  final q = reg ?? dr;
  if (q == null) return [];
  final sig = row['processo_sigadoc']?.toString().trim() ?? '';
  return [
    HistoricoAlteracaoLiminar(
      id: '${id}_sintese-cadastro',
      quando: q,
      usuario: row['registrante_nome']?.toString().trim() ?? '—',
      campo: 'cadastro',
      valorAnterior: '',
      valorNovo:
          'Cadastro inicial no SisLiminar (evento reconstruído a partir da data de registro quando o histórico em JSON veio vazio ou ilegível).',
      detalhes: [
        if (sig.isNotEmpty)
          HistoricoDetalheItem(rotulo: 'Protocolo administrativo (SES-PRO)', valor: sig),
      ],
    ),
  ];
}

/// Linha `public.liminares` → [Liminar].
Liminar liminarFromSupabaseRow(
  Map<String, dynamic> row, {
  List<String> pacientesTodosIdsOrdenados = const [],
  Map<String, PacienteClassificacaoEtariaVinculoLiminar>
      pacientesClassEtariaPorPacienteId = const {},
}) {
  final id = row['id']?.toString() ?? '';
  final assessorId = row['assessor_juridico_id']?.toString() ?? '';
  final rawTec = row['tecnico_responsavel_id']?.toString();

  final rawPacId = row['paciente_id']?.toString();

  return Liminar(
    id: id,
    processoSigadoc: row['processo_sigadoc']?.toString() ?? '',
    processoApenso: row['processo_apenso']?.toString(),
    processoInicial: row['processo_inicial']?.toString(),
    valorCausa: _parseNum(row['valor_causa']),
    nomePaciente: row['nome_paciente']?.toString() ?? '',
    cpfCns: row['cpf_cns']?.toString(),
    sexoPaciente: row['sexo_paciente']?.toString(),
    pacienteId: (rawPacId == null || rawPacId.isEmpty) ? null : rawPacId,
    representante: row['representante']?.toString(),
    componente: row['componente']?.toString(),
    especialidade: row['especialidade']?.toString() ?? '',
    procedimento: row['procedimento']?.toString() ?? '',
    prioridade: PrioridadeLiminar.fromDb(row['prioridade']?.toString()),
    prioridadeDpEstadual:
        PrioridadeDpEstadual.fromDb(row['prioridade_dp_estadual']?.toString()),
    prioridadeDpP0Horas: _parseDpP0Horas(row['prioridade_dp_p0_horas']),
    faixaEtaria: row['faixa_etaria']?.toString(),
    processoJudicial: row['processo_judicial']?.toString() ?? '',
    numeroOficio: _nullIfEmpty(row['numero_oficio']?.toString()),
    natureza: row['natureza']?.toString() ?? '',
    patrono: row['patrono']?.toString(),
    vara: row['vara']?.toString() ?? '',
    comarca: row['comarca']?.toString() ?? '',
    assessorJuridicoId: assessorId,
    assessorJuridicoNome: row['assessor_juridico_nome']?.toString() ?? '—',
    tecnicoResponsavelId: (rawTec == null || rawTec.isEmpty) ? null : rawTec,
    tecnicoResponsavelNome: row['tecnico_responsavel_nome']?.toString(),
    setorCompetente: row['setor_competente']?.toString(),
    setorCompetenteId: _uuidOuNull(row['setor_competente_id']),
    classificacaoStatus:
        ClassificacaoStatusProcesso.fromDb(row['classificacao_status']?.toString()),
    classificacaoSituacao:
        ClassificacaoSituacaoTipo.fromDb(row['classificacao_situacao']?.toString()),
    classificacaoSituacaoComplemento:
        row['classificacao_situacao_complemento']?.toString(),
    enviadaAssessorEm: _parseTs(row['enviada_assessor_em']),
    setorRecebeuEncaminhamentoEm:
        _parseTs(row['setor_recebeu_encaminhamento_em']),
    dataRecebimento: _parseTs(row['data_recebimento']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    meioRecebimento: row['meio_recebimento']?.toString() ?? '',
    situacaoGeral: SituacaoGeralLiminar.fromDb(row['situacao_geral']?.toString()),
    registradoEm: _parseTs(row['registrado_em']),
    registranteNome: row['registrante_nome']?.toString(),
    registranteMatricula: row['registrante_matricula']?.toString(),
    cadastranteUsuarioId: _uuidOuNull(row['created_by']),
    dataRecebimentoAssessor: _parseTs(row['data_recebimento_assessor']),
    prazoFinal: _parseTs(row['prazo_final']),
    documentoElaborado: row['documento_elaborado']?.toString(),
    dataEncaminhamentoSetor: _parseTs(row['data_encaminhamento_setor']),
    prazoDadoSetorDias: row['prazo_dado_setor_dias'] is int
        ? row['prazo_dado_setor_dias'] as int
        : int.tryParse(row['prazo_dado_setor_dias']?.toString() ?? ''),
    dataRetornoSetor: _parseTs(row['data_retorno_setor']),
    manifestacaoSetor: row['manifestacao_setor']?.toString(),
    status: StatusLiminar.fromDb(row['status']?.toString()),
    andamento: row['andamento']?.toString() ?? '',
    situacaoAtual: row['situacao_atual']?.toString() ?? '',
    categoriaRegistro:
        CategoriaRegistroLiminar.fromDb(row['categoria_registro']?.toString()),
    pacientesTodosIdsOrdenados: pacientesTodosIdsOrdenados.isEmpty
        ? (rawPacId != null && rawPacId.isNotEmpty ? [rawPacId] : <String>[])
        : pacientesTodosIdsOrdenados,
    pacientesClassEtariaPorPacienteId: pacientesClassEtariaPorPacienteId,
    dataProtocoloCumprimento: _parseTs(row['data_protocolo_cumprimento']),
    tipoCumprimento: row['tipo_cumprimento']?.toString(),
    numeroProtocolo: row['numero_protocolo']?.toString(),
    observacoesCumprimento: row['observacoes_cumprimento']?.toString(),
    dataManifestacaoAutos: _parseTs(row['data_manifestacao_autos']),
    protocoloRegistro: row['protocolo_registro']?.toString(),
    urgencia: row['urgencia'] == true,
    ligadaSecretarioSaudeMt: row['ligada_secretario_saude_mt'] == true,
    anexos: _parseAnexos(row['anexos_json']),
    historico: _historicoOuSintese(row),
    atendimentoItens: parseAtendimentoItensJson(row['atendimento_itens_json']),
    fluxoPastas: parseFluxoPastasJson(row['fluxo_pastas_json']),
    chatInterno: parseChatInternoJson(row['chat_interno_json']),
  );
}

List<Map<String, dynamic>> historicoToJsonList(List<HistoricoAlteracaoLiminar> list) {
  return list
      .map(
        (h) => <String, dynamic>{
          'id': h.id,
          'quando': h.quando.toIso8601String(),
          'usuario': h.usuario,
          if (h.usuarioMatricula != null && h.usuarioMatricula!.trim().isNotEmpty)
            'usuario_matricula': h.usuarioMatricula!.trim(),
          if (h.usuarioId != null && h.usuarioId!.trim().isNotEmpty)
            'usuario_id': h.usuarioId!.trim(),
          'campo': h.campo,
          'valor_anterior': h.valorAnterior,
          'valor_novo': h.valorNovo,
          if (h.detalhes.isNotEmpty)
            'detalhes': [
              for (final d in h.detalhes)
                <String, dynamic>{
                  'rotulo': d.rotulo,
                  'valor': d.valor,
                  if (d.retificacoes.isNotEmpty)
                    'retificacoes': [
                      for (final r in d.retificacoes)
                        <String, dynamic>{
                          'quando': r.quando.toIso8601String(),
                          'usuario': r.usuario,
                          if (r.usuarioMatricula != null &&
                              r.usuarioMatricula!.trim().isNotEmpty)
                            'usuario_matricula': r.usuarioMatricula!.trim(),
                          'valor': r.valor,
                        },
                    ],
                },
            ],
        },
      )
      .toList();
}

String? _nullIfEmpty(String? s) {
  if (s == null) return null;
  final t = s.trim();
  return t.isEmpty ? null : t;
}

String? _processoJudicialNormOuNull(String processoJudicial) {
  final d = digitosNumeroProcessoJudicial(processoJudicial.trim());
  return d.length == 20 ? d : null;
}

DateTime? _parseDateOnly(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return DateTime.utc(v.year, v.month, v.day);
  final p = DateTime.tryParse(v.toString());
  if (p == null) return null;
  return DateTime.utc(p.year, p.month, p.day);
}

/// Linha mínima para KPI (sexo / DN / faixa) — reduz payload quando não se precisa do cadastro completo.
LiminarPaciente liminarPacienteKpiLeanFromSupabaseRow(Map<String, dynamic> row) {
  return LiminarPaciente(
    id: row['id']?.toString() ?? '',
    nomeCompleto: '',
    sexo: row['sexo']?.toString() ?? '',
    dataNascimento: _parseDateOnly(row['data_nascimento']),
    faixaEtariaCadastroSemDn:
        FaixaEtariaLiminar.fromDb(row['faixa_etaria_cadastro']?.toString()),
  );
}

LiminarPaciente liminarPacienteFromSupabaseRow(Map<String, dynamic> row) {
  var cpfD = row['cpf_digitos']?.toString();
  var cnsD = row['cns_digitos']?.toString();
  final legacy = row['documento_digitos']?.toString();
  if ((cpfD == null || cpfD.isEmpty) && legacy != null && legacy.length == 11) {
    cpfD = legacy;
  }
  if ((cnsD == null || cnsD.isEmpty) && legacy != null && legacy.length == 15) {
    cnsD = legacy;
  }
  final legado = row['cpf_cns']?.toString();
  return LiminarPaciente(
    id: row['id']?.toString() ?? '',
    nomeCompleto: row['nome_completo']?.toString() ?? '',
    cpfDigitos: (cpfD != null && cpfD.isNotEmpty) ? cpfD : null,
    cnsDigitos: (cnsD != null && cnsD.isNotEmpty) ? cnsD : null,
    cpfCns: legendaCpfCnsPaciente(
      cpfDigitos: cpfD,
      cnsDigitos: cnsD,
      legadoCpfCns: legado,
    ),
    sexo: row['sexo']?.toString() ?? 'F',
    dataNascimento: _parseDateOnly(row['data_nascimento']),
    faixaEtariaCadastroSemDn: FaixaEtariaLiminar.fromDb(row['faixa_etaria_cadastro']?.toString()),
    atualizadoEm: _parseTs(row['updated_at']),
  );
}

/// Monta o payload de `INSERT` em `public.liminares`.
Map<String, dynamic> liminarCadastroToInsertRow(
  LiminarCadastroDto dto, {
  required DateTime? prazoFinal,
  required String historicoAutorNome,
  String? createdByUuid,
  required String pacienteId,
  required String nomePaciente,
  required String sexoPaciente,
  String? cpfCns,
  required String protocoloRegistro,
}) {
  final agoraMs = DateTime.now().millisecondsSinceEpoch;
  final agoraHist = DateTime.fromMillisecondsSinceEpoch(agoraMs, isUtc: true).toIso8601String();
  final nomePacTrim = nomePaciente.trim();
  final detCad = historicoDetalhesSnapshotCadastroDto(
    dto,
    prazoFinal: prazoFinal,
    nomePaciente: nomePacTrim,
  );
  final matHist = dto.registranteMatricula.trim();
  final pre = dto.categoriaRegistro == CategoriaRegistroLiminar.preliminar;
  final textoCadastro = pre
      ? 'Cadastro Sobrestado (pré-liminar) no SisLiminar'
      : 'Liminar cadastrada no SisLiminar';
  final hist = <Map<String, dynamic>>[
    {
      'id': 'h-$agoraMs',
      'quando': agoraHist,
      'usuario': historicoAutorNome,
      if (matHist.isNotEmpty) 'usuario_matricula': matHist,
      'campo': 'cadastro',
      'valor_anterior': '',
      'valor_novo': textoCadastro,
      'detalhes': [
        for (final d in detCad) {'rotulo': d.rotulo, 'valor': d.valor},
      ],
    },
    if (dto.notificarAssessorParaInicioFluxo && !pre)
      {
        'id': 'h-${agoraMs + 1}-env',
        'quando': agoraHist,
        'usuario': historicoAutorNome,
        if (matHist.isNotEmpty) 'usuario_matricula': matHist,
        'campo': 'fluxo.envio_assessor',
        'valor_anterior': '—',
        'valor_novo':
            'Envio ao assessor jurídico registrado (início do fluxo até o setor competente)',
      },
  ];
  final aid = _nullIfEmpty(dto.assessorJuridicoId);
  final nomePac = nomePaciente.trim();
  final cpfRow = _nullIfEmpty(cpfCns);
  final resEsp = resumoEspecialidadesColuna(dto.atendimentoItens).trim();
  final resProc = resumoProcedimentosColuna(dto.atendimentoItens).trim();
  final pastasCad = pastasAssessoramentoParaCadastroDto(dto);
  final trilhasIni = trilhasIniciaisParaPastas(pastasCad, dto.registradoEm);
  aplicarDirecionamentoAssessoresPastasCadastro(trilhasIni, dto);
  final row = <String, dynamic>{
    'processo_sigadoc': _nullIfEmpty(dto.processoSigadoc.trim()),
    'processo_apenso': _nullIfEmpty(dto.processoApenso),
    'processo_inicial': _nullIfEmpty(dto.processoInicial),
    'valor_causa': dto.valorCausa,
    'nome_paciente': nomePac,
    'cpf_cns': cpfRow,
    'sexo_paciente': sexoPaciente,
    'representante': _nullIfEmpty(dto.representante),
       'componente': _nullIfEmpty(dto.componente),
    'especialidade': resEsp.isEmpty ? '—' : resEsp,
    'procedimento': resProc.isEmpty ? '—' : resProc,
    'atendimento_itens_json': atendimentoItensToJson(dto.atendimentoItens),
    'prioridade': dto.prioridade.dbValue,
    'prioridade_dp_estadual': dto.prioridadeDpEstadual.dbValue,
    if (dto.prioridadeDpEstadual == PrioridadeDpEstadual.p0 &&
        dto.prioridadeDpP0Horas != null)
      'prioridade_dp_p0_horas': dto.prioridadeDpP0Horas,
    if (dto.prioridadeDpEstadual != PrioridadeDpEstadual.p0)
      'prioridade_dp_p0_horas': null,
    'faixa_etaria': dto.faixaEtaria.trim(),
    'processo_judicial': dto.processoJudicial.trim(),
    'processo_judicial_norm': _processoJudicialNormOuNull(dto.processoJudicial),
    'numero_oficio': _nullIfEmpty(dto.numeroOficio.trim()),
    'natureza': dto.natureza.dbValue,
    'patrono': _nullIfEmpty(dto.patrono),
    'vara': dto.vara.trim(),
    'comarca': dto.comarca.trim(),
    'assessor_juridico_id': aid,
    'assessor_juridico_nome':
        dto.assessorJuridicoNome.trim().isEmpty ? '—' : dto.assessorJuridicoNome.trim(),
    'setor_competente': _nullIfEmpty(dto.setorCompetente),
    'setor_competente_id': _uuidOuNull(dto.setorCompetenteId),
    'classificacao_status': pre
        ? ClassificacaoStatusProcesso.sobrestado.dbValue
        : ClassificacaoStatusProcesso.atendimentoInicialPrestado.dbValue,
    'classificacao_situacao': dto.classificacaoSituacao?.dbValue,
    'classificacao_situacao_complemento':
        _nullIfEmpty(dto.classificacaoSituacaoComplemento),
    'data_recebimento': dto.dataRecebimento.toUtc().toIso8601String(),
    'meio_recebimento': dto.meioRecebimento.trim(),
    'situacao_geral': situacaoGeralAgregadaDasPastas(trilhasIni).dbValue,
    if (dto.notificarAssessorParaInicioFluxo)
      'enviada_assessor_em': DateTime.now().toUtc().toIso8601String(),
    'registrado_em': dto.registradoEm.toUtc().toIso8601String(),
    'registrante_nome': dto.registranteNome.trim(),
    'registrante_matricula': dto.registranteMatricula.trim(),
    'protocolo_registro': protocoloRegistro.trim(),
    if (prazoFinal != null) 'prazo_final': prazoFinal.toUtc().toIso8601String(),
    'status': StatusLiminar.aCumprir.dbValue,
    'andamento': pre ? 'Sobrestada (cadastro inicial)' : 'Cadastrada no sistema',
    'situacao_atual': pre
        ? 'Sobrestada — pendente complementação judicial (prazo/prioridades)'
        : 'Aguardando análise e distribuição',
    'urgencia': dto.urgencia,
    'ligada_secretario_saude_mt': pre ? false : dto.ligadaSecretarioSaudeMt,
    'anexos_json': <dynamic>[],
    'historico_json': hist,
    'fluxo_pastas_json': fluxoPastasToJsonList(trilhasIni),
    'chat_interno_json': <dynamic>[],
    'categoria_registro': dto.categoriaRegistro.dbValue,
  };
  final cb = _nullIfEmpty(createdByUuid);
  if (cb != null) row['created_by'] = cb;
  row['paciente_id'] = pacienteId;
  return row;
}

/// Payload de `UPDATE` em `public.liminares` (edição de cadastro; não altera protocolo nem dados do registro original).
Map<String, dynamic> liminarCadastroToUpdateRow(
  LiminarCadastroDto dto, {
  required DateTime? prazoFinal,
  required LiminarPaciente pac,
  String? nomePacienteLista,
  required List<LiminarTrilhaPasta> fluxoPastas,
  required List<HistoricoAlteracaoLiminar> historico,
}) {
  final aid = _nullIfEmpty(dto.assessorJuridicoId);
  final nomePac = (nomePacienteLista ?? pac.nomeCompleto).trim();
  final cpfRow = _nullIfEmpty(
    legendaCpfCnsPaciente(
      cpfDigitos: pac.cpfDigitos,
      cnsDigitos: pac.cnsDigitos,
      legadoCpfCns: pac.cpfCns,
    ),
  );
  final resEsp = resumoEspecialidadesColuna(dto.atendimentoItens).trim();
  final resProc = resumoProcedimentosColuna(dto.atendimentoItens).trim();
  return <String, dynamic>{
    'processo_sigadoc': _nullIfEmpty(dto.processoSigadoc.trim()),
    'processo_apenso': _nullIfEmpty(dto.processoApenso),
    'processo_inicial': _nullIfEmpty(dto.processoInicial),
    'valor_causa': dto.valorCausa,
    'nome_paciente': nomePac,
    'cpf_cns': cpfRow,
    'sexo_paciente': pac.sexo,
    'representante': _nullIfEmpty(dto.representante),
    'componente': _nullIfEmpty(dto.componente),
    'especialidade': resEsp.isEmpty ? '—' : resEsp,
    'procedimento': resProc.isEmpty ? '—' : resProc,
    'atendimento_itens_json': atendimentoItensToJson(dto.atendimentoItens),
    'prioridade': dto.prioridade.dbValue,
    'prioridade_dp_estadual': dto.prioridadeDpEstadual.dbValue,
    if (dto.prioridadeDpEstadual == PrioridadeDpEstadual.p0 &&
        dto.prioridadeDpP0Horas != null)
      'prioridade_dp_p0_horas': dto.prioridadeDpP0Horas,
    if (dto.prioridadeDpEstadual != PrioridadeDpEstadual.p0)
      'prioridade_dp_p0_horas': null,
    'faixa_etaria': dto.faixaEtaria.trim(),
    'processo_judicial': dto.processoJudicial.trim(),
    'processo_judicial_norm': _processoJudicialNormOuNull(dto.processoJudicial),
    'numero_oficio': _nullIfEmpty(dto.numeroOficio.trim()),
    'natureza': dto.natureza.dbValue,
    'patrono': _nullIfEmpty(dto.patrono),
    'vara': dto.vara.trim(),
    'comarca': dto.comarca.trim(),
    'assessor_juridico_id': aid,
    'assessor_juridico_nome': dto.assessorJuridicoNome.trim().isEmpty
        ? '—'
        : dto.assessorJuridicoNome.trim(),
    'setor_competente': _nullIfEmpty(dto.setorCompetente),
    'setor_competente_id': _uuidOuNull(dto.setorCompetenteId),
    'classificacao_situacao': dto.classificacaoSituacao?.dbValue,
    'classificacao_situacao_complemento':
        _nullIfEmpty(dto.classificacaoSituacaoComplemento),
    'data_recebimento': dto.dataRecebimento.toUtc().toIso8601String(),
    'meio_recebimento': dto.meioRecebimento.trim(),
    'situacao_geral': situacaoGeralAgregadaDasPastas(fluxoPastas).dbValue,
    if (prazoFinal != null) 'prazo_final': prazoFinal.toUtc().toIso8601String(),
    'urgencia': dto.urgencia,
    'ligada_secretario_saude_mt': dto.categoriaRegistro == CategoriaRegistroLiminar.preliminar
        ? false
        : dto.ligadaSecretarioSaudeMt,
    'fluxo_pastas_json': fluxoPastasToJsonList(fluxoPastas),
    'historico_json': historicoToJsonList(historico),
    'paciente_id': pac.id,
    'categoria_registro': dto.categoriaRegistro.dbValue,
    'classificacao_status':
        dto.categoriaRegistro == CategoriaRegistroLiminar.preliminar
            ? ClassificacaoStatusProcesso.sobrestado.dbValue
            : ClassificacaoStatusProcesso.atendimentoInicialPrestado.dbValue,
  };
}

AlertaLiminar alertaFromSupabaseRow(Map<String, dynamic> row) {
  final criado = _parseTs(row['created_at']) ?? DateTime.now();
  return AlertaLiminar(
    id: row['id']?.toString() ?? '',
    tipoBadge: row['tipo_badge']?.toString() ?? '',
    titulo: row['titulo']?.toString() ?? '',
    mensagem: row['mensagem']?.toString() ?? '',
    criadoEm: criado,
    lido: row['lido'] == true,
    liminarId: row['liminar_id']?.toString(),
    destinatarioUsuarioId: row['usuario_destino_id']?.toString(),
  );
}
