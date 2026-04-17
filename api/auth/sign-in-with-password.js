/**
 * Login por senha via mesmo domínio do app (Vercel → Supabase).
 * Contorna bloqueios de rede/DNS no celular ao host *.supabase.co.
 *
 * Variáveis opcionais na Vercel: SUPABASE_URL, SUPABASE_ANON_KEY
 * (se omitidas, usam o mesmo projeto do app Flutter).
 */
const SUPABASE_URL =
  process.env.SUPABASE_URL || 'https://bwdyzdhguwknbcagdado.supabase.co';
const SUPABASE_ANON_KEY =
  process.env.SUPABASE_ANON_KEY ||
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJ3ZHl6ZGhndXdrbmJjYWdkYWRvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzIxMjc4MTIsImV4cCI6MjA4NzcwMzgxMn0.K8r2jN4b9AH6fev9zUfQ5yJa7hb42MvepC78dPAkXtw';

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

  if (req.method === 'OPTIONS') {
    res.statusCode = 204;
    return res.end();
  }

  if (req.method !== 'POST') {
    res.statusCode = 405;
    res.setHeader('Content-Type', 'application/json');
    return res.end(JSON.stringify({ error: 'method_not_allowed' }));
  }

  let body = req.body;
  if (typeof body === 'string') {
    try {
      body = JSON.parse(body || '{}');
    } catch (_) {
      body = {};
    }
  }
  const email = body && String(body.email || '').trim().toLowerCase();
  const password = body && body.password != null ? String(body.password) : '';
  if (!email || !password) {
    res.statusCode = 400;
    res.setHeader('Content-Type', 'application/json');
    return res.end(JSON.stringify({ error: 'missing_credentials' }));
  }

  const base = String(SUPABASE_URL).replace(/\/$/, '');
  const tokenUrl = `${base}/auth/v1/token?grant_type=password`;

  try {
    const r = await fetch(tokenUrl, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        apikey: SUPABASE_ANON_KEY,
        Authorization: `Bearer ${SUPABASE_ANON_KEY}`,
        'X-Client-Info': 'vercel-same-origin-login',
      },
      body: JSON.stringify({ email, password }),
    });
    const text = await r.text();
    res.statusCode = r.status;
    res.setHeader('Content-Type', 'application/json');
    return res.end(text);
  } catch (e) {
    res.statusCode = 502;
    res.setHeader('Content-Type', 'application/json');
    return res.end(
      JSON.stringify({
        error: 'proxy_upstream',
        message: e && e.message ? String(e.message) : String(e),
      }),
    );
  }
};
