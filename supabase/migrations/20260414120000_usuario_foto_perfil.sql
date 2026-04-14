-- Foto de perfil: coluna em usuarios + bucket público + RLS (cada usuário só grava na própria pasta).

ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS foto_perfil text;

COMMENT ON COLUMN public.usuarios.foto_perfil IS
  'Caminho no bucket fotos-perfil (ex.: {auth.uid}/foto.jpg).';

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'fotos-perfil',
  'fotos-perfil',
  true,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']::text[]
)
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = COALESCE(EXCLUDED.file_size_limit, storage.buckets.file_size_limit),
  allowed_mime_types = COALESCE(EXCLUDED.allowed_mime_types, storage.buckets.allowed_mime_types);

DROP POLICY IF EXISTS "fotos_perfil_select" ON storage.objects;
CREATE POLICY "fotos_perfil_select"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'fotos-perfil');

DROP POLICY IF EXISTS "fotos_perfil_insert_own" ON storage.objects;
CREATE POLICY "fotos_perfil_insert_own"
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'fotos-perfil'
    AND (
      (storage.foldername(name))[1] = auth.uid()::text
      OR EXISTS (
        SELECT 1 FROM public.usuarios u
        WHERE u.id = auth.uid() AND u.perfil_sistema = 'administrador'
      )
    )
  );

DROP POLICY IF EXISTS "fotos_perfil_update_own" ON storage.objects;
CREATE POLICY "fotos_perfil_update_own"
  ON storage.objects FOR UPDATE TO authenticated
  USING (
    bucket_id = 'fotos-perfil'
    AND (
      (storage.foldername(name))[1] = auth.uid()::text
      OR EXISTS (
        SELECT 1 FROM public.usuarios u
        WHERE u.id = auth.uid() AND u.perfil_sistema = 'administrador'
      )
    )
  )
  WITH CHECK (
    bucket_id = 'fotos-perfil'
    AND (
      (storage.foldername(name))[1] = auth.uid()::text
      OR EXISTS (
        SELECT 1 FROM public.usuarios u
        WHERE u.id = auth.uid() AND u.perfil_sistema = 'administrador'
      )
    )
  );

DROP POLICY IF EXISTS "fotos_perfil_delete_own" ON storage.objects;
CREATE POLICY "fotos_perfil_delete_own"
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id = 'fotos-perfil'
    AND (
      (storage.foldername(name))[1] = auth.uid()::text
      OR EXISTS (
        SELECT 1 FROM public.usuarios u
        WHERE u.id = auth.uid() AND u.perfil_sistema = 'administrador'
      )
    )
  );
