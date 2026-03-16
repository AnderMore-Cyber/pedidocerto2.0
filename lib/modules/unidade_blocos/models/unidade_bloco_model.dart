import '../../blocos_hospitalares/models/bloco_hospitalar_model.dart';

/// Bloco vinculado a uma unidade hospitalar.
class UnidadeBlocoModel {
  final String id;
  final String unidadeId;
  final String blocoId;
  final int ordem;

  BlocoHospitalarModel? bloco;

  UnidadeBlocoModel({
    required this.id,
    required this.unidadeId,
    required this.blocoId,
    this.ordem = 0,
    this.bloco,
  });

  factory UnidadeBlocoModel.fromJson(Map<String, dynamic> json) {
    return UnidadeBlocoModel(
      id: json['id'] as String? ?? '',
      unidadeId: json['unidade_id'] as String? ?? '',
      blocoId: json['bloco_id'] as String? ?? '',
      ordem: (json['ordem'] as int?) ?? 0,
      bloco: json['bloco'] != null
          ? BlocoHospitalarModel.fromJson(
              Map<String, dynamic>.from(json['bloco'] as Map))
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'unidade_id': unidadeId,
        'bloco_id': blocoId,
        'ordem': ordem,
      };

  UnidadeBlocoModel copyWith({BlocoHospitalarModel? bloco}) {
    return UnidadeBlocoModel(
      id: id,
      unidadeId: unidadeId,
      blocoId: blocoId,
      ordem: ordem,
      bloco: bloco ?? this.bloco,
    );
  }
}
