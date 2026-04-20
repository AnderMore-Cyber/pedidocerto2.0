-- Checklist: data prazo e observação por item.

ALTER TABLE public.task_checklist_items
  ADD COLUMN IF NOT EXISTS data_prazo date,
  ADD COLUMN IF NOT EXISTS observacao text;

COMMENT ON COLUMN public.task_checklist_items.data_prazo IS 'Prazo opcional do item (apenas data).';
COMMENT ON COLUMN public.task_checklist_items.observacao IS 'Observação livre do item.';
