-- SisLiminar: em liminares EXTRAJUDICIAIS, permite DELETE também ao usuário que criou o registro
-- (`created_by` = auth.uid()), além de administradores do sistema.
-- Liminares judiciais continuam excluíveis apenas por administrador (política existente).

CREATE POLICY liminares_delete_extrajudicial_criador ON public.liminares
  FOR DELETE TO authenticated
  USING (
    created_by IS NOT NULL
    AND created_by = auth.uid()
    AND upper(trim(COALESCE(natureza, ''))) LIKE '%EXTRA%'
  );

COMMENT ON POLICY liminares_delete_extrajudicial_criador ON public.liminares IS
  'Exclusão por quem cadastrou: natureza extrajudicial (texto contém EXTRA) e created_by = auth.uid(). '
  'Complementa liminares_delete_administrador_sistema (políticas permissivas são avaliadas em OU).';
