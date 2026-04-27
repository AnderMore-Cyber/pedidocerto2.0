import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

const _tFluxo = 'fluxo_isometrico';
const _tMembro = 'fluxo_isometrico_membro';
const _tEvento = 'fluxo_isometrico_evento';

const String kDiagramaVazioJson = '{"versao":2,"nodos":[],"arestas":[]}';

/// Papel do usuario atual em relacao ao fluxo.
enum FluxoPapelEquipe { dono, editor, leitor }

class FluxoIsometricoListaItem {
  FluxoIsometricoListaItem({
    required this.id,
    required this.nome,
    required this.criadoEm,
    required this.atualizadoEm,
    required this.criadorId,
    required this.ehRascunho,
    required this.papel,
  });

  final String id;
  final String nome;
  final DateTime criadoEm;
  final DateTime atualizadoEm;
  final String criadorId;
  final bool ehRascunho;
  final FluxoPapelEquipe papel;

  bool get podeEditar => papel == FluxoPapelEquipe.dono || papel == FluxoPapelEquipe.editor;
}

class FluxoIsometricoDetalhe {
  FluxoIsometricoDetalhe({
    required this.id,
    required this.nome,
    required this.criadoEm,
    required this.criadorId,
    required this.diagramaJson,
    required this.ehRascunho,
    required this.papel,
  });

  final String id;
  final String nome;
  final DateTime criadoEm;
  final String criadorId;
  final String diagramaJson;
  final bool ehRascunho;
  final FluxoPapelEquipe papel;

  bool get podeEditar => papel == FluxoPapelEquipe.dono || papel == FluxoPapelEquipe.editor;
}

class FluxoMembroRow {
  FluxoMembroRow({
    required this.usuarioId,
    required this.podeEditar,
    this.nome,
    this.email,
  });

  final String usuarioId;
  final bool podeEditar;
  final String? nome;
  final String? email;
}

class FluxoIsometricoRepository {
  FluxoIsometricoRepository() : _c = Supabase.instance.client;

  final SupabaseClient _c;

  String? get _me => _c.auth.currentUser?.id;

  /// Filtro em `fluxo_isometrico_membro.usuario_id`: pode ser `auth.uid()` ou `public.usuarios.id`.
  PostgrestFilterBuilder<List<Map<String, dynamic>>> _aplicarFiltroMembroUsuario(
    PostgrestFilterBuilder<List<Map<String, dynamic>>> q,
    String authId,
    String? usuarioCadastroId,
  ) {
    final a = authId.trim();
    final p = usuarioCadastroId?.trim();
    if (p != null && p.isNotEmpty && p.toLowerCase() != a.toLowerCase()) {
      return q.or('usuario_id.eq.$a,usuario_id.eq.$p');
    }
    return q.eq('usuario_id', a);
  }

  FluxoPapelEquipe _papel(String criadorId, String? me, bool? membroPodeEditar) {
    if (me == null) return FluxoPapelEquipe.leitor;
    if (criadorId == me) return FluxoPapelEquipe.dono;
    if (membroPodeEditar == true) return FluxoPapelEquipe.editor;
    if (membroPodeEditar == false) return FluxoPapelEquipe.leitor;
    return FluxoPapelEquipe.dono;
  }

  /// Lista fluxos. [isAdministrador]: ve todos (RLS).
  Future<List<FluxoIsometricoListaItem>> listar({
    required bool apenasRascunhos,
    bool isAdministrador = false,
    String? usuarioCadastroId,
  }) async {
    final me = _me;
    if (me == null) return [];

    if (isAdministrador) {
      final all = await _c
          .from(_tFluxo)
          .select('id, nome, criado_em, atualizado_em, criador_id, eh_rascunho')
          .eq('eh_rascunho', apenasRascunhos)
          .order('atualizado_em', ascending: false);
      final out = <FluxoIsometricoListaItem>[];
      for (final e in (all as List<dynamic>)) {
        final f = Map<String, dynamic>.from(e as Map);
        final criador = f['criador_id'] as String;
        out.add(FluxoIsometricoListaItem(
          id: f['id'] as String,
          nome: f['nome'] as String? ?? '—',
          criadoEm: DateTime.parse(f['criado_em'] as String),
          atualizadoEm: DateTime.parse(f['atualizado_em'] as String),
          criadorId: criador,
          ehRascunho: f['eh_rascunho'] as bool? ?? true,
          papel: criador == me
              ? FluxoPapelEquipe.dono
              : FluxoPapelEquipe.editor,
        ));
      }
      return out;
    }

    final comoDono = await _c
        .from(_tFluxo)
        .select('id, nome, criado_em, atualizado_em, criador_id, eh_rascunho')
        .eq('criador_id', me)
        .eq('eh_rascunho', apenasRascunhos)
        .order('atualizado_em', ascending: false);

    final membroQ = await _aplicarFiltroMembroUsuario(
      _c.from(_tMembro).select('fluxo_id, pode_editar'),
      me,
      usuarioCadastroId,
    );

    final membroPode = <String, bool>{};
    for (final e in (membroQ as List<dynamic>)) {
      final r = Map<String, dynamic>.from(e as Map);
      membroPode[r['fluxo_id'] as String] = r['pode_editar'] as bool? ?? true;
    }
    final idsMembro = membroPode.keys.toList();

    final mapDono = <String, Map<String, dynamic>>{};
    for (final e in (comoDono as List<dynamic>)) {
      final m = Map<String, dynamic>.from(e as Map);
      mapDono[m['id'] as String] = m;
    }

    if (idsMembro.isNotEmpty) {
      final porMembro = await _c
          .from(_tFluxo)
          .select('id, nome, criado_em, atualizado_em, criador_id, eh_rascunho')
          .inFilter('id', idsMembro)
          .eq('eh_rascunho', apenasRascunhos);
      for (final e in (porMembro as List<dynamic>)) {
        final f = Map<String, dynamic>.from(e as Map);
        final id = f['id'] as String;
        if (mapDono.containsKey(id)) continue;
        mapDono[id] = f;
      }
    }

    final out = <FluxoIsometricoListaItem>[];
    for (final f in mapDono.values) {
      final id = f['id'] as String;
      final criador = f['criador_id'] as String;
      final mEd = criador == me ? true : membroPode[id];
      out.add(FluxoIsometricoListaItem(
        id: id,
        nome: f['nome'] as String? ?? '—',
        criadoEm: DateTime.parse(f['criado_em'] as String),
        atualizadoEm: DateTime.parse(f['atualizado_em'] as String),
        criadorId: criador,
        ehRascunho: f['eh_rascunho'] as bool? ?? true,
        papel: _papel(criador, me, mEd),
      ));
    }
    out.sort((a, b) => b.atualizadoEm.compareTo(a.atualizadoEm));
    return out;
  }

  Future<FluxoIsometricoDetalhe?> obter(
    String fluxoId, {
    bool isAdministrador = false,
    String? usuarioCadastroId,
  }) async {
    final me = _me;
    if (me == null) return null;
    final row = await _c
        .from(_tFluxo)
        .select('id, nome, criado_em, criador_id, diagrama_json, eh_rascunho')
        .eq('id', fluxoId)
        .maybeSingle();
    if (row == null) return null;
    final m = Map<String, dynamic>.from(row as Map);
    final criador = m['criador_id'] as String;
    FluxoPapelEquipe papel = FluxoPapelEquipe.leitor;
    if (criador == me) {
      papel = FluxoPapelEquipe.dono;
    } else if (isAdministrador) {
      papel = FluxoPapelEquipe.editor;
    } else {
      final mem = await _aplicarFiltroMembroUsuario(
        _c.from(_tMembro).select('pode_editar').eq('fluxo_id', fluxoId),
        me,
        usuarioCadastroId,
      ).maybeSingle();
      if (mem != null) {
        final pe = mem['pode_editar'] as bool? ?? true;
        papel = pe ? FluxoPapelEquipe.editor : FluxoPapelEquipe.leitor;
      } else {
        return null;
      }
    }
    final rawD = m['diagrama_json'];
    final json = rawD is String
        ? rawD
        : (rawD != null ? jsonEncode(rawD) : kDiagramaVazioJson);
    return FluxoIsometricoDetalhe(
      id: m['id'] as String,
      nome: m['nome'] as String? ?? '—',
      criadoEm: DateTime.parse(m['criado_em'] as String),
      criadorId: criador,
      diagramaJson: json,
      ehRascunho: m['eh_rascunho'] as bool? ?? true,
      papel: papel,
    );
  }

  /// Cria fluxo com nome obrigatorio; [criado_em] vem do banco.
  Future<String> criar({required String nome}) async {
    final me = _me;
    if (me == null) throw StateError('Nao autenticado');
    final id = const Uuid().v4();
    final map = jsonDecode(kDiagramaVazioJson) as Map<String, dynamic>;
    // Id gerado no cliente: evita depender de INSERT...RETURNING, que aplica
    // tambem a politica de SELECT a linha devolvida (RLS com funcoes definer).
    await _c.from(_tFluxo).insert({
      'id': id,
      'nome': nome.trim(),
      'criador_id': me,
      'diagrama_json': map,
      'eh_rascunho': true,
    });
    unawaited(registrarEventoIsometrico(
      fluxoId: id,
      tipo: 'fluxo_criado',
    ));
    return id;
  }

  Future<void> salvarDiagrama(String fluxoId, String json) async {
    final body = jsonDecode(json);
    if (body is! Map) return;
    await _c.from(_tFluxo).update({
      'diagrama_json': body,
      'atualizado_em': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', fluxoId);
  }

  Future<void> definirComoSalvo(String fluxoId) async {
    await _c.from(_tFluxo).update({
      'eh_rascunho': false,
      'atualizado_em': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', fluxoId);
  }

  Future<void> excluir(String fluxoId) async {
    await _c.from(_tFluxo).delete().eq('id', fluxoId);
  }

  /// Anexa evento (auditoria). Falhas são ignoradas no cliente.
  Future<void> registrarEventoIsometrico({
    required String fluxoId,
    required String tipo,
    Map<String, dynamic>? detalhe,
  }) async {
    final me = _me;
    if (me == null) return;
    try {
      await _c.from(_tEvento).insert({
        'fluxo_id': fluxoId,
        'usuario_id': me,
        'tipo': tipo,
        if (detalhe != null) 'detalhe': detalhe,
      });
    } catch (_) {
      // Tabela/RLS indisponível: não interrompe o fluxo
    }
  }

  Future<List<FluxoMembroRow>> listarMembros(String fluxoId) async {
    final res = await _c
        .from(_tMembro)
        .select('usuario_id, pode_editar')
        .eq('fluxo_id', fluxoId);
    final rows = <FluxoMembroRow>[];
    for (final e in (res as List<dynamic>)) {
      final m = Map<String, dynamic>.from(e as Map);
      final uid = m['usuario_id'] as String;
      final u = await _c.from('usuarios').select('nome, email').eq('id', uid).maybeSingle();
      String? nome;
      String? email;
      if (u != null) {
        final um = Map<String, dynamic>.from(u as Map);
        nome = um['nome'] as String?;
        email = um['email'] as String?;
      }
      rows.add(FluxoMembroRow(
        usuarioId: uid,
        podeEditar: m['pode_editar'] as bool? ?? true,
        nome: nome,
        email: email,
      ));
    }
    return rows;
  }

  Future<void> convidar({
    required String fluxoId,
    required String usuarioId,
    required bool podeEditar,
  }) async {
    final me = _me;
    if (me == null) return;
    final fluxo = await _c.from(_tFluxo).select('criador_id').eq('id', fluxoId).single();
    if ((fluxo['criador_id'] as String) == usuarioId) {
      return;
    }
    await _c.from(_tMembro).upsert(
      {
        'fluxo_id': fluxoId,
        'usuario_id': usuarioId,
        'pode_editar': podeEditar,
        'convidado_por': me,
        'convidado_em': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'fluxo_id,usuario_id',
    );
  }

  Future<void> removerMembro({required String fluxoId, required String usuarioId}) async {
    await _c
        .from(_tMembro)
        .delete()
        .eq('fluxo_id', fluxoId)
        .eq('usuario_id', usuarioId);
  }
}

/// Ajusta [podeEditar] e [podeExcluir] com regra de administrador global.
class FluxoPermissoes {
  const FluxoPermissoes._();

  static bool isAdminGeral(bool isAdministrador) => isAdministrador;

  static bool podeEditar({
    required bool isAdministrador,
    required String? meuId,
    required FluxoPapelEquipe papel,
  }) {
    if (isAdministrador) return true;
    if (meuId == null) return false;
    // Papel vem do servidor (dono / editor / leitor); não comparar `meuId` com `criador_id` (auth vs cadastro).
    return papel == FluxoPapelEquipe.dono || papel == FluxoPapelEquipe.editor;
  }

  static bool podeExcluir({
    required bool isAdministrador,
    required String? meuId,
    required FluxoPapelEquipe papel,
  }) {
    if (isAdministrador) return true;
    if (meuId == null) return false;
    return papel == FluxoPapelEquipe.dono || papel == FluxoPapelEquipe.editor;
  }

  static bool donoPodeGerirEquipe({
    required bool isAdministrador,
    required String? meuId,
    required FluxoPapelEquipe papel,
  }) {
    if (isAdministrador) return true;
    if (meuId == null) return false;
    return papel == FluxoPapelEquipe.dono;
  }
}
