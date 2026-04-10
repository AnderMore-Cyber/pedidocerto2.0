/// Chave pública VAPID (mesmo valor do secret `VAPID_PUBLIC_KEY` na Edge Function).
/// Build: `--dart-define=WEB_PUSH_VAPID_PUBLIC_KEY=BCh...` (par da chave privada no Supabase).
const String kWebPushVapidPublicKey = String.fromEnvironment(
  'WEB_PUSH_VAPID_PUBLIC_KEY',
  defaultValue: '',
);
