import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/relatorio_custos_excel_snapshot_model.dart';

const _table = 'relatorio_custos_excel_snapshot';
const _prefsKey = 'relatorio_custos_excel_snapshot_local_v1';

/// Persistência do snapshot (Supabase) com fallback em [SharedPreferences].
class RelatorioCustosExcelSnapshotRepository {
  final _supabase = Supabase.instance.client;

  Future<RelatorioCustosExcelSnapshotModel?> getRemoto(String usuarioId) async {
    try {
      final res = await _supabase
          .from(_table)
          .select()
          .eq('usuario_id', usuarioId)
          .maybeSingle();
      if (res == null) return null;
      return RelatorioCustosExcelSnapshotModel.fromJson(
        Map<String, dynamic>.from(res as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> salvarRemoto(RelatorioCustosExcelSnapshotModel model) async {
    final json = model.toJson()..remove('id');
    json['updated_at'] = DateTime.now().toUtc().toIso8601String();
    await _supabase.from(_table).upsert(
          json,
          onConflict: 'usuario_id',
        );
  }

  Future<void> excluirRemoto(String usuarioId) async {
    await _supabase.from(_table).delete().eq('usuario_id', usuarioId);
  }

  // --- Fallback local ---

  Future<RelatorioCustosExcelSnapshotModel?> getLocal() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_prefsKey);
    if (s == null || s.isEmpty) return null;
    try {
      final map = jsonDecode(s) as Map<String, dynamic>;
      return RelatorioCustosExcelSnapshotModel(
        usuarioId: map['usuario_id'] as String? ?? 'local',
        titulo: (map['titulo'] as String?) ?? '',
        nomeArquivo: map['nome_arquivo'] as String?,
        abaSelecionada: map['aba_selecionada'] as String?,
        linhaResumoIndex: map['linha_resumo_index'] as int?,
        arquivoBase64: map['arquivo_base64'] as String,
        updatedAt: map['updated_at'] != null
            ? DateTime.tryParse(map['updated_at'].toString())
            : null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> salvarLocal(RelatorioCustosExcelSnapshotModel model) async {
    final p = await SharedPreferences.getInstance();
    final map = {
      'usuario_id': model.usuarioId,
      'titulo': model.titulo,
      'nome_arquivo': model.nomeArquivo,
      'aba_selecionada': model.abaSelecionada,
      'linha_resumo_index': model.linhaResumoIndex,
      'arquivo_base64': model.arquivoBase64,
      'updated_at': DateTime.now().toIso8601String(),
    };
    await p.setString(_prefsKey, jsonEncode(map));
  }

  Future<void> excluirLocal() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_prefsKey);
  }
}
