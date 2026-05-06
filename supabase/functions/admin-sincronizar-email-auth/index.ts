// Atualiza auth.users.email para igualar public.usuarios.email (mesmo UUID).
// Quem pode chamar: administrador global ou admin de módulo SES (mesma ideia do web-push).
// Resolve o cadastro do chamador por id do JWT e, se não achar, por e-mail do Auth
// (alinha ao carregamento do app via getUsuarioByEmail).
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const CORS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, "Content-Type": "application/json" },
  });
}

function normEmail(s: string) {
  return s.trim().toLowerCase();
}

type CallerRow = {
  perfil_sistema: string | null;
  admin_modulo_projetos?: boolean | null;
  admin_modulo_juridica?: boolean | null;
  admin_modulo_pessoas?: boolean | null;
};

async function carregarCadastroChamador(
  admin: ReturnType<typeof createClient>,
  authUser: { id: string; email?: string | null },
): Promise<CallerRow | null> {
  const sel =
    "perfil_sistema,admin_modulo_projetos,admin_modulo_juridica,admin_modulo_pessoas";

  const { data: porId, error: eId } = await admin
    .from("usuarios")
    .select(sel)
    .eq("id", authUser.id)
    .maybeSingle();
  if (eId) {
    console.error("admin-sincronizar-email-auth caller por id:", eId.message);
    return null;
  }
  if (porId) return porId as CallerRow;

  const emRaw = authUser.email ?? "";
  const em = normEmail(emRaw);
  if (!em) return null;

  const { data: porEmail, error: eEm } = await admin
    .from("usuarios")
    .select(sel)
    .eq("email", em)
    .maybeSingle();
  if (eEm) {
    console.error("admin-sincronizar-email-auth caller por email:", eEm.message);
    return null;
  }
  return (porEmail ?? null) as CallerRow | null;
}

function chamadorPodeGerenciarLogin(c: CallerRow): boolean {
  if (c.perfil_sistema === "administrador") return true;
  if (c.admin_modulo_projetos === true) return true;
  if (c.admin_modulo_juridica === true) return true;
  if (c.admin_modulo_pessoas === true) return true;
  return false;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { headers: CORS, status: 204 });
  }
  if (req.method !== "POST") {
    return json(405, { error: "Use POST." });
  }

  const authHeader = req.headers.get("Authorization");
  const token =
    authHeader?.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
  if (!token) {
    return json(401, { error: "Sessão ausente." });
  }

  let body: Record<string, unknown>;
  try {
    body = (await req.json()) as Record<string, unknown>;
  } catch {
    return json(400, { error: "JSON inválido." });
  }

  const usuarioId = String(body.usuario_id ?? "").trim();
  if (!usuarioId) {
    return json(400, { error: "Informe usuario_id." });
  }

  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!url || !key) {
    return json(500, { error: "Configuração do servidor incompleta." });
  }

  const admin = createClient(url, key, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: callerData, error: callerErr } = await admin.auth.getUser(
    token,
  );
  if (callerErr || !callerData?.user?.id) {
    return json(401, { error: "Sessão inválida." });
  }

  const callerRow = await carregarCadastroChamador(admin, callerData.user);

  if (!callerRow) {
    return json(403, {
      error:
        "Não foi possível vincular sua sessão ao cadastro (id ou e-mail). Confira se usuários.id coincide com Auth ou se o e-mail do login bate com public.usuarios.",
    });
  }

  if (!chamadorPodeGerenciarLogin(callerRow)) {
    return json(403, {
      error:
        "Sem permissão. Apenas administradores do sistema ou administradores de módulo SES podem sincronizar o e-mail de login.",
    });
  }

  const { data: alvo, error: alvoErr } = await admin
    .from("usuarios")
    .select("id,email")
    .eq("id", usuarioId)
    .maybeSingle();

  if (alvoErr) {
    console.error("admin-sincronizar-email-auth alvo:", alvoErr.message);
    return json(500, { error: "Erro ao consultar usuário." });
  }

  if (!alvo?.id) {
    return json(404, { error: "Usuário não encontrado no cadastro." });
  }

  const novoEmail = normEmail(String(alvo.email ?? ""));
  if (!novoEmail || !novoEmail.includes("@")) {
    return json(400, {
      error: "O cadastro não possui um e-mail válido para aplicar no login.",
    });
  }

  const { error: upErr } = await admin.auth.admin.updateUserById(usuarioId, {
    email: novoEmail,
    email_confirm: true,
  });

  if (upErr) {
    console.error("admin-sincronizar-email-auth update:", upErr.message);
    const m = upErr.message.toLowerCase();
    if (m.includes("already been registered") || m.includes("already exists")) {
      return json(409, {
        error:
          "Este e-mail já está em uso por outra conta de login. Corrija duplicidade no cadastro ou no Auth.",
      });
    }
    return json(500, {
      error:
        "Não foi possível atualizar o e-mail no Auth. Verifique se o id do cadastro coincide com o usuário no Authentication.",
    });
  }

  return json(200, { ok: true, email: novoEmail });
});
