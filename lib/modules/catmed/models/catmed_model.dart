class CatmedModel {
  final String codigoSiag;
  final String? descritivoTecnico;
  final String? unidade;
  final String? exemplos;
  final String? embalagem;
  final String? cap;
  final String? tipo;
  final String? cb;
  final String? ce;
  final String? pe;
  final String? hosp;
  final String? ex;
  final String? codigoAtc;
  final String? atc;
  final String? obs;
  final String status;
  final DateTime? dataAtualizacao;

  /// Classificações externas (domínio próprio; FK opcional)
  final String? conservacaoId;
  final String? conservacaoNome;
  final String? atencaoEspecialId;
  final String? atencaoEspecialNome;
  final String? classeTerapeuticaId;
  final String? classeTerapeuticaNome;

  CatmedModel({
    required this.codigoSiag,
    this.descritivoTecnico,
    this.unidade,
    this.exemplos,
    this.embalagem,
    this.cap,
    this.tipo,
    this.cb,
    this.ce,
    this.pe,
    this.hosp,
    this.ex,
    this.codigoAtc,
    this.atc,
    this.obs,
    this.status = 'ativo',
    this.dataAtualizacao,
    this.conservacaoId,
    this.conservacaoNome,
    this.atencaoEspecialId,
    this.atencaoEspecialNome,
    this.classeTerapeuticaId,
    this.classeTerapeuticaNome,
  });

  static Map<String, dynamic>? _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return null;
  }

  factory CatmedModel.fromJson(Map<String, dynamic> json) {
    final cons = _asMap(json['catmed_opcoes_conservacao']);
    final aten = _asMap(json['catmed_opcoes_atencao_especial']);
    final clas = _asMap(json['catmed_opcoes_classe_terapeutica']);

    return CatmedModel(
      codigoSiag: json['codigo_siag'] as String,
      descritivoTecnico: json['descritivo_tecnico'] as String?,
      unidade: json['unidade'] as String?,
      exemplos: json['exemplos'] as String?,
      embalagem: json['embalagem'] as String?,
      cap: json['cap'] as String?,
      tipo: json['tipo'] as String?,
      cb: json['cb'] as String?,
      ce: json['ce'] as String?,
      pe: json['pe'] as String?,
      hosp: json['hosp'] as String?,
      ex: json['ex'] as String?,
      codigoAtc: json['codigo_atc'] as String?,
      atc: json['atc'] as String?,
      obs: json['obs'] as String?,
      status: json['status'] as String? ?? 'ativo',
      dataAtualizacao: json['data_atualizacao'] != null
          ? DateTime.tryParse(json['data_atualizacao'].toString())
          : null,
      conservacaoId: cons?['id'] as String? ?? json['conservacao_id'] as String?,
      conservacaoNome: cons?['nome'] as String?,
      atencaoEspecialId: aten?['id'] as String? ?? json['atencao_especial_id'] as String?,
      atencaoEspecialNome: aten?['nome'] as String?,
      classeTerapeuticaId: clas?['id'] as String? ?? json['classe_terapeutica_id'] as String?,
      classeTerapeuticaNome: clas?['nome'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'codigo_siag': codigoSiag,
      'descritivo_tecnico': descritivoTecnico,
      'unidade': unidade,
      'exemplos': exemplos,
      'embalagem': embalagem,
      'cap': cap,
      'tipo': tipo,
      'cb': cb,
      'ce': ce,
      'pe': pe,
      'hosp': hosp,
      'ex': ex,
      'codigo_atc': codigoAtc,
      'atc': atc,
      'obs': obs,
      'status': status,
      if (dataAtualizacao != null)
        'data_atualizacao': dataAtualizacao!.toIso8601String(),
      'conservacao_id': conservacaoId,
      'atencao_especial_id': atencaoEspecialId,
      'classe_terapeutica_id': classeTerapeuticaId,
    };
  }

  CatmedModel copyWith({
    String? codigoSiag,
    String? descritivoTecnico,
    String? unidade,
    String? exemplos,
    String? embalagem,
    String? cap,
    String? tipo,
    String? cb,
    String? ce,
    String? pe,
    String? hosp,
    String? ex,
    String? codigoAtc,
    String? atc,
    String? obs,
    String? status,
    DateTime? dataAtualizacao,
    String? conservacaoId,
    String? conservacaoNome,
    String? atencaoEspecialId,
    String? atencaoEspecialNome,
    String? classeTerapeuticaId,
    String? classeTerapeuticaNome,
    bool clearConservacao = false,
    bool clearAtencao = false,
    bool clearClasse = false,
  }) {
    return CatmedModel(
      codigoSiag: codigoSiag ?? this.codigoSiag,
      descritivoTecnico: descritivoTecnico ?? this.descritivoTecnico,
      unidade: unidade ?? this.unidade,
      exemplos: exemplos ?? this.exemplos,
      embalagem: embalagem ?? this.embalagem,
      cap: cap ?? this.cap,
      tipo: tipo ?? this.tipo,
      cb: cb ?? this.cb,
      ce: ce ?? this.ce,
      pe: pe ?? this.pe,
      hosp: hosp ?? this.hosp,
      ex: ex ?? this.ex,
      codigoAtc: codigoAtc ?? this.codigoAtc,
      atc: atc ?? this.atc,
      obs: obs ?? this.obs,
      status: status ?? this.status,
      dataAtualizacao: dataAtualizacao ?? this.dataAtualizacao,
      conservacaoId: clearConservacao ? null : (conservacaoId ?? this.conservacaoId),
      conservacaoNome: clearConservacao ? null : (conservacaoNome ?? this.conservacaoNome),
      atencaoEspecialId: clearAtencao ? null : (atencaoEspecialId ?? this.atencaoEspecialId),
      atencaoEspecialNome: clearAtencao ? null : (atencaoEspecialNome ?? this.atencaoEspecialNome),
      classeTerapeuticaId: clearClasse ? null : (classeTerapeuticaId ?? this.classeTerapeuticaId),
      classeTerapeuticaNome: clearClasse ? null : (classeTerapeuticaNome ?? this.classeTerapeuticaNome),
    );
  }
}
