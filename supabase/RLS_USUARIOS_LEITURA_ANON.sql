-- ============================================================
-- OPCIONAL: Permitir apenas LEITURA (SELECT) na tabela usuarios
-- para o role anon. Use se quiser que o outro sistema use a
-- REST API direta (Opção 2) com a chave anônima.
-- ============================================================
-- ATENÇÃO: Com isso, qualquer um que tiver a chave anônima
-- (presente no front do app) poderá listar usuários.
-- Prefira a Edge Function (Opção 1) com API key dedicada.
-- ============================================================

-- Exemplo de política: permitir SELECT para anon (apenas leitura)
-- Ajuste o nome da política se já existir uma em usuarios.

-- CREATE POLICY "Permitir leitura anon usuarios"
--   ON public.usuarios
--   FOR SELECT
--   TO anon
--   USING (true);

-- Se sua tabela já tem RLS e políticas para authenticated,
-- descomente e execute o bloco acima. Se não usar, ignore este arquivo.
