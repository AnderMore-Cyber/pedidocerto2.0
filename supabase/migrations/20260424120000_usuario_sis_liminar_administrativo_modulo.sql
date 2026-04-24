-- Perfil «Administrativo» atribuído pelo admin (visão integral, sem exclusão de liminar).
ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS sis_liminar_administrativo_modulo boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.usuarios.sis_liminar_administrativo_modulo IS
  'Quando true, o usuário atua como Administrativo do módulo SisLiminar (atribuição no servidor), com visão integral e sem permissão de excluir liminares.';
