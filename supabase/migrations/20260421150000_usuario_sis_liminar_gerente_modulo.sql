-- Perfil gerencial do módulo SisLiminar (atribuído pelo administrador na Configurações).

ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS sis_liminar_gerente_modulo boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.usuarios.sis_liminar_gerente_modulo IS
  'Quando true, o usuário tem visão integral (gerente) no módulo SisLiminar, independente da preferência local do rodapé.';
