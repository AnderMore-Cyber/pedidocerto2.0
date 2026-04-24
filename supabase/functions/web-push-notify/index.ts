// Envia Web Push (VAPID) para administradores ou usuário aprovado.
// Secrets: VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, VAPID_SUBJECT (ex.: mailto:ti@ses.mt.gov.br)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import webpush from "https://esm.sh/web-push@3.6.7";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function tituloModulo(id: string): string {
  const m: Record<string, string> = {
    sigma_h: "Macro Sigma-H",
    projetos_ses: "Gerenciamento de Projetos",
    juridica_ses: "Gestão Jurídica",
    pessoas_ses: "Gestão de Pessoas",
  };
  return m[id] ?? id;
}

function canApproveModule(caller: Record<string, unknown>, moduloId: string): boolean {
  if (caller.perfil_sistema === "administrador") return true;
  if (moduloId === "projetos_ses" && caller.admin_modulo_projetos === true) return true;
  if (moduloId === "juridica_ses" && caller.admin_modulo_juridica === true) return true;
  if (moduloId === "pessoas_ses" && caller.admin_modulo_pessoas === true) return true;
  return false;
}

async function fetchAdminsForModulo(
  admin: ReturnType<typeof createClient>,
  moduloId: string,
): Promise<string[]> {
  let q = admin.from("usuarios").select("id");
  if (moduloId === "sigma_h") {
    q = q.eq("perfil_sistema", "administrador");
  } else if (moduloId === "projetos_ses") {
    q = q.or("perfil_sistema.eq.administrador,admin_modulo_projetos.eq.true");
  } else if (moduloId === "juridica_ses") {
    q = q.or("perfil_sistema.eq.administrador,admin_modulo_juridica.eq.true");
  } else if (moduloId === "pessoas_ses") {
    q = q.or("perfil_sistema.eq.administrador,admin_modulo_pessoas.eq.true");
  } else {
    return [];
  }
  const { data, error } = await q;
  if (error || !data) return [];
  return (data as { id: string }[]).map((r) => r.id).filter(Boolean);
}

/** NULL ou ausente = aceita todos os módulos (legado). */
function usuarioQuerNotificacaoDoModulo(
  prefs: string[] | null | undefined,
  moduloId: string,
): boolean {
  if (prefs == null) return true;
  return prefs.includes(moduloId);
}

async function fetchPushModuloPrefs(
  admin: ReturnType<typeof createClient>,
  userIds: string[],
): Promise<Map<string, string[] | null>> {
  const m = new Map<string, string[] | null>();
  if (userIds.length === 0) return m;
  const uniq = [...new Set(userIds)];
  const { data } = await admin
    .from("usuarios")
    .select("id, push_notification_modulos")
    .in("id", uniq);
  for (const row of data ?? []) {
    const id = row.id as string;
    const p = row.push_notification_modulos as string[] | null | undefined;
    m.set(id, p ?? null);
  }
  return m;
}

async function sendToUsers(
  admin: ReturnType<typeof createClient>,
  userIds: string[],
  moduloScope: string,
  payload: { title: string; body: string; url: string },
) {
  if (userIds.length === 0) return;
  const uniq = [...new Set(userIds)];
  const prefsMap = await fetchPushModuloPrefs(admin, uniq);
  const filtrados = uniq.filter((id) =>
    usuarioQuerNotificacaoDoModulo(prefsMap.get(id), moduloScope)
  );
  if (filtrados.length === 0) return;
  const { data: rows } = await admin
    .from("web_push_subscriptions")
    .select("id, user_id, endpoint, p256dh, auth")
    .in("user_id", filtrados);
  if (!rows?.length) return;

  const bodyStr = JSON.stringify(payload);

  for (const row of rows as Array<{
    id: string;
    endpoint: string;
    p256dh: string;
    auth: string;
  }>) {
    const sub = {
      endpoint: row.endpoint,
      keys: { p256dh: row.p256dh, auth: row.auth },
    };
    try {
      await webpush.sendNotification(sub, bodyStr, { TTL: 86400 });
    } catch (err: unknown) {
      const status = (err as { statusCode?: number })?.statusCode;
      if (status === 404 || status === 410) {
        await admin.from("web_push_subscriptions").delete().eq("id", row.id);
      }
      console.warn("webpush fail", row.endpoint, err);
    }
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: cors });
  }

  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Use POST" }), {
      status: 405,
      headers: { ...cors, "Content-Type": "application/json" },
    });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const pub = Deno.env.get("VAPID_PUBLIC_KEY") ?? "";
    const priv = Deno.env.get("VAPID_PRIVATE_KEY") ?? "";
    const subject = Deno.env.get("VAPID_SUBJECT") ?? "mailto:noreply@localhost";

    if (!pub || !priv) {
      console.error("VAPID keys ausentes");
      return new Response(
        JSON.stringify({ error: "Servidor sem VAPID configurado" }),
        { status: 503, headers: { ...cors, "Content-Type": "application/json" } },
      );
    }

    webpush.setVapidDetails(subject, pub, priv);

    const authHeader = req.headers.get("Authorization") ?? "";
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const { data: userData, error: userErr } = await userClient.auth.getUser();
    if (userErr || !userData?.user) {
      return new Response(JSON.stringify({ error: "Não autenticado" }), {
        status: 401,
        headers: { ...cors, "Content-Type": "application/json" },
      });
    }
    const uid = userData.user.id;

    const admin = createClient(supabaseUrl, serviceKey);
    const body = await req.json();
    const kind = body?.kind as string;
    const moduloId = body?.modulo_id as string;

    if (kind === "modulo_solicitacao") {
      if (!moduloId) {
        return new Response(JSON.stringify({ error: "modulo_id obrigatório" }), {
          status: 400,
          headers: { ...cors, "Content-Type": "application/json" },
        });
      }

      const { data: row, error: rErr } = await admin
        .from("usuarios")
        .select("id, nome, modulos_solicitados, modulos_liberados")
        .eq("id", uid)
        .maybeSingle();

      if (rErr || !row) {
        return new Response(JSON.stringify({ error: "Usuário não encontrado" }), {
          status: 403,
          headers: { ...cors, "Content-Type": "application/json" },
        });
      }

      const sols = (row.modulos_solicitados as string[]) ?? [];
      const libs = (row.modulos_liberados as string[]) ?? [];
      if (!sols.includes(moduloId) || libs.includes(moduloId)) {
        return new Response(JSON.stringify({ error: "Solicitação inválida" }), {
          status: 403,
          headers: { ...cors, "Content-Type": "application/json" },
        });
      }

      const admins = await fetchAdminsForModulo(admin, moduloId);
      const nome = (row.nome as string) ?? "Usuário";
      await sendToUsers(admin, admins, moduloId, {
        title: "Nova solicitação de módulo",
        body: `${nome} pediu acesso a ${tituloModulo(moduloId)}.`,
        url: "/",
      });
      return new Response(JSON.stringify({ ok: true, destinatarios: admins.length }), {
        headers: { ...cors, "Content-Type": "application/json" },
      });
    }

    if (kind === "modulo_aprovado") {
      const alvo = body?.usuario_alvo_id as string;
      if (!moduloId || !alvo) {
        return new Response(
          JSON.stringify({ error: "modulo_id e usuario_alvo_id obrigatórios" }),
          { status: 400, headers: { ...cors, "Content-Type": "application/json" } },
        );
      }

      const { data: caller, error: cErr } = await admin
        .from("usuarios")
        .select(
          "id, perfil_sistema, admin_modulo_projetos, admin_modulo_juridica, admin_modulo_pessoas",
        )
        .eq("id", uid)
        .maybeSingle();

      if (cErr || !caller || !canApproveModule(caller as Record<string, unknown>, moduloId)) {
        return new Response(JSON.stringify({ error: "Sem permissão para aprovar" }), {
          status: 403,
          headers: { ...cors, "Content-Type": "application/json" },
        });
      }

      const { data: target } = await admin
        .from("usuarios")
        .select("id, modulos_liberados")
        .eq("id", alvo)
        .maybeSingle();

      if (!target) {
        return new Response(JSON.stringify({ error: "Usuário alvo não encontrado" }), {
          status: 404,
          headers: { ...cors, "Content-Type": "application/json" },
        });
      }

      const tLibs = (target.modulos_liberados as string[]) ?? [];
      if (!tLibs.includes(moduloId)) {
        return new Response(
          JSON.stringify({ error: "Estado inconsistente: módulo não liberado" }),
          { status: 409, headers: { ...cors, "Content-Type": "application/json" } },
        );
      }

      await sendToUsers(admin, [alvo], moduloId, {
        title: "Acesso liberado",
        body: `Seu acesso a ${tituloModulo(moduloId)} foi aprovado.`,
        url: "/",
      });
      return new Response(JSON.stringify({ ok: true }), {
        headers: { ...cors, "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify({ error: "kind inválido" }), {
      status: 400,
      headers: { ...cors, "Content-Type": "application/json" },
    });
  } catch (e) {
    console.error(e);
    return new Response(JSON.stringify({ error: String(e) }), {
      status: 500,
      headers: { ...cors, "Content-Type": "application/json" },
    });
  }
});
