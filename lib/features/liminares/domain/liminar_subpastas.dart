import 'dart:convert';

/// Folha (2.º nível) da árvore de subpastas vinculada a um setor de referência da pasta.
///
/// Na árvore **assessoramento**, use [assessoresPastaUsuarioIds].
/// Na árvore **setor**, use [responsaveisSetorUsuarioIds].
///
/// Lista vazia na folha significa **herdar** os vínculos do nível da pasta em [LiminarSetor].
class LiminarSubpastaFolha {
  const LiminarSubpastaFolha({
    required this.id,
    required this.titulo,
    this.assessoresPastaUsuarioIds = const [],
    this.responsaveisSetorUsuarioIds = const [],
  });

  final String id;
  final String titulo;
  final List<String> assessoresPastaUsuarioIds;
  final List<String> responsaveisSetorUsuarioIds;

  LiminarSubpastaFolha copyWith({
    String? id,
    String? titulo,
    List<String>? assessoresPastaUsuarioIds,
    List<String>? responsaveisSetorUsuarioIds,
  }) {
    return LiminarSubpastaFolha(
      id: id ?? this.id,
      titulo: titulo ?? this.titulo,
      assessoresPastaUsuarioIds:
          assessoresPastaUsuarioIds ?? this.assessoresPastaUsuarioIds,
      responsaveisSetorUsuarioIds:
          responsaveisSetorUsuarioIds ?? this.responsaveisSetorUsuarioIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id.trim(),
        'titulo': titulo.trim(),
        if (assessoresPastaUsuarioIds.isNotEmpty)
          'assessores_pasta_usuario_ids': assessoresPastaUsuarioIds,
        if (responsaveisSetorUsuarioIds.isNotEmpty)
          'responsaveis_setor_usuario_ids': responsaveisSetorUsuarioIds,
      };

  static LiminarSubpastaFolha fromJson(Map<String, dynamic> m) {
    return LiminarSubpastaFolha(
      id: (m['id'] ?? '').toString().trim(),
      titulo: (m['titulo'] ?? '').toString().trim(),
      assessoresPastaUsuarioIds: _listaUuid(m['assessores_pasta_usuario_ids']),
      responsaveisSetorUsuarioIds:
          _listaUuid(m['responsaveis_setor_usuario_ids']),
    );
  }
}

/// 1.º nível da árvore (expandível na UI); filhos são folhas operacionais.
class LiminarSubpastaNivel1 {
  const LiminarSubpastaNivel1({
    required this.id,
    required this.titulo,
    this.filhos = const [],
  });

  final String id;
  final String titulo;
  final List<LiminarSubpastaFolha> filhos;

  LiminarSubpastaNivel1 copyWith({
    String? id,
    String? titulo,
    List<LiminarSubpastaFolha>? filhos,
  }) {
    return LiminarSubpastaNivel1(
      id: id ?? this.id,
      titulo: titulo ?? this.titulo,
      filhos: filhos ?? this.filhos,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id.trim(),
        'titulo': titulo.trim(),
        if (filhos.isNotEmpty) 'filhos': filhos.map((e) => e.toJson()).toList(),
      };

  static LiminarSubpastaNivel1 fromJson(Map<String, dynamic> m) {
    final rawFilhos = m['filhos'];
    final filhos = <LiminarSubpastaFolha>[];
    if (rawFilhos is List) {
      for (final e in rawFilhos) {
        if (e is Map<String, dynamic>) {
          filhos.add(LiminarSubpastaFolha.fromJson(e));
        } else if (e is Map) {
          filhos.add(LiminarSubpastaFolha.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return LiminarSubpastaNivel1(
      id: (m['id'] ?? '').toString().trim(),
      titulo: (m['titulo'] ?? '').toString().trim(),
      filhos: filhos,
    );
  }
}

List<String> _listaUuid(dynamic v) {
  if (v == null) return [];
  if (v is List) {
    return [
      for (final x in v)
        if (x != null) x.toString().trim(),
    ].where((s) => s.isNotEmpty).toList();
  }
  if (v is String) {
    final t = v.trim();
    if (t.isEmpty || t == '[]') return [];
    try {
      final dec = jsonDecode(t);
      return _listaUuid(dec);
    } catch (_) {}
  }
  return [];
}

({List<LiminarSubpastaNivel1> assessoramento, List<LiminarSubpastaNivel1> setor})
    parseLiminarSetorSubpastasJson(dynamic v) {
  if (v == null) {
    return (assessoramento: const [], setor: const []);
  }
  Map<String, dynamic>? m;
  if (v is Map<String, dynamic>) {
    m = v;
  } else if (v is Map) {
    m = Map<String, dynamic>.from(v);
  } else if (v is String) {
    final t = v.trim();
    if (t.isEmpty || t == '{}') {
      return (assessoramento: const [], setor: const []);
    }
    try {
      final dec = jsonDecode(t);
      if (dec is Map) m = Map<String, dynamic>.from(dec);
    } catch (_) {}
  }
  if (m == null) {
    return (assessoramento: const [], setor: const []);
  }

  List<LiminarSubpastaNivel1> parseArr(dynamic key) {
    final raw = m![key];
    if (raw is! List) return [];
    final out = <LiminarSubpastaNivel1>[];
    for (final e in raw) {
      if (e is Map<String, dynamic>) {
        out.add(LiminarSubpastaNivel1.fromJson(e));
      } else if (e is Map) {
        out.add(LiminarSubpastaNivel1.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    return out;
  }

  return (
    assessoramento: parseArr('assessoramento'),
    setor: parseArr('setor'),
  );
}

/// Serialização para `liminar_setores.subpastas_json` (jsonb).
Map<String, dynamic> liminarSetorSubpastasToJsonMap({
  required List<LiminarSubpastaNivel1> assessoramento,
  required List<LiminarSubpastaNivel1> setor,
}) {
  final out = <String, dynamic>{};
  if (assessoramento.isNotEmpty) {
    out['assessoramento'] = assessoramento.map((e) => e.toJson()).toList();
  }
  if (setor.isNotEmpty) {
    out['setor'] = setor.map((e) => e.toJson()).toList();
  }
  return out;
}

bool usuarioNoEscopoAssessorSubpasta({
  required LiminarSubpastaFolha folha,
  required List<String> assessoresPastaSetor,
  required String usuarioId,
}) {
  final uid = usuarioId.trim();
  if (uid.isEmpty) return false;
  final leaf = folha.assessoresPastaUsuarioIds
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  if (leaf.isEmpty) {
    return assessoresPastaSetor.any((x) => x.trim() == uid);
  }
  return leaf.any((x) => x == uid);
}

bool usuarioNoEscopoResponsavelSubpasta({
  required LiminarSubpastaFolha folha,
  required List<String> responsaveisSetor,
  required String usuarioId,
}) {
  final uid = usuarioId.trim();
  if (uid.isEmpty) return false;
  final leaf = folha.responsaveisSetorUsuarioIds
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  if (leaf.isEmpty) {
    final raiz = responsaveisSetor.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (raiz.isEmpty) return true;
    return raiz.any((x) => x == uid);
  }
  return leaf.any((x) => x == uid);
}
