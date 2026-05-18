import 'package:supabase_flutter/supabase_flutter.dart';

/// Resolve a URL de incorporação do Looker (Supabase), sem constante no código Dart.
///
/// **Limite:** na aba Rede / DevTools o valor ainda aparece após o carregamento (JSON Supabase
/// e `iframe.src`). Não existe mascaramento completo só no front-end.
class SisLiminarLookerEmbedRepository {
  SisLiminarLookerEmbedRepository._();
  static final SisLiminarLookerEmbedRepository instance =
      SisLiminarLookerEmbedRepository._();

  Uri? _cache;

  /// Opcional: `--dart-define=SIS_LIMINAR_LOOKER_EMBED=https://...` (ex.: CI/local sem linha na tabela).
  static const String _dartDefineUrl = String.fromEnvironment(
    'SIS_LIMINAR_LOOKER_EMBED',
    defaultValue: '',
  );

  void invalidateCache() => _cache = null;

  Future<Uri?> resolveEmbedUri({bool forceRefresh = false}) async {
    if (!forceRefresh && _cache != null) return _cache;

    final fromDefine = _dartDefineUrl.trim();
    if (fromDefine.isNotEmpty) {
      final u = Uri.tryParse(fromDefine);
      _cache = u;
      return u;
    }

    try {
      final row = await Supabase.instance.client
          .from('sis_liminar_embed_settings')
          .select('looker_liminares_embed_url')
          .eq('id', 1)
          .maybeSingle();

      final raw = row?['looker_liminares_embed_url'] as String?;
      final s = raw?.trim();
      if (s == null || s.isEmpty) {
        _cache = null;
        return null;
      }
      final u = Uri.tryParse(s);
      _cache = u;
      return u;
    } catch (_) {
      _cache = null;
      return null;
    }
  }
}
