import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Histórico local de descrições de insumos (cadastro manual) para sugerir nas próximas liminares.
class LiminarInsumoDescricoesPrefs {
  LiminarInsumoDescricoesPrefs._();

  static const _key = 'sis_liminar_insumo_descricoes_v1';
  static const _maxItens = 500;

  static String _norm(String s) {
    return s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  static Future<List<String>> carregar() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final dec = jsonDecode(raw);
      if (dec is! List) return [];
      return dec.map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList();
    } catch (_) {
      return [];
    }
  }

  /// Grava uso recente (remove duplicata case-insensitive, mantém ordem MRU).
  static Future<void> registrar(String descricao) async {
    final d = descricao.trim();
    if (d.isEmpty) return;
    final p = await SharedPreferences.getInstance();
    var list = await carregar();
    final alvo = _norm(d);
    list.removeWhere((e) => _norm(e) == alvo);
    list.insert(0, d);
    if (list.length > _maxItens) {
      list = list.sublist(0, _maxItens);
    }
    await p.setString(_key, jsonEncode(list));
  }

  /// Mescla [persistidas] com textos extras (ex.: já adicionados nesta liminar), sem duplicar.
  static List<String> mesclarMRU(List<String> persistidas, List<String> extras) {
    final visto = <String>{};
    final out = <String>[];
    void add(String s) {
      final n = _norm(s);
      if (n.isEmpty || visto.contains(n)) return;
      visto.add(n);
      out.add(s.trim());
    }
    for (final e in extras) {
      add(e);
    }
    for (final e in persistidas) {
      add(e);
    }
    return out;
  }

  /// Compatibilidade: todas as palavras de [query] devem aparecer na descrição (ordem livre).
  /// Troca um texto no histórico local (ex.: corrigir grafia) sem duplicar o novo.
  static Future<void> substituirTextoNaListaLocal(String descricaoAtual, String descricaoNova) async {
    final a = descricaoAtual.trim();
    final n = descricaoNova.trim();
    if (a.isEmpty || n.isEmpty || a == n) return;
    final p = await SharedPreferences.getInstance();
    var list = await carregar();
    final normA = _norm(a);
    final normN = _norm(n);
    list = [
      for (final s in list)
        if (_norm(s) != normA) s,
    ];
    list.removeWhere((s) => _norm(s) == normN);
    list.insert(0, n);
    if (list.length > _maxItens) {
      list = list.sublist(0, _maxItens);
    }
    await p.setString(_key, jsonEncode(list));
  }

  static List<String> sugerir(String query, List<String> todas) {
    final t = _norm(query);
    if (t.isEmpty) return todas.take(12).toList();
    final words = t.split(' ').where((w) => w.isNotEmpty).toList();
    bool match(String desc) {
      final d = _norm(desc);
      for (final w in words) {
        if (!d.contains(w)) return false;
      }
      return true;
    }
    final scored = <({String s, int score})>[];
    for (var i = 0; i < todas.length; i++) {
      final s = todas[i];
      if (!match(s)) continue;
      final d = _norm(s);
      var score = (1000 - i).clamp(0, 1000);
      if (d.startsWith(t)) {
        score += 200;
      } else if (words.isNotEmpty && d.startsWith(words.first)) {
        score += 80;
      }
      scored.add((s: s, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((e) => e.s).take(20).toList();
  }
}
