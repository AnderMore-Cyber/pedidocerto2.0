-- SisLiminar: destino opcional do alerta (só este usuário enxerga quando filtrado no app).

ALTER TABLE public.liminar_alertas
  ADD COLUMN IF NOT EXISTS usuario_destino_id UUID REFERENCES public.usuarios(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_liminar_alertas_usuario_destino
  ON public.liminar_alertas(usuario_destino_id);

COMMENT ON COLUMN public.liminar_alertas.usuario_destino_id IS
  'Quando preenchido, o alerta destina-se apenas a este usuário; NULL permanece visível a todos (comportamento legado).';
