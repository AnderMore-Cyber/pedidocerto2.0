import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/marca_fabricante_model.dart';

class MarcaFabricanteRepository {
  final _supabase = Supabase.instance.client;
  static const _table = 'marcas_fabricantes';

  Future<List<MarcaFabricanteModel>> getAll() async {
    final res = await _supabase.from(_table).select().order('nome');
    return (res as List).map((e) => MarcaFabricanteModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Busca marcas com nome similar (para avisar duplicata: ILIKE %termo%).
  Future<List<MarcaFabricanteModel>> getSimilares(String termo) async {
    if (termo.trim().isEmpty) return [];
    final t = termo.trim().toLowerCase();
    final res = await _supabase.from(_table).select().ilike('nome', '%$t%').limit(10);
    return (res as List).map((e) => MarcaFabricanteModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// Mesmo nome com trim + comparação sem diferenciar maiúsculas/minúsculas.
  Future<MarcaFabricanteModel?> getPorNomeNormalizado(String nome) async {
    final alvo = nome.trim().toLowerCase();
    if (alvo.isEmpty) return null;
    final res = await _supabase.from(_table).select();
    for (final e in res as List) {
      final m = MarcaFabricanteModel.fromJson(Map<String, dynamic>.from(e as Map));
      if (m.nome.trim().toLowerCase() == alvo) return m;
    }
    return null;
  }

  /// Alias de [getPorNomeNormalizado] (nome exato ignorando caixa).
  Future<MarcaFabricanteModel?> getPorNomeExato(String nome) =>
      getPorNomeNormalizado(nome);

  /// Quantidade de itens de ata que referenciam esta marca.
  Future<int> contarItensComMarca(String marcaId) async {
    final res = await _supabase
        .from('ata_credor_itens')
        .select('id')
        .eq('marca_fabricante_id', marcaId);
    return (res as List).length;
  }

  /// Atualiza todos os itens que usam [idOrigem] para [idDestino].
  Future<void> migrarReferenciasParaMarca(String idOrigem, String idDestino) async {
    if (idOrigem == idDestino) return;
    await _supabase
        .from('ata_credor_itens')
        .update({'marca_fabricante_id': idDestino}).eq('marca_fabricante_id', idOrigem);
  }

  Future<void> excluirPorId(String id) async {
    await _supabase.from(_table).delete().eq('id', id);
  }

  /// Se já existir nome equivalente, devolve o cadastro existente; senão insere.
  Future<MarcaFabricanteModel> insert(MarcaFabricanteModel m) async {
    final existente = await getPorNomeNormalizado(m.nome);
    if (existente != null) return existente;
    final json = m.toJson()..remove('id');
    final res = await _supabase.from(_table).insert(json).select().single();
    return MarcaFabricanteModel.fromJson(Map<String, dynamic>.from(res as Map));
  }
}
