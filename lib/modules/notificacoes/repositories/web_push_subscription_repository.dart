import 'package:supabase_flutter/supabase_flutter.dart';

class WebPushSubscriptionRepository {
  WebPushSubscriptionRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<void> upsertCurrentUserSubscription({
    required Map<String, String> subscription,
    String? userAgent,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    final ep = subscription['endpoint'];
    final p256 = subscription['p256dh'];
    final auth = subscription['auth'];
    if (ep == null || p256 == null || auth == null) return;

    await _client.from('web_push_subscriptions').upsert(
      {
        'user_id': uid,
        'endpoint': ep,
        'p256dh': p256,
        'auth': auth,
        'user_agent': userAgent,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'user_id,endpoint',
    );
  }

  Future<void> removeCurrentUserSubscriptions() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    await _client.from('web_push_subscriptions').delete().eq('user_id', uid);
  }
}
