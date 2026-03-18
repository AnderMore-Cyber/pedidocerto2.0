// Edge Function: API de leitura da tabela usuarios (apenas GET).
// Protegida por API key no header x-api-key.
// Configure o secret no Supabase: API_LEITURA_USUARIOS_KEY

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-api-key, content-type",
};

/** Mascara CPF: mantém apenas os dois últimos dígitos (ex.: 668.048.411-15 → ***.***.***-15). */
function mascararCpf(val: string | null | undefined): string | null {
  if (val == null || typeof val !== "string") return val ?? null;
  const s = val.replace(/\D/g, "");
  if (s.length !== 11) return "***.***.***-**"; // não é CPF válido, mascara tudo
  return `***.***.***-${s.slice(-2)}`;
}

Deno.serve(async (req) => {
  // CORS preflight
  if (req.method === "OPTIONS") {
    return new Response(null, { headers: CORS_HEADERS, status: 204 });
  }

  if (req.method !== "GET") {
    return new Response(
      JSON.stringify({ error: "Método não permitido. Use GET." }),
      { headers: { ...CORS_HEADERS, "Content-Type": "application/json" }, status: 405 }
    );
  }

  const apiKey = req.headers.get("x-api-key");
  const expectedKey = Deno.env.get("API_LEITURA_USUARIOS_KEY");
  if (!expectedKey || apiKey !== expectedKey) {
    return new Response(
      JSON.stringify({ error: "Não autorizado. Envie o header x-api-key." }),
      { headers: { ...CORS_HEADERS, "Content-Type": "application/json" }, status: 401 }
    );
  }

  try {
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? ""
    );

    const url = new URL(req.url);
    const perfilSistema = url.searchParams.get("perfil_sistema"); // opcional: filtrar por perfil
    const limit = Math.min(parseInt(url.searchParams.get("limit") ?? "1000", 10) || 1000, 5000);
    const offset = parseInt(url.searchParams.get("offset") ?? "0", 10) || 0;

    let query = supabase
      .from("usuarios")
      .select(
        "id,nome,email,matricula,perfil_sistema,unidade_lotacao,setor_lotacao,cargo,situacao,nascimento,data_posse,regime_contrato,dga,data_vencimento_contrato,carga_horaria,escolaridade,formacao,contato,documento"
      )
      .order("nome", { ascending: true })
      .range(offset, offset + limit - 1);

    if (perfilSistema && perfilSistema.trim()) {
      query = query.eq("perfil_sistema", perfilSistema.trim());
    }

    const { data, error } = await query;

    if (error) {
      return new Response(
        JSON.stringify({ error: error.message }),
        { headers: { ...CORS_HEADERS, "Content-Type": "application/json" }, status: 500 }
      );
    }

    const usuarios = (data ?? []).map((u: Record<string, unknown>) => ({
      ...u,
      documento: mascararCpf(u.documento as string | null),
    }));

    return new Response(JSON.stringify({ usuarios, total: usuarios.length }), {
      headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      status: 200,
    });
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { headers: { ...CORS_HEADERS, "Content-Type": "application/json" }, status: 500 }
    );
  }
});
