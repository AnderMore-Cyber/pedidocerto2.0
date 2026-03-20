# Galpões — Centro Logístico de Armazenamento e Distribuição

## Banco (Supabase)

Execute o script **`supabase_galpoes_centro_logistico.sql`** no SQL Editor.

- Tabela **`galpoes`**: número, tipo de armazenamento, vínculo opcional com outra **secretaria** (ex.: Saúde) e texto livre para **superintendência / setor**.
- Coluna **`secretarias.organograma_modo`**: `padrao` (adjuntas + unidades) ou `centro_logistico` (filhos = galpões).

## Comportamento no app

- Secretarias com **`organograma_modo = 'centro_logistico'`** ou cujo nome indique **centro logístico + armazenamento/distribuição** passam a mostrar **galpões** em vez de Secretaria Adjunta / Unidade Hospitalar.
- Ao clicar em **+**, abre o cadastro de **galpão** (número, tipo, secretaria vinculada, superintendência/setor).
- Depois de escolher **“Vincular à secretaria”** (ex.: Saúde), o campo **Superintendência / setor** vira uma **lista** com as **adjuntas, unidades e setores** já cadastrados no organograma **dessa** secretaria. Há também **“Outro (digitar…)”** para texto livre.

## Opcional no Supabase

Para marcar explicitamente o centro logístico:

```sql
UPDATE secretarias
SET organograma_modo = 'centro_logistico'
WHERE id = '<uuid da secretaria>';
```

## RLS

Configure políticas na tabela `galpoes` conforme seu modelo (leitura para usuários autenticados; escrita só para administradores, se aplicável).
