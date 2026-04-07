/// Modelos do módulo Gestão de Projetos (Supabase: projects, project_areas, …).

class TeamModel {
  TeamModel({
    required this.id,
    required this.nome,
    this.descricao,
    this.categoria,
  });

  final String id;
  final String nome;
  final String? descricao;
  final String? categoria;

  factory TeamModel.fromJson(Map<String, dynamic> json) {
    return TeamModel(
      id: json['id'] as String,
      nome: json['nome'] as String? ?? '',
      descricao: json['descricao'] as String?,
      categoria: json['categoria'] as String?,
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'nome': nome,
        if (descricao != null) 'descricao': descricao,
        if (categoria != null) 'categoria': categoria,
      };
}

class TeamMemberModel {
  TeamMemberModel({
    required this.teamId,
    required this.usuarioId,
    this.papel = 'membro',
  });

  final String teamId;
  final String usuarioId;
  final String papel;

  factory TeamMemberModel.fromJson(Map<String, dynamic> json) {
    return TeamMemberModel(
      teamId: json['team_id'] as String,
      usuarioId: json['usuario_id'] as String,
      papel: json['papel'] as String? ?? 'membro',
    );
  }
}

class ProjectModel {
  ProjectModel({
    required this.id,
    required this.nome,
    this.descricao,
    this.tipoProjeto,
    required this.dataInicio,
    required this.dataFim,
    this.createdBy,
  });

  final String id;
  final String nome;
  final String? descricao;
  final String? tipoProjeto;
  final DateTime dataInicio;
  final DateTime dataFim;
  final String? createdBy;

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    return ProjectModel(
      id: json['id'] as String,
      nome: json['nome'] as String? ?? '',
      descricao: json['descricao'] as String?,
      tipoProjeto: json['tipo_projeto'] as String?,
      dataInicio: DateTime.parse(json['data_inicio'] as String),
      dataFim: DateTime.parse(json['data_fim'] as String),
      createdBy: json['created_by'] as String?,
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'nome': nome,
        if (descricao != null) 'descricao': descricao,
        if (tipoProjeto != null) 'tipo_projeto': tipoProjeto,
        'data_inicio': dataInicio.toIso8601String().split('T').first,
        'data_fim': dataFim.toIso8601String().split('T').first,
        if (createdBy != null) 'created_by': createdBy,
      };
}

class ProjectAreaModel {
  ProjectAreaModel({
    required this.id,
    required this.projectId,
    required this.teamId,
    required this.nome,
    required this.dataInicio,
    required this.dataFim,
    this.teamNome,
  });

  final String id;
  final String projectId;
  final String teamId;
  final String nome;
  final DateTime dataInicio;
  final DateTime dataFim;
  final String? teamNome;

  factory ProjectAreaModel.fromJson(Map<String, dynamic> json) {
    String? teamNome;
    final t = json['teams'];
    if (t is Map<String, dynamic>) {
      teamNome = t['nome'] as String?;
    }
    return ProjectAreaModel(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      teamId: json['team_id'] as String,
      nome: json['nome'] as String? ?? '',
      dataInicio: DateTime.parse(json['data_inicio'] as String),
      dataFim: DateTime.parse(json['data_fim'] as String),
      teamNome: teamNome,
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'project_id': projectId,
        'team_id': teamId,
        'nome': nome,
        'data_inicio': dataInicio.toIso8601String().split('T').first,
        'data_fim': dataFim.toIso8601String().split('T').first,
      };
}

/// agile = Scrum/sprint; waterfall = obra/cascata.
enum DemandaTipoRito { agile, waterfall }

extension DemandaTipoRitoX on DemandaTipoRito {
  String get dbValue => name;
  static DemandaTipoRito fromDb(String? v) {
    if (v == 'waterfall') return DemandaTipoRito.waterfall;
    return DemandaTipoRito.agile;
  }
}

class ProjectDemandModel {
  ProjectDemandModel({
    required this.id,
    required this.areaId,
    required this.nome,
    this.descricao,
    required this.tipoRito,
    required this.dataInicio,
    required this.dataFim,
  });

  final String id;
  final String areaId;
  final String nome;
  final String? descricao;
  final DemandaTipoRito tipoRito;
  final DateTime dataInicio;
  final DateTime dataFim;

  factory ProjectDemandModel.fromJson(Map<String, dynamic> json) {
    return ProjectDemandModel(
      id: json['id'] as String,
      areaId: json['area_id'] as String,
      nome: json['nome'] as String? ?? '',
      descricao: json['descricao'] as String?,
      tipoRito: DemandaTipoRitoX.fromDb(json['tipo_rito'] as String?),
      dataInicio: DateTime.parse(json['data_inicio'] as String),
      dataFim: DateTime.parse(json['data_fim'] as String),
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'area_id': areaId,
        'nome': nome,
        if (descricao != null) 'descricao': descricao,
        'tipo_rito': tipoRito.dbValue,
        'data_inicio': dataInicio.toIso8601String().split('T').first,
        'data_fim': dataFim.toIso8601String().split('T').first,
      };
}

enum TaskStatusProjeto { aberta, emAndamento, concluida }

extension TaskStatusProjetoX on TaskStatusProjeto {
  String get dbValue {
    switch (this) {
      case TaskStatusProjeto.aberta:
        return 'aberta';
      case TaskStatusProjeto.emAndamento:
        return 'em_andamento';
      case TaskStatusProjeto.concluida:
        return 'concluida';
    }
  }

  static TaskStatusProjeto fromDb(String? v) {
    switch (v) {
      case 'em_andamento':
        return TaskStatusProjeto.emAndamento;
      case 'concluida':
        return TaskStatusProjeto.concluida;
      default:
        return TaskStatusProjeto.aberta;
    }
  }
}

class TaskProjetoModel {
  TaskProjetoModel({
    required this.id,
    required this.demandId,
    required this.titulo,
    this.descricao,
    required this.status,
    required this.dataInicio,
    required this.dataFim,
    this.responsavelId,
  });

  final String id;
  final String demandId;
  final String titulo;
  final String? descricao;
  final TaskStatusProjeto status;
  final DateTime dataInicio;
  final DateTime dataFim;
  final String? responsavelId;

  factory TaskProjetoModel.fromJson(Map<String, dynamic> json) {
    return TaskProjetoModel(
      id: json['id'] as String,
      demandId: json['demand_id'] as String,
      titulo: json['titulo'] as String? ?? '',
      descricao: json['descricao'] as String?,
      status: TaskStatusProjetoX.fromDb(json['status'] as String?),
      dataInicio: DateTime.parse(json['data_inicio'] as String),
      dataFim: DateTime.parse(json['data_fim'] as String),
      responsavelId: json['responsavel_id'] as String?,
    );
  }

  Map<String, dynamic> toJsonInsert() => {
        'demand_id': demandId,
        'titulo': titulo,
        if (descricao != null) 'descricao': descricao,
        'status': status.dbValue,
        'data_inicio': dataInicio.toIso8601String().split('T').first,
        'data_fim': dataFim.toIso8601String().split('T').first,
        if (responsavelId != null) 'responsavel_id': responsavelId,
      };
}

/// Árvore em memória para a UI.
class ProjectAreaTree {
  ProjectAreaTree({
    required this.area,
    required this.demands,
  });

  final ProjectAreaModel area;
  final List<ProjectDemandTree> demands;
}

class ProjectDemandTree {
  ProjectDemandTree({
    required this.demand,
    required this.tasks,
  });

  final ProjectDemandModel demand;
  final List<TaskProjetoModel> tasks;
}

class ProjectTree {
  ProjectTree({
    required this.project,
    required this.areas,
  });

  final ProjectModel project;
  final List<ProjectAreaTree> areas;
}
