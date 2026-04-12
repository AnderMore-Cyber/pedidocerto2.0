-- Leitura das tabelas TJMT para cliente com sessão anônima (ex.: app antes do login completo).
DROP POLICY IF EXISTS liminar_comarcas_tjmt_select_anon ON public.liminar_comarcas_tjmt;
CREATE POLICY liminar_comarcas_tjmt_select_anon ON public.liminar_comarcas_tjmt
  FOR SELECT TO anon USING (true);

DROP POLICY IF EXISTS liminar_varas_tjmt_select_anon ON public.liminar_varas_tjmt;
CREATE POLICY liminar_varas_tjmt_select_anon ON public.liminar_varas_tjmt
  FOR SELECT TO anon USING (true);
