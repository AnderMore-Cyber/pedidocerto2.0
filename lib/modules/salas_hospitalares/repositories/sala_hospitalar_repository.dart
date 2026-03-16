import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sala_hospitalar_model.dart';

class SalaHospitalarRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'salas_hospitalares';

  Future<List<SalaHospitalarModel>> getAll() async {
    final res = await _supabase.from(_table).select().order('nome_sala');
    return (res as List)
        .map((e) =>
            SalaHospitalarModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<SalaHospitalarModel>> getByBlocoId(String idBloco) async {
    final res = await _supabase
        .from(_table)
        .select()
        .eq('id_bloco', idBloco)
        .order('nome_sala');
    return (res as List)
        .map((e) =>
            SalaHospitalarModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<SalaHospitalarModel?> getById(String id) async {
    final res = await _supabase.from(_table).select().eq('id', id).maybeSingle();
    return res == null
        ? null
        : SalaHospitalarModel.fromJson(
            Map<String, dynamic>.from(res as Map));
  }

  Future<SalaHospitalarModel> insert(SalaHospitalarModel s) async {
    final res =
        await _supabase.from(_table).insert(s.toJson()).select().single();
    return SalaHospitalarModel.fromJson(
        Map<String, dynamic>.from(res as Map));
  }

  Future<SalaHospitalarModel> update(SalaHospitalarModel s) async {
    final res = await _supabase
        .from(_table)
        .update(s.toJson())
        .eq('id', s.id)
        .select()
        .single();
    return SalaHospitalarModel.fromJson(
        Map<String, dynamic>.from(res as Map));
  }

  Future<void> delete(String id) async {
    await _supabase.from(_table).delete().eq('id', id);
  }
}
