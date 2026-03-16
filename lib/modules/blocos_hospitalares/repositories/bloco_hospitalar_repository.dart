import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/bloco_hospitalar_model.dart';

class BlocoHospitalarRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'blocos_hospitalares';

  Future<List<BlocoHospitalarModel>> getAll() async {
    final res = await _supabase.from(_table).select().order('nome_bloco');
    return (res as List)
        .map((e) =>
            BlocoHospitalarModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<BlocoHospitalarModel?> getById(String id) async {
    final res =
        await _supabase.from(_table).select().eq('id', id).maybeSingle();
    return res == null
        ? null
        : BlocoHospitalarModel.fromJson(
            Map<String, dynamic>.from(res as Map));
  }
}
