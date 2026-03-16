/// Cadastro mestre de bloco hospitalar: interdependência, risco, complexidade, porte e fontes normativas.
class BlocoHospitalarModel {
  final String id;
  final String nomeBloco;
  final String? classificacao;
  final String? tipoRisco;
  final String? complexidade;
  final String? porteSugerido;
  final String? qdeLeitosMin;
  final String? blocosDependentes;
  final String? descricaoTecnica;
  final String? motivoInclusao;
  final String? especialidadesIndicadas;
  final String? fonteNormativa;
  final String? acessoRestrito;
  final String? climatizacaoEspecial;
  final String? gasesMedicinais;

  BlocoHospitalarModel({
    required this.id,
    required this.nomeBloco,
    this.classificacao,
    this.tipoRisco,
    this.complexidade,
    this.porteSugerido,
    this.qdeLeitosMin,
    this.blocosDependentes,
    this.descricaoTecnica,
    this.motivoInclusao,
    this.especialidadesIndicadas,
    this.fonteNormativa,
    this.acessoRestrito,
    this.climatizacaoEspecial,
    this.gasesMedicinais,
  });

  factory BlocoHospitalarModel.fromJson(Map<String, dynamic> json) {
    return BlocoHospitalarModel(
      id: json['id'] as String? ?? '',
      nomeBloco: json['nome_bloco'] as String? ?? '',
      classificacao: json['classificacao'] as String?,
      tipoRisco: json['tipo_risco'] as String?,
      complexidade: json['complexidade'] as String?,
      porteSugerido: json['porte_sugerido'] as String?,
      qdeLeitosMin: json['qde_leitos_min'] as String?,
      blocosDependentes: json['blocos_dependentes'] as String?,
      descricaoTecnica: json['descricao_tecnica'] as String?,
      motivoInclusao: json['motivo_inclusao'] as String?,
      especialidadesIndicadas: json['especialidades_indicadas'] as String?,
      fonteNormativa: json['fonte_normativa'] as String?,
      acessoRestrito: json['acesso_restrito'] as String?,
      climatizacaoEspecial: json['climatizacao_especial'] as String?,
      gasesMedicinais: json['gases_medicinais'] as String?,
    );
  }
}
