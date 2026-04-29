-- Categoria LIMINAR | PRELIMINAR + vínculo N:N liminar ↔ pacientes
-- Após aplicar: execute manualmente UPDATE public.liminares SET categoria_registro = 'LIMINAR' WHERE TRUE; já é redundante (default).

ALTER TABLE public.liminares
  ADD COLUMN IF NOT EXISTS categoria_registro TEXT NOT NULL DEFAULT 'LIMINAR';

ALTER TABLE public.liminares DROP CONSTRAINT IF EXISTS liminares_categoria_registro_chk;
ALTER TABLE public.liminares
  ADD CONSTRAINT liminares_categoria_registro_chk
  CHECK (categoria_registro IN ('LIMINAR','PRELIMINAR'));

UPDATE public.liminares SET categoria_registro = 'LIMINAR';

COMMENT ON COLUMN public.liminares.categoria_registro IS
  'SisLiminar: LIMINAR ou PRELIMINAR (sobrestado; sem prazo final até promoção ao fluxo judicial completo).';

CREATE TABLE IF NOT EXISTS public.liminar_pacientes_lnk (
  liminar_id UUID NOT NULL REFERENCES public.liminares(id) ON DELETE CASCADE,
  paciente_id UUID NOT NULL REFERENCES public.liminar_pacientes(id) ON DELETE RESTRICT,
  ordem SMALLINT NOT NULL DEFAULT 0,
  PRIMARY KEY (liminar_id, paciente_id)
);

CREATE INDEX IF NOT EXISTS idx_liminar_pac_lnk_liminar ON public.liminar_pacientes_lnk(liminar_id);
CREATE INDEX IF NOT EXISTS idx_liminar_pac_lnk_paciente ON public.liminar_pacientes_lnk(paciente_id);

COMMENT ON TABLE public.liminar_pacientes_lnk IS
  'Pacientes ligados ao processo (ordem preservada); espelho de paciente_id + extras.';

-- Backfill: um vínculo por linha já com paciente_id
INSERT INTO public.liminar_pacientes_lnk (liminar_id, paciente_id, ordem)
SELECT l.id, l.paciente_id, 0
FROM public.liminares l
WHERE l.paciente_id IS NOT NULL
ON CONFLICT DO NOTHING;

ALTER TABLE public.liminar_pacientes_lnk ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS liminar_pacientes_lnk_all_authenticated ON public.liminar_pacientes_lnk;
CREATE POLICY liminar_pacientes_lnk_all_authenticated ON public.liminar_pacientes_lnk
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

