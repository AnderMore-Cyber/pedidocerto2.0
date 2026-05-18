import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/gestao_projetos_models.dart';

bool _prioridadePortfolioColunasAusentes(Object e) {
  if (e is! PostgrestException) return false;
  if (e.code != 'PGRST204') return false;
  final msg = e.message.toLowerCase();
  return msg.contains('projeto_estrategico') ||
      msg.contains('gut_gravidade') ||
      msg.contains('gut_urgencia') ||
      msg.contains('gut_tendencia');
}

bool _projectsArchiveColumnsAusentes(Object e) {
  if (e is! PostgrestException) return false;
  if (e.code != 'PGRST204') return false;
  final msg = e.message.toLowerCase();
  return msg.contains('archived_at') ||
      msg.contains('archived_by_user_id') ||
      msg.contains('archived_by_nome');
}

List<ProjectModel> _filtrarProjetosArquivamento(
  Iterable<ProjectModel> rows,
  ProjetoArquivamentoFiltro arquivamento,
) {
  var list =
      rows.where((p) => p.deletedAt == null).toList();
  switch (arquivamento) {
    case ProjetoArquivamentoFiltro.apenasAtivos:
      return list.where((p) => p.archivedAt == null).toList();
    case ProjetoArquivamentoFiltro.apenasArquivados:
      return list.where((p) => p.archivedAt != null).toList();
    case ProjetoArquivamentoFiltro.todos:
      return list;
  }
}

/// Acesso aos dados do módulo (Supabase). Uma consulta aninhada monta a árvore.
class GestaoProjetosRepository {
  GestaoProjetosRepository([SupabaseClient? client])
      : _c = client ?? Supabase.instance.client;

  final SupabaseClient _c;

  static const _selTree = '''
    *,
    project_risks ( * ),
    project_areas (
      *,
      teams ( id, nome ),
      resp_area:usuarios!project_areas_responsavel_id_fkey ( id, nome ),
      project_demands!project_demands_area_id_fkey (
        *,
        resp_demanda:usuarios!project_demands_responsavel_id_fkey ( id, nome ),
        resp_aprovacao:usuarios!project_demands_responsavel_aprovacao_id_fkey ( id, nome ),
        tasks!tasks_demand_id_fkey (
          *,
          resp_task:usuarios!tasks_responsavel_id_fkey ( id, nome ),
          task_checklist_items ( * )
        )
      )
    )
  ''';

  /// Projetos não excluídos (soft delete); sem filtro quando coluna [deleted_at] não existir no JSON.
  Future<List<ProjectTree>> carregarArvoreCompleta() async {
    final res = await _c
        .from('projects')
        .select(_selTree)
        .order('data_inicio', ascending: true);
    final list = res as List<dynamic>;
    final out = <ProjectTree>[];
    for (final e in list) {
      final m = Map<String, dynamic>.from(e as Map);
      if (m['deleted_at'] != null) continue;
      if (m['archived_at'] != null) continue;
      out.add(_parseProjectTree(m));
    }
    return out;
  }

  ProjectTree _parseProjectTree(Map<String, dynamic> json) {
    final project = ProjectModel.fromJson(json);
    final rawRisks = json['project_risks'];
    final riscosMatriz = <ProjectRiscoMatrizModel>[];
    if (rawRisks is List) {
      for (final r in rawRisks) {
        if (r is! Map) continue;
        riscosMatriz.add(
            ProjectRiscoMatrizModel.fromJson(Map<String, dynamic>.from(r)));
      }
    }
    riscosMatriz
        .sort((a, b) => a.descricaoDoRisco.compareTo(b.descricaoDoRisco));
    final rawAreas = json['project_areas'];
    final areas = <ProjectAreaTree>[];
    if (rawAreas is List) {
      for (final a in rawAreas) {
        if (a is! Map) continue;
        final am = Map<String, dynamic>.from(a);
        final area = ProjectAreaModel.fromJson(am);
        final rawDemands = am['project_demands'];
        final demands = <ProjectDemandTree>[];
        if (rawDemands is List) {
          for (final d in rawDemands) {
            if (d is! Map) continue;
            final dm = Map<String, dynamic>.from(d);
            final demand = ProjectDemandModel.fromJson(dm);
            final rawTasks = dm['tasks'];
            final tasks = <TaskProjetoModel>[];
            if (rawTasks is List) {
              for (final t in rawTasks) {
                if (t is! Map) continue;
                tasks.add(
                    TaskProjetoModel.fromJson(Map<String, dynamic>.from(t)));
              }
            }
            tasks.sort((a, b) => a.dataInicio.compareTo(b.dataInicio));
            demands.add(ProjectDemandTree(demand: demand, tasks: tasks));
          }
        }
        demands
            .sort((a, b) => a.demand.dataInicio.compareTo(b.demand.dataInicio));
        areas.add(ProjectAreaTree(area: area, demands: demands));
      }
    }
    areas.sort((a, b) => a.area.dataInicio.compareTo(b.area.dataInicio));
    return ProjectTree(
      project: project,
      areas: areas,
      riscosMatriz: riscosMatriz,
    );
  }

  Future<ProjectModel?> getProjetoPorId(String id) async {
    final row = await _c.from('projects').select().eq('id', id).maybeSingle();
    if (row == null) return null;
    return ProjectModel.fromJson(Map<String, dynamic>.from(row));
  }

  /// Listagem com filtros (colunas novas exigem migration aplicada).
  Future<List<ProjectModel>> listarProjetos({
    String? tipoProjeto,
    StatusProjetoPublico? status,
    String? gerenteId,
    String? buscaNome,
    String? createdBy,
    String? projectId,
    bool? projetoEstrategico,
    bool? planoSimples,
    ProjetoArquivamentoFiltro arquivamento = ProjetoArquivamentoFiltro.apenasAtivos,
  }) async {
    dynamic montarQuery() {
      dynamic q = _c.from('projects').select();
      if (status != null) {
        q = q.eq('status', status.dbValue);
      }
      if (createdBy != null && createdBy.isNotEmpty) {
        q = q.eq('created_by', createdBy);
      }
      if (gerenteId != null && gerenteId.isNotEmpty) {
        q = q.eq('gerente_projeto_id', gerenteId);
      }
      if (tipoProjeto != null && tipoProjeto.isNotEmpty) {
        q = q.eq('tipo_projeto', tipoProjeto);
      }
      if (buscaNome != null && buscaNome.trim().isNotEmpty) {
        q = q.ilike('nome', '%${buscaNome.trim()}%');
      }
      if (projectId != null && projectId.trim().isNotEmpty) {
        q = q.eq('id', projectId.trim());
      }
      if (projetoEstrategico != null) {
        q = q.eq('projeto_estrategico', projetoEstrategico);
      }
      if (planoSimples != null) {
        q = q.eq('plano_simples', planoSimples);
      }
      if (arquivamento == ProjetoArquivamentoFiltro.apenasAtivos) {
        q = q.isFilter('archived_at', null);
      } else if (arquivamento == ProjetoArquivamentoFiltro.apenasArquivados) {
        q = q.not('archived_at', 'is', null);
      }
      return q;
    }

    List<ProjectModel> mapear(dynamic res) {
      final list = res as List<dynamic>;
      return list
          .map((e) =>
              ProjectModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }

    try {
      final res = await montarQuery().order('data_inicio', ascending: false);
      return _filtrarProjetosArquivamento(mapear(res), ProjetoArquivamentoFiltro.todos);
    } catch (e) {
      if (!_projectsArchiveColumnsAusentes(e)) rethrow;
      dynamic q = _c.from('projects').select();
      if (status != null) q = q.eq('status', status.dbValue);
      if (createdBy != null && createdBy.isNotEmpty) {
        q = q.eq('created_by', createdBy);
      }
      if (gerenteId != null && gerenteId.isNotEmpty) {
        q = q.eq('gerente_projeto_id', gerenteId);
      }
      if (tipoProjeto != null && tipoProjeto.isNotEmpty) {
        q = q.eq('tipo_projeto', tipoProjeto);
      }
      if (buscaNome != null && buscaNome.trim().isNotEmpty) {
        q = q.ilike('nome', '%${buscaNome.trim()}%');
      }
      if (projectId != null && projectId.trim().isNotEmpty) {
        q = q.eq('id', projectId.trim());
      }
      if (projetoEstrategico != null) {
        q = q.eq('projeto_estrategico', projetoEstrategico);
      }
      if (planoSimples != null) {
        q = q.eq('plano_simples', planoSimples);
      }
      final res = await q.order('data_inicio', ascending: false);
      return _filtrarProjetosArquivamento(mapear(res), arquivamento);
    }
  }

  /// Arquivamento operacional (Alta Gestão): oculta do painel até desarquivar.
  Future<void> arquivarProjeto({
    required String projectId,
    required String usuarioId,
    required String usuarioNome,
  }) async {
    final nome = usuarioNome.trim();
    await _c.from('projects').update({
      'archived_at': DateTime.now().toUtc().toIso8601String(),
      'archived_by_user_id': usuarioId,
      'archived_by_nome': nome.isEmpty ? null : nome,
    }).eq('id', projectId);
  }

  Future<void> desarquivarProjeto(String projectId) async {
    await _c.from('projects').update({
      'archived_at': null,
      'archived_by_user_id': null,
      'archived_by_nome': null,
    }).eq('id', projectId);
  }

  /// Rascunhos que o usuário pode retomar: criador do TAP, [gerente_projeto_id],
  /// [patrocinador_id] ou vínculo em [project_team_members] (RACI).
  Future<List<ProjectModel>> listarRascunhosAcessiveisUsuario(
      String usuarioId) async {
    if (usuarioId.isEmpty) return [];
    final byId = <String, ProjectModel>{};
    void addAll(Iterable<ProjectModel> list) {
      for (final p in list) {
        if (p.deletedAt == null && p.archivedAt == null) byId[p.id] = p;
      }
    }

    addAll(await listarProjetos(
      status: StatusProjetoPublico.rascunho,
      createdBy: usuarioId,
    ));
    addAll(await listarProjetos(
      status: StatusProjetoPublico.rascunho,
      gerenteId: usuarioId,
    ));

    try {
      final resPat = await _c
          .from('projects')
          .select()
          .eq('status', StatusProjetoPublico.rascunho.dbValue)
          .eq('patrocinador_id', usuarioId);
      final list = resPat as List<dynamic>;
      addAll(list.map(
          (e) => ProjectModel.fromJson(Map<String, dynamic>.from(e as Map))));
    } catch (_) {}

    try {
      final memRes = await _c
          .from('project_team_members')
          .select('project_id')
          .eq('usuario_id', usuarioId);
      final ids = <String>{};
      for (final row in memRes as List<dynamic>) {
        if (row is! Map) continue;
        final id = row['project_id'] as String?;
        if (id != null && id.isNotEmpty) ids.add(id);
      }
      if (ids.isNotEmpty) {
        final resProj = await _c
            .from('projects')
            .select()
            .eq('status', StatusProjetoPublico.rascunho.dbValue)
            .inFilter('id', ids.toList());
        final list = resProj as List<dynamic>;
        addAll(list.map(
            (e) => ProjectModel.fromJson(Map<String, dynamic>.from(e as Map))));
      }
    } catch (_) {}

    final out = byId.values.toList()
      ..sort((a, b) => b.dataInicio.compareTo(a.dataInicio));
    return out;
  }

  /// Cria projeto. Se o banco ainda não tiver as colunas de prioridade/GUT, grava sem elas
  /// e retorna [prioridadeGravada] == false (rode a migration SQL no Supabase).
  Future<({String id, bool prioridadeGravada})> criarProjeto(
      ProjectModel p) async {
    try {
      final row = await _c
          .from('projects')
          .insert(p.toJsonInsert())
          .select('id')
          .single();
      return (id: row['id'] as String, prioridadeGravada: true);
    } catch (e) {
      if (_prioridadePortfolioColunasAusentes(e)) {
        final row = await _c
            .from('projects')
            .insert(p.toJsonInsert(includePrioridadePortfolio: false))
            .select('id')
            .single();
        return (id: row['id'] as String, prioridadeGravada: false);
      }
      rethrow;
    }
  }

  /// Atualiza projeto. Retorna [false] se salvou sem prioridade/GUT (colunas ausentes no PostgREST).
  Future<bool> atualizarProjeto(ProjectModel p) async {
    try {
      await _c.from('projects').update(p.toJsonUpdate()).eq('id', p.id);
      return true;
    } catch (e) {
      if (_prioridadePortfolioColunasAusentes(e)) {
        await _c
            .from('projects')
            .update(p.toJsonUpdate(includePrioridadePortfolio: false))
            .eq('id', p.id);
        return false;
      }
      rethrow;
    }
  }

  Future<void> excluirProjetoSoft(String projectId) async {
    await _c.from('projects').update({
      'deleted_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', projectId);
  }

  Future<List<ProjectTeamMemberModel>> listarEquipeProjeto(
      String projectId) async {
    try {
      final res = await _c
          .from('project_team_members')
          .select('*, usuarios(nome, email, cargo)')
          .eq('project_id', projectId)
          .order('papel');
      final list = res as List<dynamic>;
      return list
          .map((e) => ProjectTeamMemberModel.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      final res = await _c
          .from('project_team_members')
          .select()
          .eq('project_id', projectId)
          .order('papel');
      final list = res as List<dynamic>;
      return list
          .map((e) => ProjectTeamMemberModel.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList();
    }
  }

  Future<String> adicionarMembroProjeto(ProjectTeamMemberModel m) async {
    final row = await _c
        .from('project_team_members')
        .insert(m.toJsonInsert())
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> atualizarMembroProjeto(ProjectTeamMemberModel m) async {
    await _c
        .from('project_team_members')
        .update(m.toJsonUpdate())
        .eq('id', m.id);
  }

  Future<void> removerMembroProjeto(String membroId) async {
    await _c.from('project_team_members').delete().eq('id', membroId);
  }

  Future<String> criarArea(ProjectAreaModel a) async {
    final row = await _c
        .from('project_areas')
        .insert(a.toJsonInsert())
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<String> criarDemanda(ProjectDemandModel d) async {
    final row = await _c
        .from('project_demands')
        .insert(d.toJsonInsert())
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> atualizarArea(ProjectAreaModel a) async {
    String? nz(String? s) {
      if (s == null) return null;
      final x = s.trim();
      return x.isEmpty ? null : x;
    }

    await _c.from('project_areas').update({
      'team_id': a.teamId,
      'nome': a.nome,
      'data_inicio': a.dataInicio.toIso8601String().split('T').first,
      'data_fim': a.dataFim.toIso8601String().split('T').first,
      'responsavel_id': a.responsavelId,
      'depends_on_demand_id': a.dependsOnDemandId,
      'marco_de_conclusao': a.marcoDeConclusao,
      'incluido_alta_gestao': a.incluidoAltaGestao,
      'arquivado_at': a.arquivadoAt?.toUtc().toIso8601String(),
      'justificativa': nz(a.justificativa),
      'objetivos': nz(a.objetivos),
      'escopo_inclui': nz(a.escopoInclui),
      'escopo_exclui': nz(a.escopoExclui),
      'alinhamento_estrategico': nz(a.alinhamentoEstrategico),
    }).eq('id', a.id);
  }

  /// Move a entrega (demanda) para outra etapa (área) do mesmo projeto.
  Future<void> moverEntregaParaEtapa({
    required String projectId,
    required String actorId,
    required ProjectDemandModel demand,
    required String areaIdNova,
    required String nomeEtapaAnterior,
    required String nomeEtapaNova,
  }) async {
    if (demand.areaId == areaIdNova) return;
    await _c.from('project_demands').update({
      'area_id': areaIdNova,
    }).eq('id', demand.id);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'mover_entrega_etapa',
      entidadeTipo: 'demand',
      entidadeId: demand.id,
      detalhe: {
        'nome': demand.nome,
        'area_id_anterior': demand.areaId,
        'area_id_nova': areaIdNova,
        'etapa_anterior': nomeEtapaAnterior,
        'etapa_nova': nomeEtapaNova,
      },
    );
  }

  Future<void> atualizarDemanda(ProjectDemandModel d) async {
    await _c.from('project_demands').update({
      'nome': d.nome,
      'area_id': d.areaId,
      if (d.descricao != null) 'descricao': d.descricao,
      'tipo_rito': d.tipoRito.dbValue,
      'data_inicio': d.dataInicio.toIso8601String().split('T').first,
      'data_fim': d.dataFim.toIso8601String().split('T').first,
      'responsavel_id': d.responsavelId,
      'criterios_de_aceite':
          d.criteriosDeAceite == null || d.criteriosDeAceite!.trim().isEmpty
              ? null
              : d.criteriosDeAceite!.trim(),
      'responsavel_aprovacao_id': d.responsavelAprovacaoId,
      'data_limite': d.dataLimite == null
          ? null
          : '${d.dataLimite!.year}-${d.dataLimite!.month.toString().padLeft(2, '0')}-${d.dataLimite!.day.toString().padLeft(2, '0')}',
      'risco_vinculado_id': d.riscoVinculadoId,
      'depends_on_demand_id': d.dependsOnDemandId,
      'incluido_alta_gestao': d.incluidoAltaGestao,
      'arquivado_at': d.arquivadoAt?.toUtc().toIso8601String(),
    }).eq('id', d.id);
  }

  Future<String> criarTarefa(TaskProjetoModel t) async {
    final row =
        await _c.from('tasks').insert(t.toJsonInsert()).select('id').single();
    return row['id'] as String;
  }

  Future<void> atualizarTarefa(TaskProjetoModel t) async {
    String? nz(String? s) {
      if (s == null) return null;
      final x = s.trim();
      return x.isEmpty ? null : x;
    }

    await _c.from('tasks').update({
      'titulo': t.titulo,
      if (t.descricao != null) 'descricao': t.descricao,
      'por_que': nz(t.porQue),
      'onde': nz(t.onde),
      'como': nz(t.como),
      'quanto': t.quanto,
      'estimativa_esforco': nz(t.estimativaEsforco),
      'tem_impedimento': t.temImpedimento,
      'impedimento_texto': nz(t.impedimentoTexto),
      'status': t.status.dbValue,
      'data_inicio': t.dataInicio.toIso8601String().split('T').first,
      'data_fim': t.dataFim.toIso8601String().split('T').first,
      'responsavel_id': t.responsavelId,
      'depends_on_demand_id': t.dependsOnDemandId,
      'incluido_alta_gestao': t.incluidoAltaGestao,
      'arquivado_at': t.arquivadoAt?.toUtc().toIso8601String(),
    }).eq('id', t.id);
  }

  Future<String> criarRiscoMatriz(ProjectRiscoMatrizModel r) async {
    final row = await _c
        .from('project_risks')
        .insert(r.toJsonInsert())
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> atualizarRiscoMatriz(ProjectRiscoMatrizModel r) async {
    await _c.from('project_risks').update(r.toJsonUpdate()).eq('id', r.id);
  }

  Future<void> excluirRiscoMatriz(String riscoId) async {
    await _c.from('project_risks').delete().eq('id', riscoId);
  }

  /// TAP em [rascunho] → [em_analise] (trilha de envio).
  Future<void> enviarTapParaAnalise(String projectId) async {
    await _c.from('projects').update({
      'status': StatusProjetoPublico.emAnalise.dbValue,
      'tap_enviado_em': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', projectId);
  }

  /// Aprovação do TAP [em_analise] → projeto [em_execucao] (patrocinador, admin ou time **Alta Gestão**).
  Future<void> aprovarTapIniciarExecucao(
      String projectId, String aprovadorUsuarioId) async {
    await _c.from('projects').update({
      'status': StatusProjetoPublico.emExecucao.dbValue,
      'tap_aprovado_em': DateTime.now().toUtc().toIso8601String(),
      'tap_aprovado_por': aprovadorUsuarioId,
    }).eq('id', projectId);
  }

  /// Devolve TAP de [em_analise] para [rascunho] (ex.: reprovação pela Alta Gestão).
  Future<void> devolverTapAoRascunho(String projectId) async {
    await _c
        .from('projects')
        .update({
          'status': StatusProjetoPublico.rascunho.dbValue,
          'tap_enviado_em': null,
        })
        .eq('id', projectId)
        .eq('status', StatusProjetoPublico.emAnalise.dbValue);
  }

  /// Devolve o TAP e registra escopo + solicitações (chat) da Alta Gestão no mesmo update.
  /// Se o banco ainda não tiver as colunas novas, faz apenas [devolverTapAoRascunho].
  Future<void> devolverTapAoRascunhoComSolicitacaoAltaGestao({
    required String projectId,
    List<TapSolicitacaoAltaGestaoEntry> novasMensagens = const [],
    String? escopoInclui,
    String? escopoExclui,
  }) async {
    String? z(String? s) {
      if (s == null) return null;
      final t = s.trim();
      return t.isEmpty ? null : t;
    }

    final payload = <String, dynamic>{
      'status': StatusProjetoPublico.rascunho.dbValue,
      'tap_enviado_em': null,
    };
    if (escopoInclui != null) payload['escopo_inclui'] = z(escopoInclui);
    if (escopoExclui != null) payload['escopo_exclui'] = z(escopoExclui);
    if (novasMensagens.isNotEmpty) {
      try {
        final row = await _c
            .from('projects')
            .select('tap_solicitacoes_alta_gestao')
            .eq('id', projectId)
            .maybeSingle();
        final cur = TapSolicitacaoAltaGestaoEntry.listFromDynamic(
            row == null ? null : row['tap_solicitacoes_alta_gestao']);
        payload['tap_solicitacoes_alta_gestao'] =
            [...cur, ...novasMensagens].map((e) => e.toJson()).toList();
      } catch (_) {
        payload['tap_solicitacoes_alta_gestao'] =
            novasMensagens.map((e) => e.toJson()).toList();
      }
    }
    try {
      await _c
          .from('projects')
          .update(payload)
          .eq('id', projectId)
          .eq('status', StatusProjetoPublico.emAnalise.dbValue);
    } catch (_) {
      await devolverTapAoRascunho(projectId);
    }
  }

  Future<void> marcarInclusaoAltaGestaoArea(String areaId, bool valor) async {
    try {
      await _c
          .from('project_areas')
          .update({'incluido_alta_gestao': valor}).eq('id', areaId);
    } catch (_) {}
  }

  Future<void> marcarInclusaoAltaGestaoDemanda(
      String demandId, bool valor) async {
    try {
      await _c
          .from('project_demands')
          .update({'incluido_alta_gestao': valor}).eq('id', demandId);
    } catch (_) {}
  }

  Future<void> marcarInclusaoAltaGestaoTarefa(String taskId, bool valor) async {
    try {
      await _c
          .from('tasks')
          .update({'incluido_alta_gestao': valor}).eq('id', taskId);
    } catch (_) {}
  }

  /// Projetos em que o usuário figura na equipe formal (RACI / `project_team_members`).
  Future<Set<String>> listarIdsProjetosComUsuarioNaEquipeRaci(
      String usuarioId) async {
    if (usuarioId.isEmpty) return {};
    try {
      final res = await _c
          .from('project_team_members')
          .select('project_id')
          .eq('usuario_id', usuarioId);
      final out = <String>{};
      for (final row in res as List<dynamic>) {
        if (row is! Map) continue;
        final id = row['project_id']?.toString();
        if (id != null && id.isNotEmpty) out.add(id);
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  /// Projetos em que o usuário é responsável por pelo menos uma tarefa (ex.: “Meu trabalho”).
  Future<Set<String>> listarIdsProjetosComTarefaDoUsuario(
      String usuarioId) async {
    if (usuarioId.isEmpty) return {};
    try {
      final resT = await _c
          .from('tasks')
          .select('demand_id')
          .eq('responsavel_id', usuarioId);
      final demandIds = <String>{};
      for (final row in resT as List<dynamic>) {
        if (row is! Map) continue;
        final id = row['demand_id']?.toString();
        if (id != null && id.isNotEmpty) demandIds.add(id);
      }
      if (demandIds.isEmpty) return {};
      final resD = await _c
          .from('project_demands')
          .select('area_id')
          .inFilter('id', demandIds.toList());
      final areaIds = <String>{};
      for (final row in resD as List<dynamic>) {
        if (row is! Map) continue;
        final id = row['area_id']?.toString();
        if (id != null && id.isNotEmpty) areaIds.add(id);
      }
      if (areaIds.isEmpty) return {};
      final resA = await _c
          .from('project_areas')
          .select('project_id')
          .inFilter('id', areaIds.toList());
      final out = <String>{};
      for (final row in resA as List<dynamic>) {
        if (row is! Map) continue;
        final id = row['project_id']?.toString();
        if (id != null && id.isNotEmpty) out.add(id);
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  /// Nome do time que homologa TAP no painel dedicado (cadastrado em **Gestão de times**).
  static const String nomeTimeAltaGestao = 'Alta Gestão';

  /// [null] se não existir time com esse nome (após normalizar espaços e ignorar maiúsculas).
  Future<String?> idDoTimeAltaGestao() async {
    final res = await _c.from('teams').select('id, nome');
    final list = res as List<dynamic>;
    for (final e in list) {
      if (e is! Map) continue;
      final m = Map<String, dynamic>.from(e);
      final n = (m['nome'] as String?)?.trim().toLowerCase() ?? '';
      if (n == nomeTimeAltaGestao.toLowerCase()) {
        return m['id'] as String?;
      }
    }
    return null;
  }

  Future<bool> usuarioMembroAltaGestao(String usuarioId) async {
    if (usuarioId.isEmpty) return false;
    final teamId = await idDoTimeAltaGestao();
    if (teamId == null) return false;
    final row = await _c
        .from('team_members')
        .select('team_id')
        .eq('team_id', teamId)
        .eq('usuario_id', usuarioId)
        .maybeSingle();
    return row != null;
  }

  Future<List<TeamModel>> listarTimes() async {
    final res = await _c.from('teams').select().order('nome');
    final list = res as List<dynamic>;
    return list
        .map((e) => TeamModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<String> criarTime(TeamModel t) async {
    final row =
        await _c.from('teams').insert(t.toJsonInsert()).select('id').single();
    return row['id'] as String;
  }

  Future<void> atualizarTime(TeamModel t) async {
    await _c.from('teams').update(t.toJsonUpdate()).eq('id', t.id);
  }

  Future<void> excluirTime(String id) async {
    await _c.from('teams').delete().eq('id', id);
  }

  Future<List<TeamMemberModel>> membrosDoTime(String teamId) async {
    final res = await _c.from('team_members').select().eq('team_id', teamId);
    final list = res as List<dynamic>;
    return list
        .map((e) =>
            TeamMemberModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> adicionarMembro(String teamId, String usuarioId,
      {String papel = 'membro'}) async {
    await _c.from('team_members').insert({
      'team_id': teamId,
      'usuario_id': usuarioId,
      'papel': papel,
    });
  }

  Future<void> removerMembro(String teamId, String usuarioId) async {
    await _c
        .from('team_members')
        .delete()
        .eq('team_id', teamId)
        .eq('usuario_id', usuarioId);
  }

  /// Usuários que aparecem em pelo menos um time (`team_members`) — crivo para TAP / RACI / responsáveis.
  Future<Set<String>> listarUsuarioIdsMembrosDeAlgumTime() async {
    final res = await _c.from('team_members').select('usuario_id');
    final list = res as List<dynamic>;
    final out = <String>{};
    for (final row in list) {
      if (row is! Map) continue;
      final id = row['usuario_id'];
      if (id is String && id.isNotEmpty) out.add(id);
    }
    return out;
  }

  /// Árvore de um único projeto (detalhe / workspace).
  Future<ProjectTree?> carregarArvoreProjeto(String projectId) async {
    final row = await _c
        .from('projects')
        .select(_selTree)
        .eq('id', projectId)
        .maybeSingle();
    if (row == null) return null;
    final m = Map<String, dynamic>.from(row);
    if (m['deleted_at'] != null) return null;
    return _parseProjectTree(m);
  }

  /// Tarefas em que o usuário é responsável (Meu trabalho).
  Future<List<TarefaComContexto>> listarTarefasDoUsuario(
      String usuarioId) async {
    final trees = await carregarArvoreCompleta();
    final out = <TarefaComContexto>[];
    for (final t in trees) {
      for (final at in t.areas) {
        for (final dt in at.demands) {
          for (final task in dt.tasks) {
            if (task.responsavelId == usuarioId) {
              out.add(TarefaComContexto(
                projectId: t.project.id,
                projectNome: t.project.nome,
                areaNome: at.area.nome,
                demandNome: dt.demand.nome,
                task: task,
              ));
            }
          }
        }
      }
    }
    out.sort((a, b) => a.task.dataFim.compareTo(b.task.dataFim));
    return out;
  }

  /// Comentários do workspace (aba Comentários), do mais antigo ao mais recente.
  Future<List<ProjectCommentModel>> listarComentariosProjeto(
      String projectId) async {
    final res = await _c
        .from('project_comments')
        .select('id, project_id, author_id, body, created_at')
        .eq('project_id', projectId)
        .order('created_at', ascending: true);
    final rows = res as List<dynamic>;
    if (rows.isEmpty) return [];
    final authorIds = <String>{};
    for (final e in rows) {
      if (e is! Map) continue;
      final aid = e['author_id']?.toString();
      if (aid != null && aid.isNotEmpty) authorIds.add(aid);
    }
    final perfis = <String, ({String nome, String? mat})>{};
    if (authorIds.isNotEmpty) {
      final ru = await _c
          .from('usuarios')
          .select('id, nome, matricula')
          .inFilter('id', authorIds.toList());
      for (final e in ru as List<dynamic>) {
        if (e is! Map) continue;
        final m = Map<String, dynamic>.from(e);
        final id = m['id'] as String?;
        if (id == null) continue;
        perfis[id] = (
          nome: m['nome'] as String? ?? 'Usuário',
          mat: m['matricula'] as String?,
        );
      }
    }
    return rows.map((e) {
      final row = Map<String, dynamic>.from(e as Map);
      final aid = row['author_id'] as String;
      final p = perfis[aid];
      return ProjectCommentModel(
        id: row['id'] as String,
        projectId: row['project_id'] as String,
        authorId: aid,
        authorNome: p?.nome ?? 'Usuário',
        authorMatricula: p?.mat,
        body: row['body'] as String,
        createdAt: DateTime.parse(row['created_at'] as String),
      );
    }).toList();
  }

  /// Insere comentário e menções (@) para notificação de leitura no painel.
  Future<void> inserirComentarioProjeto({
    required String projectId,
    required String authorId,
    required String body,
    List<String> mentionedUserIds = const [],
  }) async {
    final row = await _c
        .from('project_comments')
        .insert({
          'project_id': projectId,
          'author_id': authorId,
          'body': body,
        })
        .select('id')
        .single();
    final cid = row['id'] as String;
    final alvo = mentionedUserIds.toSet()..remove(authorId);
    if (alvo.isEmpty) return;
    final batch = alvo
        .map((uid) => {'comment_id': cid, 'mentioned_user_id': uid})
        .toList();
    await _c.from('project_comment_mentions').insert(batch);
  }

  /// Contagem de menções ainda não lidas por projeto (para o painel).
  Future<Map<String, int>> contarMencoesNaoLidasAgrupadasPorProjeto(
      String usuarioId) async {
    if (usuarioId.isEmpty) return {};
    try {
      final res = await _c
          .from('project_comment_mentions')
          .select('comment_id')
          .eq('mentioned_user_id', usuarioId)
          .isFilter('read_at', null);
      final rows = res as List<dynamic>;
      if (rows.isEmpty) return {};
      final commentIds = <String>[];
      for (final e in rows) {
        if (e is! Map) continue;
        final cid = e['comment_id']?.toString();
        if (cid != null && cid.isNotEmpty) commentIds.add(cid);
      }
      if (commentIds.isEmpty) return {};
      final resC = await _c
          .from('project_comments')
          .select('id, project_id')
          .inFilter('id', commentIds);
      final contagem = <String, int>{};
      for (final e in resC as List<dynamic>) {
        if (e is! Map) continue;
        final m = Map<String, dynamic>.from(e);
        final pid = m['project_id'] as String?;
        if (pid == null) continue;
        contagem[pid] = (contagem[pid] ?? 0) + 1;
      }
      return contagem;
    } catch (_) {
      return {};
    }
  }

  /// Marca como lidas todas as menções ao usuário em comentários deste projeto.
  Future<void> marcarMencoesComoLidasNoProjeto({
    required String projectId,
    required String usuarioId,
  }) async {
    if (usuarioId.isEmpty) return;
    try {
      final res = await _c
          .from('project_comments')
          .select('id')
          .eq('project_id', projectId);
      final ids = <String>[];
      for (final e in res as List<dynamic>) {
        if (e is! Map) continue;
        final id = e['id']?.toString();
        if (id != null && id.isNotEmpty) ids.add(id);
      }
      if (ids.isEmpty) return;
      final now = DateTime.now().toUtc().toIso8601String();
      await _c
          .from('project_comment_mentions')
          .update({'read_at': now})
          .eq('mentioned_user_id', usuarioId)
          .inFilter('comment_id', ids)
          .isFilter('read_at', null);
    } catch (_) {}
  }

  // --- Plano: checklist, Kanban persistido, auditoria, arquivar / excluir ---

  Future<void> registrarAuditoriaPlano({
    required String projectId,
    required String actorId,
    required String acao,
    required String entidadeTipo,
    required String entidadeId,
    Map<String, dynamic>? detalhe,
  }) async {
    try {
      await _c.from('project_plano_audit_log').insert({
        'project_id': projectId,
        'actor_id': actorId,
        'acao': acao,
        'entidade_tipo': entidadeTipo,
        'entidade_id': entidadeId,
        if (detalhe != null && detalhe.isNotEmpty) 'detalhe': detalhe,
      });
    } catch (_) {}
  }

  Future<void> registrarMovimentacaoKanban({
    required String projectId,
    required String taskId,
    required String usuarioId,
    required TaskStatusProjeto de,
    required TaskStatusProjeto para,
    String? observacao,
  }) async {
    final obs = observacao?.trim();
    await _c.from('task_kanban_movimentacoes').insert({
      'project_id': projectId,
      'task_id': taskId,
      'usuario_id': usuarioId,
      'status_de': de.dbValue,
      'status_para': para.dbValue,
      if (obs != null && obs.isNotEmpty) 'observacao': obs,
    });
  }

  Future<Map<String, String>> _nomesUsuariosPorIds(Iterable<String> ids) async {
    final u = ids.where((e) => e.isNotEmpty).toSet().toList();
    if (u.isEmpty) return {};
    try {
      final res =
          await _c.from('usuarios').select('id, nome').inFilter('id', u);
      final out = <String, String>{};
      for (final e in res as List<dynamic>) {
        if (e is! Map) continue;
        final m = Map<String, dynamic>.from(e);
        final id = m['id'] as String?;
        if (id == null) continue;
        out[id] = m['nome'] as String? ?? 'Usuário';
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, ({String nome, String? matricula})>>
      _usuariosNomeMatriculaPorIds(Iterable<String> ids) async {
    final u = ids.where((e) => e.isNotEmpty).toSet().toList();
    if (u.isEmpty) return {};
    try {
      final res = await _c
          .from('usuarios')
          .select('id, nome, matricula')
          .inFilter('id', u);
      final out = <String, ({String nome, String? matricula})>{};
      for (final e in res as List<dynamic>) {
        if (e is! Map) continue;
        final m = Map<String, dynamic>.from(e);
        final id = m['id'] as String?;
        if (id == null) continue;
        final mat = (m['matricula'] as String?)?.trim();
        out[id] = (
          nome: m['nome'] as String? ?? 'Usuário',
          matricula: (mat != null && mat.isNotEmpty) ? mat : null,
        );
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<List<TaskKanbanMovimentacaoModel>> _mapearRowsMovimentacaoKanban(
      List<dynamic> rows) async {
    if (rows.isEmpty) return [];
    final ids = <String>{};
    for (final e in rows) {
      if (e is! Map) continue;
      final uid = e['usuario_id']?.toString();
      if (uid != null && uid.isNotEmpty) ids.add(uid);
    }
    final users = await _usuariosNomeMatriculaPorIds(ids);
    return rows.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      final uid = m['usuario_id'] as String? ?? '';
      final u = users[uid];
      return TaskKanbanMovimentacaoModel(
        id: m['id'] as String,
        projectId: m['project_id'] as String,
        taskId: m['task_id'] as String,
        usuarioId: uid,
        usuarioNome: u?.nome ?? 'Usuário',
        usuarioMatricula: u?.matricula,
        statusDe: TaskStatusProjetoX.fromDb(m['status_de'] as String?),
        statusPara: TaskStatusProjetoX.fromDb(m['status_para'] as String?),
        observacao: m['observacao'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
      );
    }).toList();
  }

  Future<List<TaskKanbanMovimentacaoModel>> listarMovimentacoesKanbanProjeto(
      String projectId) async {
    try {
      final res = await _c
          .from('task_kanban_movimentacoes')
          .select()
          .eq('project_id', projectId)
          .order('created_at', ascending: false);
      return _mapearRowsMovimentacaoKanban(res as List<dynamic>);
    } catch (_) {
      return [];
    }
  }

  /// Histórico de movimentações / comentários de uma tarefa (Kanban).
  Future<List<TaskKanbanMovimentacaoModel>> listarMovimentacoesKanbanTarefa({
    required String projectId,
    required String taskId,
  }) async {
    try {
      final res = await _c
          .from('task_kanban_movimentacoes')
          .select()
          .eq('project_id', projectId)
          .eq('task_id', taskId)
          .order('created_at', ascending: false);
      return _mapearRowsMovimentacaoKanban(res as List<dynamic>);
    } catch (_) {
      return [];
    }
  }

  Future<void> registrarComentarioKanbanTarefa({
    required String projectId,
    required String taskId,
    required String usuarioId,
    required TaskStatusProjeto statusAtual,
    required String observacao,
  }) async {
    final obs = observacao.trim();
    if (obs.isEmpty) return;
    await _c.from('task_kanban_movimentacoes').insert({
      'project_id': projectId,
      'task_id': taskId,
      'usuario_id': usuarioId,
      'status_de': statusAtual.dbValue,
      'status_para': statusAtual.dbValue,
      'observacao': obs,
    });
  }

  Future<List<ProjectPlanoAuditEntryModel>> listarAuditoriaPlanoProjeto(
      String projectId) async {
    try {
      final res = await _c
          .from('project_plano_audit_log')
          .select()
          .eq('project_id', projectId)
          .order('created_at', ascending: false);
      final rows = res as List<dynamic>;
      if (rows.isEmpty) return [];
      final ids = <String>{};
      for (final e in rows) {
        if (e is! Map) continue;
        final aid = e['actor_id']?.toString();
        if (aid != null && aid.isNotEmpty) ids.add(aid);
      }
      final nomes = await _nomesUsuariosPorIds(ids);
      return rows.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final aid = m['actor_id'] as String? ?? '';
        Map<String, dynamic>? det;
        final raw = m['detalhe'];
        if (raw is Map) det = Map<String, dynamic>.from(raw);
        return ProjectPlanoAuditEntryModel(
          id: m['id'] as String,
          projectId: m['project_id'] as String,
          actorId: aid,
          actorNome: nomes[aid] ?? 'Usuário',
          acao: m['acao'] as String? ?? '',
          entidadeTipo: m['entidade_tipo'] as String? ?? '',
          entidadeId: m['entidade_id'] as String? ?? '',
          detalhe: det,
          createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<String> inserirChecklistItem({
    required String projectId,
    required String taskId,
    required String actorId,
    required String titulo,
    int ordem = 0,
    DateTime? dataPrazo,
    String? observacao,
  }) async {
    final obs = observacao?.trim();
    final row = await _c
        .from('task_checklist_items')
        .insert({
          'task_id': taskId,
          'titulo': titulo.trim(),
          'ordem': ordem,
          if (dataPrazo != null)
            'data_prazo': dataPrazo.toIso8601String().split('T').first,
          if (obs != null && obs.isNotEmpty) 'observacao': obs,
        })
        .select('id')
        .single();
    final id = row['id'] as String;
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'criar_checklist_item',
      entidadeTipo: 'checklist_item',
      entidadeId: id,
      detalhe: {'task_id': taskId, 'titulo': titulo.trim()},
    );
    return id;
  }

  Future<void> atualizarChecklistItem(TaskChecklistItemModel item) async {
    final obs = item.observacao?.trim();
    await _c.from('task_checklist_items').update({
      'titulo': item.titulo,
      'concluido': item.concluido,
      'ordem': item.ordem,
      'arquivado_at': item.arquivadoAt?.toUtc().toIso8601String(),
      'data_prazo': item.dataPrazo?.toIso8601String().split('T').first,
      'observacao': (obs != null && obs.isNotEmpty) ? obs : null,
    }).eq('id', item.id);
  }

  Future<void> excluirChecklistItem({
    required String projectId,
    required String actorId,
    required String itemId,
    required String taskId,
    String? titulo,
  }) async {
    await _c.from('task_checklist_items').delete().eq('id', itemId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'excluir_checklist_item',
      entidadeTipo: 'checklist_item',
      entidadeId: itemId,
      detalhe: {
        'task_id': taskId,
        if (titulo != null) 'titulo': titulo,
      },
    );
  }

  Future<void> arquivarItemChecklist({
    required String projectId,
    required String actorId,
    required TaskChecklistItemModel item,
  }) async {
    final agora = DateTime.now().toUtc();
    await atualizarChecklistItem(item.copyWith(arquivadoAt: agora));
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'arquivar_checklist_item',
      entidadeTipo: 'checklist_item',
      entidadeId: item.id,
      detalhe: {'task_id': item.taskId},
    );
  }

  Future<void> desarquivarItemChecklist({
    required String projectId,
    required String actorId,
    required TaskChecklistItemModel item,
  }) async {
    await atualizarChecklistItem(item.copyWith(clearArquivadoAt: true));
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'desarquivar_checklist_item',
      entidadeTipo: 'checklist_item',
      entidadeId: item.id,
      detalhe: {'task_id': item.taskId},
    );
  }

  Future<void> arquivarArea({
    required String projectId,
    required String actorId,
    required String areaId,
  }) async {
    await _c.from('project_areas').update({
      'arquivado_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', areaId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'arquivar_etapa',
      entidadeTipo: 'area',
      entidadeId: areaId,
    );
  }

  Future<void> desarquivarArea({
    required String projectId,
    required String actorId,
    required String areaId,
  }) async {
    await _c.from('project_areas').update({
      'arquivado_at': null,
    }).eq('id', areaId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'desarquivar_etapa',
      entidadeTipo: 'area',
      entidadeId: areaId,
    );
  }

  Future<void> arquivarDemanda({
    required String projectId,
    required String actorId,
    required String demandId,
  }) async {
    await _c.from('project_demands').update({
      'arquivado_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', demandId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'arquivar_entrega',
      entidadeTipo: 'demand',
      entidadeId: demandId,
    );
  }

  Future<void> desarquivarDemanda({
    required String projectId,
    required String actorId,
    required String demandId,
  }) async {
    await _c.from('project_demands').update({
      'arquivado_at': null,
    }).eq('id', demandId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'desarquivar_entrega',
      entidadeTipo: 'demand',
      entidadeId: demandId,
    );
  }

  Future<void> arquivarTarefa({
    required String projectId,
    required String actorId,
    required String taskId,
  }) async {
    await _c.from('tasks').update({
      'arquivado_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', taskId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'arquivar_tarefa',
      entidadeTipo: 'task',
      entidadeId: taskId,
    );
  }

  Future<void> desarquivarTarefa({
    required String projectId,
    required String actorId,
    required String taskId,
  }) async {
    await _c.from('tasks').update({
      'arquivado_at': null,
    }).eq('id', taskId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'desarquivar_tarefa',
      entidadeTipo: 'task',
      entidadeId: taskId,
    );
  }

  Future<void> excluirTarefa({
    required String projectId,
    required String actorId,
    required String taskId,
    String? titulo,
  }) async {
    await _c.from('tasks').delete().eq('id', taskId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'excluir_tarefa',
      entidadeTipo: 'task',
      entidadeId: taskId,
      detalhe: {if (titulo != null) 'titulo': titulo},
    );
  }

  Future<void> excluirDemanda({
    required String projectId,
    required String actorId,
    required String demandId,
    String? nome,
  }) async {
    await _c.from('project_demands').delete().eq('id', demandId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'excluir_entrega',
      entidadeTipo: 'demand',
      entidadeId: demandId,
      detalhe: {if (nome != null) 'nome': nome},
    );
  }

  Future<void> excluirArea({
    required String projectId,
    required String actorId,
    required String areaId,
    String? nome,
  }) async {
    await _c.from('project_areas').delete().eq('id', areaId);
    await registrarAuditoriaPlano(
      projectId: projectId,
      actorId: actorId,
      acao: 'excluir_etapa',
      entidadeTipo: 'area',
      entidadeId: areaId,
      detalhe: {if (nome != null) 'nome': nome},
    );
  }
}
