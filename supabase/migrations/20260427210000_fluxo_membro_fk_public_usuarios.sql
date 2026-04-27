-- Membros do fluxo: FK para public.usuarios (como liminares, comentários, etc.).
-- auth.users nem sempre tem o mesmo UUID que public.usuarios.id; a FK antiga gerava 23503 ao convidar.
-- O acesso continua governado por RLS (auth.uid() = usuario_id na tabela membro).

DELETE FROM public.fluxo_isometrico_membro m
WHERE NOT EXISTS (SELECT 1 FROM public.usuarios u WHERE u.id = m.usuario_id);

ALTER TABLE public.fluxo_isometrico_membro
  DROP CONSTRAINT IF EXISTS fluxo_isometrico_membro_usuario_id_fkey;

ALTER TABLE public.fluxo_isometrico_membro
  ADD CONSTRAINT fluxo_isometrico_membro_usuario_id_fkey
  FOREIGN KEY (usuario_id)
  REFERENCES public.usuarios (id)
  ON DELETE CASCADE;
