-- Permite INSERT/UPDATE/DELETE nas tabelas TJMT para usuários autenticados
-- (mesmo padrão de liminares / liminar_setores). Anon continua só SELECT.

DROP POLICY IF EXISTS liminar_comarcas_tjmt_select_auth ON public.liminar_comarcas_tjmt;
CREATE POLICY liminar_comarcas_tjmt_all_authenticated ON public.liminar_comarcas_tjmt
  FOR ALL TO authenticated
  USING (true)
  WITH CHECK (true);

DROP POLICY IF EXISTS liminar_varas_tjmt_select_auth ON public.liminar_varas_tjmt;
CREATE POLICY liminar_varas_tjmt_all_authenticated ON public.liminar_varas_tjmt
  FOR ALL TO authenticated
  USING (true)
  WITH CHECK (true);
