# Importação LISTA ACOMPANHAMENTO (patrimônio)

## Colunas esperadas na planilha (CSV ou XLSX)

| Coluna no arquivo | Uso |
|-------------------|-----|
| **EQUIPAMENTO** (obrigatória) | Texto livre do equipamento levantado. |
| **LOCALIZAÇÃO ATUAL** | SIGLA da unidade hospitalar (deve existir no cadastro de unidades, campo **Sigla**). |
| **DESTINO** | Código CNES de destino (exibido em destaque na lista). |

O sistema detecta o cabeçalho por nomes que contenham `equipamento`, `localizacao` / `local` e `destino` (acentos e maiúsculas são aceitos).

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
