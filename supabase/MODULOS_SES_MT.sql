-- ============================================================
-- Execute no Supabase: SQL Editor > New query > Cole e Run
-- ============================================================
-- Módulos do portal: Macro Sigma-H (sigma_h) e três frentes SES-MT.
-- modulos_liberados: acesso concedido após aprovação do admin do módulo.
-- modulos_solicitados: pedidos de adesão pendentes de análise.
-- Administradores por módulo (além do administrador global Sigma-H em perfil_sistema).
-- ============================================================

ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS modulos_liberados text[] NOT NULL DEFAULT ARRAY[]::text[],
  ADD COLUMN IF NOT EXISTS modulos_solicitados text[] NOT NULL DEFAULT ARRAY[]::text[],
  ADD COLUMN IF NOT EXISTS admin_modulo_projetos boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS admin_modulo_juridica boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS admin_modulo_pessoas boolean NOT NULL DEFAULT false;

-- Usuários já aprovados no sistema: acesso ao Macro Sigma-H (comportamento anterior).
UPDATE public.usuarios
SET modulos_liberados = ARRAY['sigma_h']::text[]
WHERE (perfil_sistema = 'usuario' OR perfil_sistema = 'administrador')
  AND (cardinality(modulos_liberados) = 0);

COMMENT ON COLUMN public.usuarios.modulos_liberados IS
  'Módulos liberados: sigma_h, projetos_ses, juridica_ses, pessoas_ses';
COMMENT ON COLUMN public.usuarios.modulos_solicitados IS
  'Pedidos de adesão a módulos SES-MT aguardando aprovação';
COMMENT ON COLUMN public.usuarios.admin_modulo_projetos IS
  'Administrador do módulo Gerenciamento de Projetos SES-MT';
COMMENT ON COLUMN public.usuarios.admin_modulo_juridica IS
  'Administrador do módulo Gestão Jurídica SES-MT';
COMMENT ON COLUMN public.usuarios.admin_modulo_pessoas IS
  'Administrador do módulo Gestão de Pessoas SES-MT';
