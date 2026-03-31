# API de usuários (somente leitura)

API para outro sistema consumir os dados da tabela **usuários** do Macro Sigma-H, apenas leitura.

---

## Como testar agora

1. **Deploy da função e configurar a chave** (uma vez):
   ```bash
   cd d:\pedidocerto2.0
   supabase login
   supabase link --project-ref bwdyzdhguwknbcagdado
   supabase secrets set API_LEITURA_USUARIOS_KEY=MinHaChaveSecreta123
   supabase functions deploy usuarios-api
   ```
   Troque `MinHaChaveSecreta123` por uma chave forte (ex.: gere em https://randomkeygen.com/).

2. **Testar no navegador:** abra o arquivo `docs/testar-api-usuarios.html` no Chrome/Edge, cole a mesma chave no campo "API Key", clique em **Chamar API** e confira a resposta.

3. **Testar no terminal (curl):** use a chave anônima do projeto (Settings → API) e a chave do secret:
   ```bash
   curl -X GET "https://bwdyzdhguwknbcagdado.supabase.co/functions/v1/usuarios-api?limit=5" \
     -H "Authorization: Bearer SUA_CHAVE_ANON" \
     -H "x-api-key: MinHaChaveSecreta123"
   ```

4. **No outro sistema:** envie os dois headers: `Authorization: Bearer <anon_key>` e `x-api-key: <sua_chave_secreta>` (em variável de ambiente ou config, nunca no código).

---

## Opção 1: Edge Function (recomendada)

Endpoint protegido por **API key**. Você define a chave no Supabase e o outro sistema envia no header.

### URL

```
GET https://bwdyzdhguwknbcagdado.supabase.co/functions/v1/usuarios-api
```

### Autenticação

O Supabase exige **dois** headers para aceitar a chamada à Edge Function:

| Header          | Valor |
|-----------------|--------|
| `Authorization` | `Bearer <chave_anon_do_projeto>` — chave anônima (Settings → API no Dashboard). Necessária para o gateway do Supabase. |
| `x-api-key`     | Chave que você configurou no secret `API_LEITURA_USUARIOS_KEY` (veja abaixo). Usada pela função para autorizar o acesso. |

### Configurar a API key no Supabase

1. Acesse o projeto no [Supabase Dashboard](https://supabase.com/dashboard).
2. Vá em **Project Settings** → **Edge Functions** (ou **Secrets**).
3. Adicione um secret:
   - **Name:** `API_LEITURA_USUARIOS_KEY`
   - **Value:** uma chave forte (ex.: gere em https://randomkeygen.com/ e use “Code Ignition Key”).
4. Faça o deploy da função (se ainda não fez):
   - No terminal: `supabase functions deploy usuarios-api --project-ref bwdyzdhguwknbcagdado`

### Parâmetros de query (opcionais)

| Parâmetro       | Descrição |
|-----------------|-----------|
| `perfil_sistema` | Filtrar por perfil: `usuario`, `administrador` ou `pendente_aprovacao` |
| `limit`        | Máximo de registros (padrão 1000, máx. 5000) |
| `offset`       | Deslocamento para paginação (padrão 0) |

### Exemplo de resposta

```json
{
  "usuarios": [
    {
      "id": "uuid",
      "nome": "Nome do Usuário",
      "email": "email@exemplo.com",
      "matricula": "12345",
      "perfil_sistema": "usuario",
      "unidade_lotacao": "Unidade X",
      "setor_lotacao": "Setor Y",
      "cargo": "Cargo",
      "situacao": "Ativo",
      "nascimento": "1990-01-15",
      "data_posse": "2020-03-01",
      "regime_contrato": "CLT",
      "carga_horaria": "40h",
      "escolaridade": "Superior",
      "formacao": "Área X",
      "contato": "(65) 99999-9999",
      "documento": "123.456.789-00"
    }
  ],
  "total": 1
}
```

### Exemplo de chamada (curl)

Substitua `SUA_CHAVE_ANON` (Settings → API) e `SUA_API_KEY` (a mesma do secret `API_LEITURA_USUARIOS_KEY`):

```bash
curl -X GET "https://bwdyzdhguwknbcagdado.supabase.co/functions/v1/usuarios-api?limit=10" \
  -H "Authorization: Bearer SUA_CHAVE_ANON" \
  -H "x-api-key: SUA_API_KEY"
```

### Exemplo em JavaScript (fetch)

```javascript
const ANON_KEY = 'sua_chave_anon_do_projeto';  // Settings → API no Dashboard
const API_KEY = 'sua_chave_API_LEITURA_USUARIOS_KEY';

const response = await fetch(
  'https://bwdyzdhguwknbcagdado.supabase.co/functions/v1/usuarios-api?limit=100',
  {
    headers: {
      'Authorization': 'Bearer ' + ANON_KEY,
      'x-api-key': API_KEY,
    },
  }
);
const { usuarios, total } = await response.json();
```

---

## Opção 2: REST API direta do Supabase

Se preferir usar a REST API nativa do Supabase na tabela `usuarios`, use o endpoint abaixo.  
É necessário que exista uma política RLS permitindo **SELECT** para o role que você usar (por exemplo `anon` ou um JWT customizado). Veja o script em `supabase/RLS_USUARIOS_LEITURA_ANON.sql` (se existir).

### URL

```
GET https://bwdyzdhguwknbcagdado.supabase.co/rest/v1/usuarios?select=*
```

### Headers

| Header          | Valor |
|-----------------|--------|
| `apikey`        | Chave anônima do projeto (Settings → API) |
| `Authorization` | `Bearer <mesma_chave_anon>` |

### Seleção de colunas

Use o parâmetro `select` para trazer só as colunas desejadas:

```
?select=id,nome,email,matricula,perfil_sistema,unidade_lotacao,setor_lotacao,cargo,situacao
```

### Filtros e ordem

- Filtrar: `?perfil_sistema=eq.usuario`
- Ordenar: `?order=nome.asc`
- Paginação: `?limit=100&offset=0`

Exemplo completo:

```
GET .../rest/v1/usuarios?select=id,nome,email,perfil_sistema&perfil_sistema=eq.usuario&order=nome.asc&limit=100
```

---

## Deploy da Edge Function (Opção 1)

Com [Supabase CLI](https://supabase.com/docs/guides/cli) instalado e logado:

```bash
cd d:\pedidocerto2.0
supabase login
supabase link --project-ref bwdyzdhguwknbcagdado
supabase secrets set API_LEITURA_USUARIOS_KEY=sua_chave_secreta_aqui
supabase functions deploy usuarios-api
```

Substitua `sua_chave_secreta_aqui` por uma chave forte e use a mesma chave no header `x-api-key` no outro sistema.
