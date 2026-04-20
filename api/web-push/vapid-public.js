/**
 * Exponibiliza a chave pública VAPID para o cliente web.
 * Pode vir de WEB_PUSH_VAPID_PUBLIC_KEY (Vercel) ou VAPID_PUBLIC_KEY.
 */
module.exports = async (_req, res) => {
  const vapidPublicKey =
    process.env.WEB_PUSH_VAPID_PUBLIC_KEY || process.env.VAPID_PUBLIC_KEY || '';

  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Cache-Control', 'public, max-age=60, s-maxage=300');
  res.setHeader('Content-Type', 'application/json');

  if (!vapidPublicKey) {
    res.statusCode = 503;
    return res.end(JSON.stringify({ error: 'vapid_public_key_missing' }));
  }

  res.statusCode = 200;
  return res.end(JSON.stringify({ vapidPublicKey }));
};
