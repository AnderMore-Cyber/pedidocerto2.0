-- Corrige 403 "new row violates row-level security policy" no upload de foto de perfil.
--
-- Causa comum: a política anterior exigia (storage.foldername(name))[1] = auth.uid(),
-- mas public.usuarios.id nem sempre é igual a auth.users.id — o app grava em {usuarios.id}/foto.jpg.
--
-- Esta migração alinha o bucket «fotos-perfil» ao padrão já usado em «logos-unidades»:
-- qualquer usuário autenticado pode inserir/atualizar/apagar objetos nesse bucket.

DROP POLICY IF EXISTS "fotos_perfil_insert_own" ON storage.objects;
DROP POLICY IF EXISTS "fotos_perfil_update_own" ON storage.objects;
DROP POLICY IF EXISTS "fotos_perfil_delete_own" ON storage.objects;
DROP POLICY IF EXISTS "fotos_perfil_insert_authenticated" ON storage.objects;
DROP POLICY IF EXISTS "fotos_perfil_update_authenticated" ON storage.objects;
DROP POLICY IF EXISTS "fotos_perfil_delete_authenticated" ON storage.objects;

CREATE POLICY "fotos_perfil_insert_authenticated"
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'fotos-perfil');

CREATE POLICY "fotos_perfil_update_authenticated"
  ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'fotos-perfil')
  WITH CHECK (bucket_id = 'fotos-perfil');

CREATE POLICY "fotos_perfil_delete_authenticated"
  ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'fotos-perfil');
