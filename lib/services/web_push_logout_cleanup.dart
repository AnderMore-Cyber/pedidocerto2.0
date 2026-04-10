import 'package:flutter/foundation.dart' show kIsWeb;

import '../modules/notificacoes/repositories/web_push_subscription_repository.dart';

/// Remove inscrições push do usuário atual (chamar antes de `auth.signOut` na web).
Future<void> limparInscricoesPushWebAntesDoLogout() async {
  if (!kIsWeb) return;
  try {
    await WebPushSubscriptionRepository().removeCurrentUserSubscriptions();
  } catch (_) {}
}
