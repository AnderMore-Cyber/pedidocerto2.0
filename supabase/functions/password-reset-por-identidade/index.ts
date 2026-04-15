// Redefine senha após validar dados do cadastro em `public.usuarios` (sem e-mail).
// Só exige e valida campos que existem no cadastro. Resposta indica quais dados não conferem.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const LABEL_CAMPO: Record<string, string> = {
  nome: "nome completo",
  matricula: "matrícula",
  nascimento: "data de nascimento",
  cpf: "4 últimos dígitos do CPF",
  contato: "4 últimos dígitos do telefone / contato",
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

function normNome(s: string) {
  return s.trim().toLowerCase().replace(/\s+/g, " ");
}

function normMatricula(s: string) {
  return s.trim().toLowerCase();
}

function onlyDigits(s: string) {
  return s.replace(/\D/g, "");
}

function situacaoAcessoBloqueada(situacao: string | null | undefined): boolean {
  const s = String(situacao ?? "Ativo").trim().toLowerCase();
  return s === "inativo" || s === "desativado";
}

/**
 * auth.users.id pelo e-mail. Em muitos projetos public.usuarios.id ≠ auth.users.id;
 * atualizar senha deve usar sempre o id do Auth.
 */
async function authUserIdPorEmail(
  supabase: ReturnType<typeof createClient>,
  emailNorm: string,
): Promise<string | null> {
  const perPage = 200;
  for (let page = 1; page <= 50; page++) {
    const { data, error } = await supabase.auth.admin.listUsers({ page, perPage });
    if (error) {
      console.error("password-reset-por-identidade listUsers:", error.message);
      return null;
    }
    const users = data?.users ?? [];
    for (const u of users) {
      if (normEmail(u.email ?? "") === emailNorm) return u.id;
    }
    if (users.length < perPage) break;
  }
  return null;
}

function mensagemErroUpdateSenha(msgServidor: string): string {
  const m = msgServidor.toLowerCase();
  if (
    m.includes("minimum") ||
    m.includes("at least") ||
    m.includes("password") && (m.includes("weak") || m.includes("short") || m.includes("strength"))
  ) {
    return "A senha não atende às regras de segurança configuradas no sistema. Tente uma senha mais longa ou combine letras, números e símbolos.";
  }
  return "Não foi possível atualizar a senha. Tente novamente mais tarde.";
}

/** CPF: com 4+ dígitos no cadastro, exige exatamente os 4 últimos dígitos informados. */
function cpfConferido(cadastroDoc: string | null | undefined, informado: string): boolean {
  const d = onlyDigits(cadastroDoc ?? "");
  const u = onlyDigits(informado);
  if (d.length < 4) {
    return u.length === 0;
  }
  if (u.length !== 4) return false;
  return d.endsWith(u);
}

function contatoConferido(cadastro: string | null | undefined, informado: string): boolean {
  const d = onlyDigits(cadastro ?? "");
  const u = onlyDigits(informado);
  if (d.length < 4) {
    return u.length === 0;
  }
  if (u.length < 4) return false;
  return d.endsWith(u.slice(-4));
}

function nascimentoConferido(cadastro: string | null | undefined, informadoYmd: string): boolean {
  if (!cadastro || !informadoYmd) return false;
  const c = String(cadastro).split("T")[0];
  const i = informadoYmd.trim().split("T")[0];
  return c === i;
}

function mensagemFalhas(falhas: string[]): string {
  const partes = falhas.map((k) => LABEL_CAMPO[k] ?? k);
  return `Os seguintes dados não conferem com o cadastro: ${partes.join(", ")}. Verifique e tente novamente.`;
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
  const matricula = String(body.matricula ?? "").trim();
  const nome = String(body.nome ?? "").trim();
  const finalCpf = String(body.final_cpf ?? "").trim();
  const finalContato = String(body.final_contato ?? "").trim();
  const nascimento = String(body.nascimento ?? "").trim();
  const novaSenha = String(body.nova_senha ?? "");

  if (!email || !nome) {
    return json(400, { error: "Preencha o e-mail e o nome completo." });
  }
  if (novaSenha.length < 6) {
    return json(400, { error: "A nova senha deve ter no mínimo 6 caracteres." });
  }

  const ymd = /^\d{4}-\d{2}-\d{2}$/;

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
    .select("id,nome,email,matricula,documento,contato,nascimento,perfil_sistema,situacao")
    .ilike("email", email)
    .maybeSingle();

  if (qErr) {
    console.error("password-reset-por-identidade query:", qErr.message);
    return json(500, { error: "Erro ao consultar cadastro." });
  }

  if (!row?.id) {
    return json(404, {
      error: "Não encontramos cadastro com este e-mail.",
      campos_invalidos: ["email"],
    });
  }

  if (row.perfil_sistema === "pendente_aprovacao") {
    return json(403, {
      error: "Sua conta ainda aguarda aprovação. Não é possível redefinir a senha por aqui; entre em contato com o administrador.",
    });
  }

  if (situacaoAcessoBloqueada(row.situacao as string | null)) {
    return json(403, {
      error: "Este cadastro teve o acesso desativado. Entre em contato com o administrador.",
    });
  }

  const falhas: string[] = [];

  if (normNome(String(row.nome ?? "")) !== normNome(nome)) {
    falhas.push("nome");
  }

  const precisaMatricula = String(row.matricula ?? "").trim().length > 0;
  if (precisaMatricula) {
    if (!matricula) {
      falhas.push("matricula");
    } else if (normMatricula(String(row.matricula)) !== normMatricula(matricula)) {
      falhas.push("matricula");
    }
  }

  const precisaNasc = row.nascimento != null && String(row.nascimento).trim() !== "";
  if (precisaNasc) {
    if (!nascimento || !ymd.test(nascimento)) {
      falhas.push("nascimento");
    } else if (!nascimentoConferido(row.nascimento as string, nascimento)) {
      falhas.push("nascimento");
    }
  }

  if (onlyDigits(String(row.documento ?? "")).length >= 4) {
    if (!cpfConferido(row.documento as string, finalCpf)) {
      falhas.push("cpf");
    }
  }

  if (onlyDigits(String(row.contato ?? "")).length >= 4) {
    if (!contatoConferido(row.contato as string, finalContato)) {
      falhas.push("contato");
    }
  }

  if (falhas.length > 0) {
    return json(422, {
      error: mensagemFalhas(falhas),
      campos_invalidos: falhas,
    });
  }

  const authUserId = await authUserIdPorEmail(supabase, email);
  if (!authUserId) {
    return json(422, {
      error:
        "Os dados conferem com o cadastro, mas não encontramos a conta de login (Auth) para este e-mail. Entre em contato com o administrador.",
      codigo: "auth_sem_usuario",
    });
  }

  const { error: upErr } = await supabase.auth.admin.updateUserById(authUserId, {
    password: novaSenha,
  });

  if (upErr) {
    console.error("password-reset-por-identidade updateUser:", upErr.message);
    return json(500, { error: mensagemErroUpdateSenha(upErr.message) });
  }

  return json(200, { ok: true });
});
