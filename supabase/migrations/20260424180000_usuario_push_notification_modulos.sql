-- Preferências de Web Push por módulo do portal (NULL = todos os módulos, legado).
ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS push_notification_modulos text[] NULL;

COMMENT ON COLUMN public.usuarios.push_notification_modulos IS
  'Lista de IDs de módulo (sigma_h, projetos_ses, …) para os quais o usuário aceita notificação push. NULL = todos.';
