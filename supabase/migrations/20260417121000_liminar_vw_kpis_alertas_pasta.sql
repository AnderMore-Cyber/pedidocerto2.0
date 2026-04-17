-- KPIs táticos a partir de alertas por pasta (útil sem carregar todas as liminares no cliente).
-- Contagens de alertas totais e não lidos, agrupados por tipo_badge Pasta 1…5.

CREATE OR REPLACE VIEW public.vw_liminar_kpis_alertas_pasta AS
SELECT
  tipo_badge,
  COUNT(*)::bigint AS total_alertas,
  COUNT(*) FILTER (WHERE COALESCE(lido, false) = false)::bigint AS nao_lidos
FROM public.liminar_alertas
WHERE tipo_badge IN ('Pasta 1', 'Pasta 2', 'Pasta 3', 'Pasta 4', 'Pasta 5')
GROUP BY tipo_badge;

COMMENT ON VIEW public.vw_liminar_kpis_alertas_pasta IS
  'SisLiminar: agregação de alertas por pasta de assessoramento (badge). Complementa KPIs calculados no app a partir de liminares.';

GRANT SELECT ON public.vw_liminar_kpis_alertas_pasta TO authenticated;
