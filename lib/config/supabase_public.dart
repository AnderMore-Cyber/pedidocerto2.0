/// URL do projeto Supabase (Auth, PostgREST, etc.). Única fonte para web e app.
const String kSupabaseUrl = 'https://bwdyzdhguwknbcagdado.supabase.co';

/// Endpoint leve (GET) para testar no navegador se a rede alcança o Auth.
String get kSupabaseAuthHealthUrl => '$kSupabaseUrl/auth/v1/health';
