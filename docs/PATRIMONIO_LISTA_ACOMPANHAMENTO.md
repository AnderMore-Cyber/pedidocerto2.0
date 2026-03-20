# Importação LISTA ACOMPANHAMENTO (patrimônio)

> **Atenção:** este arquivo é **documentação** (Markdown). **Não** cole no SQL Editor do Supabase — o erro `syntax error at or near "#"` aparece se você executar este texto. Use só os arquivos **`.sql`** listados na seção [Banco de dados](#banco-de-dados).

## Colunas esperadas na planilha (CSV ou XLSX)

| Coluna no arquivo | Uso |
|-------------------|-----|
| **EQUIPAMENTO** (obrigatória) | Texto livre do equipamento levantado. |
| **LOCALIZAÇÃO ATUAL** | SIGLA da unidade hospitalar **ou** texto **CELAD** / siglas de setor do galpão (ver abaixo). |
| **DESTINO** | Código CNES de destino (exibido em destaque na lista). |
| **PATRIMÔNIO** / **Nº PATRIMÔNIO** / **TOMBAMENTO** (opcional) | Número de patrimônio — detectado se o cabeçalho contiver *patrimônio* ou *tombamento*. |
| **SÉRIE** / **SERIAL** / **Nº SÉRIE** (opcional) | Número de série do equipamento. |

O sistema detecta o cabeçalho por nomes que contenham `equipamento`, `localizacao` / `local` e `destino` (acentos e maiúsculas são aceitos).

### CELAD e galpões

- Se **LOCALIZAÇÃO** ou **EQUIPAMENTO** contiver `CELAD`, a linha é tratada como **armazenamento no centro logístico** (não exige SIGLA de unidade hospitalar).
- O app tenta vincular o item ao **galpão** cadastrado (ex.: número no texto `Galpão 7`, ou único galpão de *Equipamentos Hospitalares*, ou galpão `7` quando existir).
- No consolidado e na **Visão geral**, o texto exibido fica no formato **`CELAD - GALPÃO {n} · {tipo}`** quando `galpao_id` estiver preenchido.
- Siglas de setor do CELAD que **não** são unidades (ex.: `GBSAGH`) podem ser listadas em código em `PatrimonioListaImportService._siglasCeladGalpao` para não gerar aviso de “SIGLA não encontrada”.

No Supabase, após `docs/supabase_galpoes_centro_logistico.sql`, execute também **`docs/supabase_alter_patrimonio_galpao.sql`** (coluna `galpao_id`).

Para **número de patrimônio** na tabela: **`docs/supabase_alter_patrimonio_numero_patrimonio.sql`**.

Na tela **Patrimônio consolidado**: padronização manual ou **em lote** (seleção + botão), colunas **Nº patrim.** e **Nº série**, e rolagem horizontal em telas estreitas.

## Fluxo no app

1. **Unidade hospitalar** → botão **Patrimônio**.
2. Ícone **upload** (barra superior): selecionar `.csv` ou `.xlsx` (ex.: *LISTA ACOMPANHAMENTO.xlsx*).
3. Para cada linha:
   - Calcula **compatibilidade (%)** com o melhor item da base **RENEM** (item, definição e código).
   - Associa à **unidade** pela SIGLA em LOCALIZAÇÃO ATUAL.
   - Se a SIGLA não existir no cadastro, o registro entra no **consolidado** sem `unidade_id` e um aviso é mostrado.
4. **Visão consolidada** (ícone de tabela na barra): todos os equipamentos importados/manuais.

## Banco de dados

No **SQL Editor** do Supabase, execute **apenas**:

- `docs/supabase_criar_tabela_unidade_patrimonio_equipamentos.sql`

Esse script cria a tabela completa (manual + importação).  
Só use `supabase_alter_unidade_patrimonio_import.sql` se você **já tinha** a tabela numa versão antiga e precisa acrescentar colunas sem recriar.

## Exportar Excel para CSV

No Excel: **Arquivo → Salvar como** → CSV (separado por ponto e vírgula) se preferir importar CSV.
