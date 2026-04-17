-- Situação de cumprimento por pasta (setor de referência), persistida em cada item de fluxo_pastas_json.
COMMENT ON COLUMN public.liminares.fluxo_pastas_json IS
  'Lista por pasta (1–5): alerta_gerado_em, assessor_visualizou_em, encaminhou_ao_setor_em, setor_recebeu_em, setor_manifestou_em, texto_manifestacao, retornou_ao_assessor_em, situacao_cumprimento (NAO_CUMPRIDO|EM_CUMPRIMENTO|CUMPRIDO). situacao_geral na linha agrega as pastas.';
