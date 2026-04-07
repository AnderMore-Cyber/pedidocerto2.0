import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/gestao_projetos_models.dart';

/// Acesso aos dados do módulo (Supabase). Uma consulta aninhada monta a árvore.
class GestaoProjetosRepository {
  GestaoProjetosRepository([SupabaseClient? client])
      : _c = client ?? Supabase.instance.client;

  final SupabaseClient _c;

  static const _selTree = '''
    *,
    project_areas (
      *,
      teams ( id, nome ),
      project_demands (
        *,
        tasks (*)
      )
    )
  ''';

  Future<List<ProjectTree>> carregarArvoreCompleta() async {
    final res = await _c
        .from('projects')
        .select(_selTree)
        .order('data_inicio', ascending: true);
    final list = res as List<dynamic>;
    return list.map((e) => _parseProjectTree(Map<String, dynamic>.from(e as Map))).toList();
  }

  ProjectTree _parseProjectTree(Map<String, dynamic> json) {
    final project = ProjectModel.fromJson(json);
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
                tasks.add(TaskProjetoModel.fromJson(Map<String, dynamic>.from(t)));
              }
            }
            tasks.sort((a, b) => a.dataInicio.compareTo(b.dataInicio));
            demands.add(ProjectDemandTree(demand: demand, tasks: tasks));
          }
        }
        demands.sort((a, b) => a.demand.dataInicio.compareTo(b.demand.dataInicio));
        areas.add(ProjectAreaTree(area: area, demands: demands));
      }
    }
    areas.sort((a, b) => a.area.dataInicio.compareTo(b.area.dataInicio));
    return ProjectTree(project: project, areas: areas);
  }

  Future<String> criarProjeto(ProjectModel p) async {
    final row = await _c.from('projects').insert(p.toJsonInsert()).select('id').single();
    return row['id'] as String;
  }

  Future<void> atualizarProjeto(ProjectModel p) async {
    await _c.from('projects').update({
      'nome': p.nome,
      if (p.descricao != null) 'descricao': p.descricao,
      if (p.tipoProjeto != null) 'tipo_projeto': p.tipoProjeto,
      'data_inicio': p.dataInicio.toIso8601String().split('T').first,
      'data_fim': p.dataFim.toIso8601String().split('T').first,
    }).eq('id', p.id);
  }

  Future<String> criarArea(ProjectAreaModel a) async {
    final row =
        await _c.from('project_areas').insert(a.toJsonInsert()).select('id').single();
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
    await _c.from('project_areas').update({
      'team_id': a.teamId,
      'nome': a.nome,
      'data_inicio': a.dataInicio.toIso8601String().split('T').first,
      'data_fim': a.dataFim.toIso8601String().split('T').first,
    }).eq('id', a.id);
  }

  Future<void> atualizarDemanda(ProjectDemandModel d) async {
    await _c.from('project_demands').update({
      'nome': d.nome,
      if (d.descricao != null) 'descricao': d.descricao,
      'tipo_rito': d.tipoRito.dbValue,
      'data_inicio': d.dataInicio.toIso8601String().split('T').first,
      'data_fim': d.dataFim.toIso8601String().split('T').first,
    }).eq('id', d.id);
  }

  Future<String> criarTarefa(TaskProjetoModel t) async {
    final row =
        await _c.from('tasks').insert(t.toJsonInsert()).select('id').single();
    return row['id'] as String;
  }

  Future<void> atualizarTarefa(TaskProjetoModel t) async {
    await _c.from('tasks').update({
      'titulo': t.titulo,
      if (t.descricao != null) 'descricao': t.descricao,
      'status': t.status.dbValue,
      'data_inicio': t.dataInicio.toIso8601String().split('T').first,
      'data_fim': t.dataFim.toIso8601String().split('T').first,
      if (t.responsavelId != null) 'responsavel_id': t.responsavelId,
    }).eq('id', t.id);
  }

  Future<List<TeamModel>> listarTimes() async {
    final res = await _c.from('teams').select().order('nome');
    final list = res as List<dynamic>;
    return list
        .map((e) => TeamModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<String> criarTime(TeamModel t) async {
    final row = await _c.from('teams').insert(t.toJsonInsert()).select('id').single();
    return row['id'] as String;
  }

  Future<void> excluirTime(String id) async {
    await _c.from('teams').delete().eq('id', id);
  }

  Future<List<TeamMemberModel>> membrosDoTime(String teamId) async {
    final res = await _c.from('team_members').select().eq('team_id', teamId);
    final list = res as List<dynamic>;
    return list
        .map((e) => TeamMemberModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> adicionarMembro(String teamId, String usuarioId, {String papel = 'membro'}) async {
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
}
