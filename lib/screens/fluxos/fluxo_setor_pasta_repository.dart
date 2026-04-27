import 'package:supabase_flutter/supabase_flutter.dart';

const _tSetor = 'fluxo_setor';
const _tPasta = 'fluxo_pasta';

class FluxoSetorRow {
  FluxoSetorRow({required this.id, required this.nome, required this.criadoEm});

  final String id;
  final String nome;
  final DateTime criadoEm;
}

class FluxoPastaRow {
  FluxoPastaRow({
    required this.id,
    required this.setorId,
    required this.nome,
    required this.criadoEm,
  });

  final String id;
  final String setorId;
  final String nome;
  final DateTime criadoEm;
}

/// Setores e pastas (tabelas `fluxo_setor` / `fluxo_pasta`) para nós tipo pasta no diagrama.
class FluxoSetorPastaRepository {
  FluxoSetorPastaRepository() : _c = Supabase.instance.client;

  final SupabaseClient _c;

  String? get _me => _c.auth.currentUser?.id;

  /// Setores visíveis pelo RLS (próprios + do criador de fluxos em que o utilizador participa).
  Future<List<FluxoSetorRow>> listarSetores() async {
    final me = _me;
    if (me == null) return [];
    final q = await _c.from(_tSetor).select('id, nome, criado_em').order('nome');
    final out = <FluxoSetorRow>[];
    for (final e in (q as List<dynamic>)) {
      final m = Map<String, dynamic>.from(e as Map);
      out.add(FluxoSetorRow(
        id: m['id'] as String,
        nome: m['nome'] as String? ?? '—',
        criadoEm: DateTime.parse(m['criado_em'] as String),
      ));
    }
    return out;
  }

  Future<String> criarSetor(String nome) async {
    final me = _me;
    if (me == null) throw StateError('Nao autenticado');
    final t = nome.trim();
    if (t.isEmpty) throw ArgumentError('Nome vazio');
    final ins = await _c
        .from(_tSetor)
        .insert({'nome': t, 'criador_id': me})
        .select('id')
        .single();
    return ins['id'] as String;
  }

  Future<void> excluirSetor(String setorId) async {
    await _c.from(_tSetor).delete().eq('id', setorId);
  }

  Future<List<FluxoPastaRow>> listarPastasDoSetor(String setorId) async {
    final q = await _c
        .from(_tPasta)
        .select('id, setor_id, nome, criado_em')
        .eq('setor_id', setorId)
        .order('nome');
    final out = <FluxoPastaRow>[];
    for (final e in (q as List<dynamic>)) {
      final m = Map<String, dynamic>.from(e as Map);
      out.add(FluxoPastaRow(
        id: m['id'] as String,
        setorId: m['setor_id'] as String,
        nome: m['nome'] as String? ?? '—',
        criadoEm: DateTime.parse(m['criado_em'] as String),
      ));
    }
    return out;
  }

  Future<List<FluxoPastaRow>> listarTodasPastasDoUsuario() async {
    final setores = await listarSetores();
    if (setores.isEmpty) return [];
    final ids = setores.map((s) => s.id).toList();
    // Uma query por setor fica simples; com poucos setores, inFilter em lotes.
    final all = <FluxoPastaRow>[];
    for (var i = 0; i < ids.length; i += 50) {
      final fim = (i + 50 < ids.length) ? i + 50 : ids.length;
      final lote = ids.sublist(i, fim);
      final q = await _c
          .from(_tPasta)
          .select('id, setor_id, nome, criado_em')
          .inFilter('setor_id', lote)
          .order('nome');
      for (final e in (q as List<dynamic>)) {
        final m = Map<String, dynamic>.from(e as Map);
        all.add(FluxoPastaRow(
          id: m['id'] as String,
          setorId: m['setor_id'] as String,
          nome: m['nome'] as String? ?? '—',
          criadoEm: DateTime.parse(m['criado_em'] as String),
        ));
      }
    }
    all.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    return all;
  }

  Future<String> criarPasta({required String setorId, required String nome}) async {
    final t = nome.trim();
    if (t.isEmpty) throw ArgumentError('Nome vazio');
    final ins = await _c
        .from(_tPasta)
        .insert({'setor_id': setorId, 'nome': t})
        .select('id')
        .single();
    return ins['id'] as String;
  }

  Future<void> excluirPasta(String pastaId) async {
    await _c.from(_tPasta).delete().eq('id', pastaId);
  }

  /// Nome de exibição: "Setor / Pasta"
  Future<String?> nomePastaComposto(String pastaId) async {
    final row = await _c
        .from(_tPasta)
        .select('nome, setor_id')
        .eq('id', pastaId)
        .maybeSingle();
    if (row == null) return null;
    final m = Map<String, dynamic>.from(row as Map);
    final sid = m['setor_id'] as String;
    final s = await _c.from(_tSetor).select('nome').eq('id', sid).maybeSingle();
    final setorNome = s != null ? (Map<String, dynamic>.from(s as Map)['nome'] as String? ?? '') : '';
    return '$setorNome / ${m['nome']?.toString() ?? '—'}';
  }
}
