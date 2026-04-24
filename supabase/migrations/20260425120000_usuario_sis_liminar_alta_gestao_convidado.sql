-- Perfis estratégicos no SisLiminar: alta gestão (visão integral no módulo) e convidado (somente leitura / dashboard).

ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS sis_liminar_alta_gestao_modulo boolean NOT NULL DEFAULT false;

ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS sis_liminar_convidado_modulo boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.usuarios.sis_liminar_alta_gestao_modulo IS
  'Alta gestão: visão integral no SisLiminar (pastas, liminares e ações como administrador do módulo), sem substituir administrador global.';

COMMENT ON COLUMN public.usuarios.sis_liminar_convidado_modulo IS
  'Convidado: acesso restrito ao dashboard do SisLiminar em modo somente leitura (sem cadastros nem tramitação).';
