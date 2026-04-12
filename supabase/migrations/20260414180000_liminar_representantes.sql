-- Cadastro deduplicado de representantes para liminares (nome canônico, sem repetir por grafia).

CREATE TABLE IF NOT EXISTS public.liminar_representantes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nome TEXT NOT NULL CHECK (char_length(trim(nome)) > 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_liminar_representantes_nome_lower_trim
  ON public.liminar_representantes ((lower(trim(nome))));

COMMENT ON TABLE public.liminar_representantes IS
  'SisLiminar: nomes de representantes únicos (comparação sem distinguir maiúsculas/espaços nas pontas).';

ALTER TABLE public.liminar_representantes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS liminar_representantes_all_authenticated ON public.liminar_representantes;
CREATE POLICY liminar_representantes_all_authenticated ON public.liminar_representantes
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- Retorna nome já existente ou insere e devolve o nome gravado (trata corrida em UNIQUE).
CREATE OR REPLACE FUNCTION public.fn_liminar_representante_obter_ou_inserir(p_nome text)
RETURNS text
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_nome text := trim(p_nome);
  v_found text;
BEGIN
  IF v_nome = '' THEN
    RAISE EXCEPTION 'representante: nome vazio';
  END IF;

  SELECT r.nome INTO v_found
  FROM public.liminar_representantes r
  WHERE lower(trim(r.nome)) = lower(v_nome)
  LIMIT 1;

  IF v_found IS NOT NULL THEN
    RETURN v_found;
  END IF;

  BEGIN
    INSERT INTO public.liminar_representantes (nome) VALUES (v_nome)
    RETURNING liminar_representantes.nome INTO v_found;
    RETURN v_found;
  EXCEPTION
    WHEN unique_violation THEN
      SELECT r.nome INTO v_found
      FROM public.liminar_representantes r
      WHERE lower(trim(r.nome)) = lower(v_nome)
      LIMIT 1;
      RETURN v_found;
  END;
END;
$$;

COMMENT ON FUNCTION public.fn_liminar_representante_obter_ou_inserir(text) IS
  'Insere representante se não existir (mesmo nome com outra capitalização); devolve o nome canônico da linha.';

GRANT EXECUTE ON FUNCTION public.fn_liminar_representante_obter_ou_inserir(text) TO authenticated;
