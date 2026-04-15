-- Política: nenhum módulo é inferido pelo perfil; só entra em modulos_liberados após aprovação explícita.
-- Não altera linhas existentes (quem já tem sigma_h ou outros módulos continua igual).

COMMENT ON COLUMN public.usuarios.modulos_liberados IS
  'IDs com acesso concedido (sigma_h, projetos_ses, juridica_ses, pessoas_ses); preenchido após solicitação e aprovação.';

COMMENT ON COLUMN public.usuarios.modulos_solicitados IS
  'Pedidos de adesão a módulos do portal (Macro Sigma-H ou SES-MT) aguardando aprovação.';
