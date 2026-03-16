import '../../salas_hospitalares/models/sala_hospitalar_model.dart';

/// Instância de sala em um bloco da unidade (ex.: Isolamento UTI 01, 02).
class UnidadeBlocoSalaModel {
  final String id;
  final String unidadeBlocoId;
  final String salaId;
  final String nomeInstancia;
  final int quantidadeLeitos;
  final int ordem;

  SalaHospitalarModel? sala;

  UnidadeBlocoSalaModel({
    required this.id,
    required this.unidadeBlocoId,
    required this.salaId,
    required this.nomeInstancia,
    this.quantidadeLeitos = 0,
    this.ordem = 0,
    this.sala,
  });

  factory UnidadeBlocoSalaModel.fromJson(Map<String, dynamic> json) {
    return UnidadeBlocoSalaModel(
      id: json['id'] as String? ?? '',
      unidadeBlocoId: json['unidade_bloco_id'] as String? ?? '',
      salaId: json['sala_id'] as String? ?? '',
      nomeInstancia: json['nome_instancia'] as String? ?? '',
      quantidadeLeitos: (json['quantidade_leitos'] as int?) ?? 0,
      ordem: (json['ordem'] as int?) ?? 0,
      sala: json['sala'] != null
          ? SalaHospitalarModel.fromJson(
              Map<String, dynamic>.from(json['sala'] as Map))
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'unidade_bloco_id': unidadeBlocoId,
        'sala_id': salaId,
        'nome_instancia': nomeInstancia,
        'quantidade_leitos': quantidadeLeitos,
        'ordem': ordem,
      };
}
