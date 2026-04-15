// Retorna quais campos o cadastro exige para redefinição de senha (após informar o e-mail).
// Não expõe valores sensíveis — apenas flags.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });
}

function normEmail(s: string) {
  return s.trim().toLowerCase();
}

function onlyDigits(s: string) {
  return s.replace(/\D/g, "");
}

function situacaoAcessoBloqueada(situacao: string | null | undefined): boolean {
  const s = String(situacao ?? "Ativo").trim().toLowerCase();
  return s === "inativo" || s === "desativado";
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { headers: CORS_HEADERS, status: 204 });
  }

  if (req.method !== "POST") {
    return json(405, { error: "Use POST." });
  }

  let body: Record<string, unknown>;
  try {
    body = (await req.json()) as Record<string, unknown>;
  } catch {
    return json(400, { error: "JSON inválido." });
  }

  const email = normEmail(String(body.email ?? ""));
  if (!email) {
    return json(400, { error: "Informe o e-mail." });
  }

  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!url || !key) {
    return json(500, { error: "Configuração do servidor incompleta." });
  }

  const supabase = createClient(url, key, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: row, error: qErr } = await supabase
    .from("usuarios")
    .select("matricula,documento,contato,nascimento,perfil_sistema,situacao")
    .ilike("email", email)
    .maybeSingle();

  if (qErr) {
    console.error("password-reset-campos query:", qErr.message);
    return json(500, { error: "Erro ao consultar cadastro." });
  }

  if (!row) {
    return json(200, { encontrado: false });
  }

  if (row.perfil_sistema === "pendente_aprovacao") {
    return json(200, {
      encontrado: true,
      pendente_aprovacao: true,
    });
  }

  if (situacaoAcessoBloqueada(row.situacao as string | null)) {
    return json(200, {
      encontrado: true,
      acesso_desativado: true,
    });
  }

  const matriculaStr = String(row.matricula ?? "").trim();
  const requer_matricula = matriculaStr.length > 0;
  const requer_cpf = onlyDigits(String(row.documento ?? "")).length >= 4;
  const requer_contato = onlyDigits(String(row.contato ?? "")).length >= 4;
  const requer_nascimento =
    row.nascimento != null && String(row.nascimento).trim() !== "";

  return json(200, {
    encontrado: true,
    pendente_aprovacao: false,
    requer_matricula,
    requer_cpf,
    requer_contato,
    requer_nascimento,
  });
});
