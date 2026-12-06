# GameAval.io — Contexto do projeto (leia isto primeiro)

> Documento para **membros do grupo** e para **assistentes de IA** que forem continuar o trabalho.
> Resume o que existe, o que foi testado (com resultados) e o que falta. Estado em **01/12/2026**.
> Fonte de verdade do contrato HTTP: [`api.md`](./api.md). Se este texto divergir dele, vale o `api.md`.

## 1. O projeto em uma frase

Plataforma de avaliação de jogos no estilo Letterboxd: usuários escrevem reviews com nota de 1 a 5, curtem reviews,
seguem outros jogadores e veem rankings da comunidade. Trabalho da disciplina de **Web** (graduação), nível
**introdutório**: persistência, sessão/cookie e validações decentes, sem exagero de robustez.

**Stack:** backend em **Elixir + Phoenix + Ecto** (PostgreSQL); frontend em HTML/CSS/JS puro (módulos ES), sem
framework e sem bundler.

## 2. Estado atual

| Parte | Estado |
|---|---|
| Frontend (8 páginas) | ✅ Pronto, mas ainda usa **mocks + `localStorage`**. **Não chama a API.** |
| Contrato da API (`docs/api.md`) | ✅ Escrito (22 endpoints). |
| Backend (Phoenix) | ✅ Implementado: os 22 endpoints, sessão por cookie, seeds. **124 verificações de contrato OK** (seção 7). |
| **Integração frontend ↔ backend** | ❌ **A fazer** (próximo passo, seção 9). |
| Deploy / banco hospedado | ❌ A fazer. |
| Testes ExUnit dos endpoints | ❌ Não existem (a cobertura é o script `smoke-api.mjs`). |

## 3. Estrutura do repositório

```text
game-ratings-platform/
├── README.md
├── docs/
│   ├── api.md                  # CONTRATO da API (o que o frontend consome)
│   └── contexto-projeto.md     # este arquivo
├── frontend/                   # HTML/CSS/JS estático
│   ├── Pages/ Scripts/ Style/ assets/
│   ├── Mocks/                  # dados falsos atuais (games, users, reviews, likes, follows)
│   └── tests/                  # smoke tests em Node (testam os stores com mocks)
└── backend/                    # Aplicação Phoenix
    ├── lib/game_aval/          # contexts: Accounts, Catalog, Reviews, Social, Community (+ Pagination)
    ├── lib/game_aval_web/      # router, plugs, controllers (*_controller.ex) e JSON (*_json.ex)
    ├── priv/repo/migrations/   # 5 tabelas: users, games, reviews, likes, follows
    ├── priv/repo/seeds.exs     # + seeds/games.json e seeds/demo.json
    └── scripts/smoke-api.mjs   # teste de contrato da API (Node, sem dependências)
```

O Phoenix **também serve o frontend** (`Plug.Static`, a partir de `frontend/`): página e API ficam na **mesma
origem**, então não há CORS e o cookie de sessão vai automaticamente nos `fetch` do mesmo domínio.
`GET /` redireciona para a página inicial.

## 4. O que foi feito no backend

### 4.1 Arquitetura

Fluxo de uma requisição: **Router → plugs (header anti-CSRF, sessão, usuário logado) → Controller → Context → Ecto/Repo**;
a resposta sai por um módulo `*_json.ex`. Erros esperados passam pelo `FallbackController`.

| Context | Responsabilidade |
|---|---|
| `Accounts` | cadastro, autenticação e edição de perfil (`User`) |
| `Catalog` | catálogo de jogos, somente leitura (`Game`) |
| `Reviews` | listar, criar/editar (upsert) e curtir/descurtir (`Review`, `Like`) |
| `Social` | perfil público, seguir/deixar de seguir, listas, sugestões e "popular" (`Follow`) |
| `Community` | estatísticas e rankings da Comunidade |

Plugs: `RequireFetchHeader` (CSRF), `FetchCurrentUser` (lê a sessão e põe `current_user` em `conn.assigns`) e `RequireUser`
(rotas que exigem login: `401`). Tudo o que é derivado (médias, contagens, rankings) é consulta SQL, sem tabela de cache.

### 4.2 Endpoints (22), conforme `router.ex`

Formatos e mensagens de erro: `docs/api.md`. "login" = exige sessão (senão `401 unauthenticated`).

| Método e rota | Auth | Função |
|---|---|---|
| `POST /api/auth/register` | público | cria conta e já inicia a sessão (`201`) |
| `POST /api/auth/login` | público | inicia a sessão |
| `POST /api/auth/logout` | público | encerra a sessão (`204`, idempotente) |
| `GET /api/me` | login | usuário logado |
| `PATCH /api/me` | login | edita `displayName` e `bio` |
| `GET /api/me/suggested-users` | login | jogadores sugeridos |
| `GET /api/me/popular-games` | login | jogos populares entre quem sigo |
| `GET /api/games` · `GET /api/games/:id` | público | catálogo com `ratingAverage`/`ratingCount` calculados |
| `PUT /api/games/:id/review` | login | cria **ou** edita a review do usuário (upsert) |
| `GET /api/reviews` | público* | filtros `gameId`, `userId`, `scope=all\|following`, `limit`, `offset` (*`scope=following` exige login) |
| `PUT` / `DELETE /api/reviews/:id/like` | login | curtir / descurtir (idempotentes) |
| `GET /api/users/:id` | público | perfil com contagens e `followedByMe` |
| `GET /api/users/:id/following` · `/followers` | público | listas paginadas |
| `PUT` / `DELETE /api/users/:id/follow` | login | seguir / deixar de seguir (idempotentes) |
| `GET /api/community/stats` · `most-liked` · `top-games` · `top-reviewers` | público | página Comunidade |

### 4.3 Decisões e comportamentos

- **Sessão por cookie** (não JWT): assinado e criptografado, `HttpOnly`, `SameSite=Lax`, 7 dias, `Secure` em produção
  (`secure: Mix.env() == :prod`, calculado na compilação). Guarda **apenas o `user_id`** (`endpoint.ex`).
- **CSRF:** toda escrita (`POST/PUT/PATCH/DELETE`) exige o header `X-Requested-With: fetch`; sem ele: `403`.
- **Senha:** hash com a biblioteca **`pbkdf2_elixir`** (`Pbkdf2.hash_pwd_salt`); limite de 72 bytes. Login com e-mail
  inexistente e com senha errada devolve a **mesma** resposta `401`.
- **`pbkdf2_elixir`:** além de Phoenix e Ecto, o `mix.exs` inclui `pbkdf2_elixir` (biblioteca Elixir pura, não exige
  compilador C). É a biblioteca ensinada na disciplina (Unidade 4.4), então não há o que confirmar.
- Uma review por usuário por jogo (o `PUT` cria na 1ª vez e edita nas seguintes); o autor vem da sessão, o jogo vem da URL
  e `userId` enviado no corpo é ignorado.
- Não se curte a própria review nem se segue a si mesmo (`422`). Id que não é UUID válido responde `404`, não `500`.
- `limit` acima de 100 vira 100; `limit`/`offset` inválidos, `scope` desconhecido e `userId` inválido respondem `400`.
- Médias com 1 casa decimal; mensagens de validação em inglês, prontas para a tela (`error.message`).

## 5. Mocks e seeds

### 5.1 Frontend: `frontend/Mocks/` (hoje é a "fonte de dados" das páginas)

| Arquivo | Conteúdo |
|---|---|
| `games.js` | 14 jogos + `getGameById` |
| `users.js` | 5 usuários (`demo-player`, `u-aria`, `u-leo`, `u-maya`, `u-jon`) + `DEMO_USER_ID = "demo-player"` |
| `reviews.js` | 20 reviews (`rv-001`…`rv-020`) |
| `likes.js` | 46 curtidas |
| `follows.js` | 10 relações de seguir |

Os stores em `frontend/Scripts/*Store.js` leem esses mocks e gravam alterações no `localStorage`. É esse comportamento
que a integração deve **substituir por chamadas à API**. (O "game log" foi removido do produto.)

### 5.2 Backend: não há mocks, há **seeds** (dados reais no Postgres)

`mix ecto.setup` carrega (`priv/repo/seeds.exs`, dados em `priv/repo/seeds/*.json`, gerados a partir dos mocks):

- **14 jogos**, sempre (idempotente: `on_conflict: :nothing`).
- **Só em dev, e só se ainda não houver usuários:** 5 usuários, 20 reviews, 46 curtidas e 10 follows.

Detalhes que importam:

- Senha de todos os usuários demo: **`senha12345`**. Perfil principal: `demo@example.com`.
- Os ids de texto dos mocks (`u-aria`, `rv-001`) viram **UUIDs gerados** a cada seed; não são estáveis entre `mix ecto.reset`.
- **As datas dos mocks são mantidas** (setembro/outubro de 2026). Consequência: em `GET /api/community/most-liked`,
  os filtros `period=week` e `period=month` voltam **vazios**. Ver pendência 9.2.
- Para recriar tudo: `mix ecto.reset` (apaga o banco).

## 6. Como rodar

Pré-requisitos: **Elixir 1.17+** (com Erlang/OTP), **PostgreSQL** rodando e **Node.js** (para os testes).

```bat
cd backend
mix deps.get
mix ecto.setup        :: cria o banco, roda as migrations e as seeds
mix phx.server        :: http://localhost:4000 (abre o frontend e serve /api)
```

**Credenciais do Postgres.** `config/dev.exs` e `config/test.exs` usam usuário `postgres`, senha `postgres`, host
`localhost`, banco `game_aval_dev` (valores padrão, fixos no arquivo). Se a sua instalação usa **outra senha**
(erro `28P01 invalid_password`), edite `dev.exs` **só na sua máquina** e peça ao Git para ignorar essa alteração, para
**não subir a sua senha ao GitHub**:

```bat
git update-index --skip-worktree backend/config/dev.exs
```

(Para voltar a rastrear: `git update-index --no-skip-worktree backend/config/dev.exs`.)
As linhas `FORMATTER ERROR` que acompanham o `28P01` no Windows em português são só ruído de codificação do log.

## 7. Como testar e resultados

### 7.1 Backend — teste de contrato (`scripts/smoke-api.mjs`)

Faz requisições HTTP reais contra o servidor, com sessão por cookie, e confere status, formato do JSON, mensagens
de erro e regras de negócio contra o `api.md`.

```bat
cd backend
mix ecto.reset              :: banco zerado com as seeds (recomendado: o script cria usuário e review)
mix phx.server              :: terminal 1
node scripts/smoke-api.mjs  :: terminal 2
```

**Resultado (executado no Windows pelo autor do backend, banco recém-semeado): 124 verificações OK, 0 falhas.**
Cobre:

- Raiz e frontend estático; catálogo (14 jogos, `rdr2` com média 4.7 e 3 reviews, campos do contrato, `404`).
- Listagem de reviews: formato, ordem, `likedByMe`, filtros `gameId`/`userId`, paginação sem repetição,
  `limit=500` → 100, `limit=abc`/`offset=-1`/`scope` e `userId` inválidos → `400`, `scope=following` sem login → `401`.
- Comunidade: `stats`, `most-liked` (ordem e desempate), `top-games`, `top-reviewers`.
- Usuários e seguidores: contagens, `joinedAt` só data, sem e-mail em perfil público, `404`, ordem das listas, `limit`.
- Segurança: `403` sem `X-Requested-With`; `401` em todas as rotas que exigem login; logout idempotente.
- Autenticação: senha errada e e-mail desconhecido (mesma mensagem), e-mail com espaços/maiúsculas, cadastro inválido
  (`422` com `fields`), e-mail e username repetidos, cadastro já inicia sessão, logout, novo usuário consegue entrar.
- Perfil (`PATCH /me`), `scope=following`, `suggested-users`, `popular-games` (inclui `limit=0` → `400`).
- Curtidas e follows: idempotência, `422` (própria review / a si mesmo), `404` (inexistente ou id inválido).
- Review: criar e editar (autor da sessão, `createdAt` fixo, `updatedAt` muda, média recalculada, uma review por jogo),
  validação com as 3 mensagens, corpo vazio, jogo inexistente.

### 7.2 Backend — `mix test` (ExUnit)

```bat
cd backend && mix test
```

**Não verificado neste estado do código.** Existem apenas `test/game_aval_web/controllers/error_json_test.exs` e os
arquivos de suporte; não há testes ExUnit dos endpoints. Rodar e registrar o resultado aqui.

### 7.3 Frontend — smoke tests em Node (stores + mocks)

```bat
:: a partir da raiz do repositório
for %f in (frontend\tests\*.mjs) do node %f
```

**Resultados não registrados para esta versão do frontend.** Observação: numa versão anterior, `profile-smoke.mjs` e
`reviews-smoke.mjs` falhavam com `ERR_MODULE_NOT_FOUND ... frontend/frontend/...` porque importavam `../frontend/...`
(caminho de quando os testes ficavam na raiz). Se acontecer, trocar `../frontend/` por `../` nos imports (e no `new URL`
de `profile-smoke.mjs`). Estes testes validam código que **será substituído** na integração.

### 7.4 Testar na mão (`curl`)

```bat
curl -i -c cookies.txt -X POST http://localhost:4000/api/auth/login -H "Content-Type: application/json" -H "X-Requested-With: fetch" -d "{\"email\":\"demo@example.com\",\"password\":\"senha12345\"}"
curl -b cookies.txt http://localhost:4000/api/me
curl http://localhost:4000/api/games/rdr2
```

(`cookies.txt` é local e já está no `.gitignore`.)

## 8. Escopo da verificação (transparência)

Revisão feita em 01/12/2026 sobre: o `mix.exs`, `accounts/user.ex`, `endpoint.ex`, `router.ex`, `config/dev.exs`,
`config/test.exs`, `seeds.exs`, a lista de arquivos do backend e a saída completa do `smoke-api.mjs`. Os demais módulos
(`reviews.ex`, `social.ex`, `community.ex`, controllers, `runtime.exs`…) **não foram lidos**: o que se afirma sobre eles
vem do comportamento observado pelos 124 testes. Itens não verificados: `runtime.exs`/deploy, `mix test`, os testes do
frontend nesta versão, concorrência, carga e limite de tentativas de login (**não há rate limit**).

## 9. O que falta fazer

### 9.1 Integração do frontend com a API (principal)

Detalhes na seção 7 do `api.md`. Resumo:

- [ ] Criar `frontend/Scripts/api.js`: `fetch` de mesma origem; `X-Requested-With: fetch` e `Content-Type: application/json` nas escritas; transformar `{error: {message}}` em `Error`.
- [ ] Trocar cada store (`reviewStore`, `likeStore`, `followStore`, `userStore`, `activityStore`, `communityStore`) por chamadas à API, **removendo `localStorage` e os imports de `Mocks/*`**.
- [ ] Carregar `GET /api/games` uma vez por página (cache em memória) para manter `getGameById` síncrono.
- [ ] Substituir `DEMO_USER_ID` pelo usuário de `GET /api/me` (`401` = visitante).
- [ ] Usar `review.author`, `review.likeCount` e `review.likedByMe` em vez de `getPublicUser`, `getLikeCount`, `hasLiked`.
- [ ] Tratar `ratingAverage: null` ("No ratings yet") em `gameCards.js`, `gamePage.js`, `searchPage.js`.
- [ ] Remover a lógica/mensagens de `persisted` ("saved in this browser").
- [ ] `authPage.js`: enviar os formulários de verdade, redirecionar após login, adicionar logout e alternar o link "Log In" conforme a sessão.
- [ ] Depois: remover `frontend/Mocks/` (hoje o Phoenix ainda o serve) e reescrever/remover `frontend/tests/`.
- [ ] Validar no navegador com `demo@example.com` / `senha12345`.

### 9.2 Backend

- [ ] **Seeds com datas dos mocks:** `most-liked` com `week`/`month` fica vazio na demonstração. Deslocar as datas das seeds para que o evento mais recente caia em "ontem" (mantendo as distâncias entre eventos).
- [x] ~~Decidir sobre `pbkdf2_elixir`~~: resolvido, é a biblioteca ensinada na Unidade 4.4 (seção 4.3).
- [ ] Rodar `mix test` e registrar o resultado; opcionalmente escrever testes ExUnit dos endpoints.
- [ ] Opcional: ler `DB_PASSWORD` etc. de variáveis de ambiente no `dev.exs`, para ninguém precisar editar o arquivo.

### 9.3 Deploy e banco em produção

- [ ] Escolher a hospedagem (aplicação Phoenix + PostgreSQL gerenciado).
- [ ] Conferir `config/runtime.exs` (variáveis de produção como `DATABASE_URL`, `SECRET_KEY_BASE`) — não foi revisado.
- [ ] `endpoint.ex` serve o frontend por um **caminho absoluto calculado na compilação** (`Path.expand("../../../frontend", __DIR__)`): em dev funciona; em produção a pasta `frontend/` precisa estar nesse caminho ou o endpoint precisa ser ajustado (por exemplo, copiar o frontend para `priv/`).
- [ ] Rodar as migrations no deploy e carregar **só o catálogo** (os dados demo já só entram em `dev`).
- [ ] Cookie `Secure` em produção exige HTTPS no domínio.

## 10. Convenções para quem for alterar o código

1. **Contrato primeiro:** mudou algo na API? Altere `docs/api.md`, depois backend e frontend.
2. JSON em **camelCase**; banco e Elixir em `snake_case`.
3. **Nunca** versionar credenciais reais, `.env`, `cookies.txt`, `_build/` ou `deps/`.
4. Migrations já aplicadas não se editam: crie uma nova.
5. Mudou uma regra de validação? Ajuste a seção 4 do `api.md` e o `backend/scripts/smoke-api.mjs`.