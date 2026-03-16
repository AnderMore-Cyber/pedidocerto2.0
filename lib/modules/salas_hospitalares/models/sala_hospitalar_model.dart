/// Sala hospitalar vinculada a um bloco: gases, área mínima, exigências sanitárias.
class SalaHospitalarModel {
  final String id;
  final String idBloco;
  final String nomeSala;
  final String? tipoRisco;
  final String? dependenciaDireta;
  final String? areaMinM2;
  final String? gasesMedicinais;
  final String? exigenciaSanitaria;
  final String? fonteNormativa;

  SalaHospitalarModel({
    required this.id,
    required this.idBloco,
    required this.nomeSala,
    this.tipoRisco,
    this.dependenciaDireta,
    this.areaMinM2,
    this.gasesMedicinais,
    this.exigenciaSanitaria,
    this.fonteNormativa,
  });

  factory SalaHospitalarModel.fromJson(Map<String, dynamic> json) {
    return SalaHospitalarModel(
      id: json['id'] as String? ?? '',
      idBloco: json['id_bloco'] as String? ?? '',
      nomeSala: json['nome_sala'] as String? ?? '',
      tipoRisco: json['tipo_risco'] as String?,
      dependenciaDireta: json['dependencia_direta'] as String?,
      areaMinM2: json['area_min_m2'] as String?,
      gasesMedicinais: json['gases_medicinais'] as String?,
      exigenciaSanitaria: json['exigencia_sanitaria'] as String?,
      fonteNormativa: json['fonte_normativa'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'id_bloco': idBloco,
      'nome_sala': nomeSala,
      'tipo_risco': tipoRisco,
      'dependencia_direta': dependenciaDireta,
      'area_min_m2': areaMinM2,
      'gases_medicinais': gasesMedicinais,
      'exigencia_sanitaria': exigenciaSanitaria,
      'fonte_normativa': fonteNormativa,
    };
  }
}
