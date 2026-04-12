-- Após gravado o cadastro (registrado_em preenchido), impede alterar auditoria de quem/quando registrou.
CREATE OR REPLACE FUNCTION public.fn_liminares_bloquear_mutacao_registro_cadastro()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.registrado_em IS NOT NULL THEN
    IF NEW.registrado_em IS DISTINCT FROM OLD.registrado_em
       OR NEW.registrante_nome IS DISTINCT FROM OLD.registrante_nome
       OR NEW.registrante_matricula IS DISTINCT FROM OLD.registrante_matricula THEN
      RAISE EXCEPTION 'liminares_registro_cadastro_imutavel'
        USING DETAIL = 'Data/hora, nome e matrícula do registro não podem ser alterados após o cadastro.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_liminares_registro_cadastro_imutavel ON public.liminares;
CREATE TRIGGER trg_liminares_registro_cadastro_imutavel
  BEFORE UPDATE ON public.liminares
  FOR EACH ROW
  EXECUTE FUNCTION public.fn_liminares_bloquear_mutacao_registro_cadastro();

COMMENT ON TRIGGER trg_liminares_registro_cadastro_imutavel ON public.liminares IS
  'Garante imutabilidade de registrado_em, registrante_nome e registrante_matricula após insert.';
