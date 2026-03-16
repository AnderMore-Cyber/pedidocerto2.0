# Cadastro Mestre de Blocos Hospitalares

Consolidação final de todos os Blocos Hospitalares, com dados de alta complexidade e colunas de inteligência (Porte, Complexidade, Dependência, Normativas e Requisitos Técnicos).

## Arquivos

| Arquivo | Uso |
|--------|-----|
| `Cadastro_Mestre_Blocos_Hospitalares.csv` | Fonte em CSV (separador `;`), ideal para Excel em português. |
| `supabase_criar_tabela_blocos_hospitalares.sql` | Cria a tabela de blocos. Execute primeiro. |
| `supabase_inserir_blocos_hospitalares.sql` | Insere ou atualiza os 30 blocos. |
| `cad_salas_hospitalares.csv` | Mapeamento de salas por bloco (separador `;`). |
| `supabase_criar_tabela_salas_hospitalares.sql` | Cria a tabela de salas (depende da tabela de blocos). |
| `supabase_inserir_salas_hospitalares.sql` | Insere as salas iniciais por bloco. |
| `supabase_criar_tabela_sala_equipamento_padrao.sql` | Padrão de equipamentos (RENEM) por sala: fixo/por leito. |
| `supabase_criar_tabela_unidade_blocos_salas.sql` | Blocos e instâncias de salas por unidade hospitalar. |

## Como importar no Supabase

1. No **SQL Editor** do Supabase, execute na ordem:
   - `supabase_criar_tabela_blocos_hospitalares.sql`
   - `supabase_inserir_blocos_hospitalares.sql`
   - `supabase_criar_tabela_salas_hospitalares.sql`
   - `supabase_inserir_salas_hospitalares.sql`
   - `supabase_criar_tabela_sala_equipamento_padrao.sql` (depende de `renem_equipamentos`)
   - `supabase_criar_tabela_unidade_blocos_salas.sql`

2. **Alternativa via CSV:** no Dashboard do Supabase, Table Editor → criar tabela com as colunas abaixo e importar o CSV. Se o cabeçalho do CSV tiver acentos/espaços, renomeie as colunas para os nomes da tabela (snake_case).

## Estrutura da tabela

- **id** (text, PK): identificador do bloco (ex.: B-ADM, B-CIR).
- **nome_bloco**: nome do bloco.
- **classificacao**: Administrativo, Apoio Diagnóstico, Apoio Técnico, Assistencial.
- **tipo_risco**: Não crítico, Semi-crítico, Crítico.
- **complexidade**: Média, Alta, Média/Alta.
- **porte_sugerido**: Todos, Médio/Grande, Grande.
- **qde_leitos_min**: quantidade mínima de leitos ou N/A.
- **blocos_dependentes**: lista de IDs de blocos dos quais este depende (ex.: B-CME, B-LAB). Pode ser tratada como texto ou, no futuro, tabela de junção.
- **descricao_tecnica**, **motivo_inclusao**, **especialidades_indicadas**: texto livre.
- **fonte_normativa**: RDC, Portaria, NR etc.
- **acesso_restrito**, **climatizacao_especial**, **gases_medicinais**: Sim/Não/Parcial.

## Inteligências principais

- **Blocos_Dependentes (interdependência):** permite ao sistema validar se o hospital tem a infraestrutura mínima para abrir um novo serviço (ex.: abrir Cirurgia sem CME).
- **Tipo_Risco:** define protocolos de limpeza e requisitos de materiais de acabamento.
- **Complexidade e Porte:** apoiam o planejamento da rede (ex.: blocos exclusivos de hospitais regionais de grande porte).
- **Fonte_Normativa:** embasamento para auditorias e vigilância sanitária.

## Salas hospitalares

Cada bloco pode ter várias **salas** (tabela `salas_hospitalares`): id da sala, id do bloco (FK), nome da sala, tipo de risco, dependência direta, área mínima (m²), gases medicinais, exigência sanitária e fonte normativa. No app, ao abrir o detalhe de um bloco (Blocos Hospitalares), são listadas as salas daquele bloco e há opção para **cadastrar nova sala**, **padronizar equipamentos** (RENEM: fixo ou por leito) ou editar a sala.

## Padrão de equipamentos por sala (RENEM)

A tabela `sala_equipamento_padrao` vincula cada tipo de sala a itens do RENEM com **tipo de quantidade**: **fixo** (quantidade única na sala) ou **por leito** (multiplica pela quantidade de leitos). Na tela Blocos Hospitalares → detalhe do bloco → ícone "Padronizar equipamentos" em uma sala, o usuário adiciona equipamentos do RENEM e informa se é fixo ou por leito e a quantidade. Esses valores são usados ao registrar salas na unidade.

## Blocos e salas na unidade hospitalar

As tabelas `unidade_blocos` e `unidade_bloco_salas` permitem definir quais blocos e salas cada unidade possui. Na tela da unidade (detalhe) → **Blocos e salas**: adiciona-se blocos; em cada bloco, adiciona-se salas escolhendo o **tipo de sala** (ex.: Isolamento UTI) e a **quantidade de leitos**. O sistema gera o nome da instância em ordem (ex.: Isolamento UTI 01, 02, 03). Ao visualizar a sala, exibe-se a lista pré-definida de equipamentos: itens fixos permanecem; itens por leito são multiplicados pela quantidade de leitos, com valores estimados RENEM.

## Dica para o desenvolvedor

- A coluna **id** é a chave primária (blocos e salas).
- **blocos_dependentes** pode ser mantida como texto (lista de IDs separados por vírgula) ou normalizada para uma tabela de junção `bloco_depende_de (bloco_id, depende_de_id)` se for preciso consultar relações de forma relacional.
