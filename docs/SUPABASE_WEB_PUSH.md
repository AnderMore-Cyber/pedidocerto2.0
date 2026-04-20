# Notificações Web Push (Supabase + Flutter Web)

Fluxo atual: **solicitação de módulo SES** e **aprovação de módulo** disparam a Edge Function `web-push-notify`, que envia payload JSON para os endpoints registrados em `public.web_push_subscriptions`.

## 1. Banco de dados

Aplicar a migração (ou equivalente):

- `supabase/migrations/20260410190000_web_push_subscriptions.sql`

Tabela `web_push_subscriptions`:

- `user_id` referencia `auth.users(id)` — no projeto, o mesmo UUID deve existir em `public.usuarios`.
- RLS: cada usuário autenticado só lê/escreve as próprias linhas.

## 2. Chaves VAPID

Gerar par (exemplo com `web-push`):

```bash
npx web-push generate-vapid-keys
```

- **Chave pública**: repasse ao build da web (`WEB_PUSH_VAPID_PUBLIC_KEY` / `--dart-define=WEB_PUSH_VAPID_PUBLIC_KEY=...`), alinhada ao que estiver no Supabase.
- **Chave privada**: apenas no servidor (Edge Function), **nunca** no cliente.

**Subject** (contato do remetente, exigido pelo VAPID), por exemplo:

`mailto:ti@seudominio.gov.br`

## 3. Secrets da Edge Function (projeto hospedado)

No painel Supabase: **Project Settings → Edge Functions → Secrets** (ou CLI):

```bash
supabase secrets set VAPID_PUBLIC_KEY="..." VAPID_PRIVATE_KEY="..." VAPID_SUBJECT="mailto:..."
```

Variáveis `SUPABASE_URL`, `SUPABASE_ANON_KEY` e `SUPABASE_SERVICE_ROLE_KEY` já são injetadas automaticamente na função.

## 4. Publicar a função

```bash
supabase functions deploy web-push-notify
```

Localmente (com secrets no `.env` ou `supabase secrets`):

```bash
supabase functions serve web-push-notify
```

`config.toml` define `[functions.web-push-notify] verify_jwt = true`: o cliente deve chamar `functions.invoke` **com sessão autenticada** (o app já envia o JWT).

## 5. Build Flutter Web

- Definir `WEB_PUSH_VAPID_PUBLIC_KEY` (igual ao secret `VAPID_PUBLIC_KEY`).
- Deploy em **HTTPS** (requisito do Push API).
- Service worker: `web/pedido_certo_push_sw.js` (registrado por `WebPushBrowser`).

### Vercel (recomendado)

Além do build, o app agora tenta buscar a chave em runtime via:

- `GET /api/web-push/vapid-public` (arquivo `api/web-push/vapid-public.js`)

Portanto, no projeto Vercel configure:

- `WEB_PUSH_VAPID_PUBLIC_KEY=<chave_publica>`

Isso evita rebuild quando só a chave pública muda e simplifica ativação em web mobile.

## 6. Comportamento esperado

| Evento no app | `kind` | Destinatários |
|---------------|--------|----------------|
| Usuário solicita módulo (após gravar `modulos_solicitados`) | `modulo_solicitacao` | Administradores / admins do módulo |
| Admin aprova módulo (após gravar `modulos_liberados`) | `modulo_aprovado` | Usuário aprovado |

Payload recebido pelo SW: `{ "title", "body", "url" }` (JSON texto).

## 7. Verificação rápida

1. Migração aplicada e RLS sem erro ao fazer upsert logado.
2. Secrets VAPID definidos; deploy da função sem erro 503 (“Servidor sem VAPID configurado”).
3. Build web com `--dart-define=WEB_PUSH_VAPID_PUBLIC_KEY=...` **ou** variável na Vercel para `/api/web-push/vapid-public`.
4. Navegador: permissão de notificação concedida; inscrição salva em `web_push_subscriptions`.
5. Em caso de falha, ver console (app imprime `web-push-notify (...)` em debug) e logs da função no painel Supabase.
