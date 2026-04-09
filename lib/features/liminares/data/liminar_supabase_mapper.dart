import '../domain/liminar_models.dart';

DateTime? _parseTs(dynamic v) {
  if (v == null) return null;
  if (v is String) return DateTime.tryParse(v);
  return null;
}

double? _parseNum(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

List<HistoricoAlteracaoLiminar> _parseHistorico(dynamic v) {
  if (v == null) return [];
  if (v is! List) return [];
  final out = <HistoricoAlteracaoLiminar>[];
  for (final e in v) {
    if (e is! Map) continue;
    final m = Map<String, dynamic>.from(e);
    final id = m['id']?.toString() ?? '';
    final q = _parseTs(m['quando']);
    if (q == null) continue;
    out.add(
      HistoricoAlteracaoLiminar(
        id: id,
        quando: q,
        usuario: m['usuario']?.toString() ?? '',
        campo: m['campo']?.toString() ?? '',
        valorAnterior: m['valor_anterior']?.toString() ?? m['valorAnterior']?.toString() ?? '',
        valorNovo: m['valor_novo']?.toString() ?? m['valorNovo']?.toString() ?? '',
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

/// Linha `public.liminares` → [Liminar].
Liminar liminarFromSupabaseRow(Map<String, dynamic> row) {
  final id = row['id']?.toString() ?? '';
  final assessorId = row['assessor_juridico_id']?.toString() ?? '';
  final rawTec = row['tecnico_responsavel_id']?.toString();

  return Liminar(
    id: id,
    processoSigadoc: row['processo_sigadoc']?.toString() ?? '',
    processoApenso: row['processo_apenso']?.toString(),
    valorCausa: _parseNum(row['valor_causa']),
    nomePaciente: row['nome_paciente']?.toString() ?? '',
    cpfCns: row['cpf_cns']?.toString(),
    representante: row['representante']?.toString(),
    componente: row['componente']?.toString(),
    especialidade: row['especialidade']?.toString() ?? '',
    procedimento: row['procedimento']?.toString() ?? '',
    prioridade: PrioridadeLiminar.fromDb(row['prioridade']?.toString()),
    faixaEtaria: row['faixa_etaria']?.toString(),
    processoJudicial: row['processo_judicial']?.toString() ?? '',
    natureza: row['natureza']?.toString() ?? '',
    patrono: row['patrono']?.toString(),
    vara: row['vara']?.toString() ?? '',
    comarca: row['comarca']?.toString() ?? '',
    assessorJuridicoId: assessorId,
    assessorJuridicoNome: row['assessor_juridico_nome']?.toString() ?? '—',
    tecnicoResponsavelId: (rawTec == null || rawTec.isEmpty) ? null : rawTec,
    tecnicoResponsavelNome: row['tecnico_responsavel_nome']?.toString(),
    setorCompetente: row['setor_competente']?.toString(),
    dataRecebimento: _parseTs(row['data_recebimento']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    meioRecebimento: row['meio_recebimento']?.toString() ?? '',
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
    dataProtocoloCumprimento: _parseTs(row['data_protocolo_cumprimento']),
    tipoCumprimento: row['tipo_cumprimento']?.toString(),
    numeroProtocolo: row['numero_protocolo']?.toString(),
    observacoesCumprimento: row['observacoes_cumprimento']?.toString(),
    dataManifestacaoAutos: _parseTs(row['data_manifestacao_autos']),
    urgencia: row['urgencia'] == true,
    anexos: _parseAnexos(row['anexos_json']),
    historico: _parseHistorico(row['historico_json']),
  );
}

List<Map<String, dynamic>> historicoToJsonList(List<HistoricoAlteracaoLiminar> list) {
  return list
      .map(
        (h) => <String, dynamic>{
          'id': h.id,
          'quando': h.quando.toIso8601String(),
          'usuario': h.usuario,
          'campo': h.campo,
          'valor_anterior': h.valorAnterior,
          'valor_novo': h.valorNovo,
        },
      )
      .toList();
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
  );
}
