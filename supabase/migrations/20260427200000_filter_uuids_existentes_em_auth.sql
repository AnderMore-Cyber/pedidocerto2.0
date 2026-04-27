-- Filtra UUIDs que existem em auth.users (convites em fluxo_isometrico_membro exigem FK para auth.users).
CREATE OR REPLACE FUNCTION public.filter_uuids_existentes_em_auth(p_ids uuid[])
RETURNS uuid[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = auth
AS $$
  SELECT COALESCE(
    (SELECT array_agg(u.id ORDER BY u.id) FROM auth.users u WHERE u.id = ANY(p_ids)),
    '{}'::uuid[]
  );
$$;

REVOKE ALL ON FUNCTION public.filter_uuids_existentes_em_auth(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.filter_uuids_existentes_em_auth(uuid[]) TO authenticated;

COMMENT ON FUNCTION public.filter_uuids_existentes_em_auth(uuid[]) IS
  'Retorna subconjunto de p_ids presentes em auth.users (evita violação de FK em fluxo_isometrico_membro).';
