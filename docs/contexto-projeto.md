# GameAval.io — Contexto do projeto (leia isto primeiro)

> Documento para **membros do grupo** e para **assistentes de IA** que forem continuar o trabalho.
> Resume o que existe, o que foi testado (com resultados) e o que falta. Estado em **06/12/2026**.
> Fonte de verdade do contrato HTTP: [`api.md`](./api.md). Se este texto divergir dele, vale o `api.md`.
> O que mudou em 06/12/2026 está detalhado na **seção 9**.

## 1. O projeto em uma frase

Plataforma de avaliação de jogos no estilo Letterboxd: usuários escrevem reviews com nota de 1 a 5, curtem reviews,
seguem outros jogadores e veem rankings da comunidade. Trabalho da disciplina de **Web** (graduação), nível
**introdutório**: persistência, sessão/cookie e validações decentes, sem exagero de robustez.

**Stack:** backend em **Elixir + Phoenix + Ecto** (PostgreSQL); frontend em HTML/CSS/JS puro (módulos ES), sem
framework e sem bundler. Hospedagem no **Render** (Web Service + PostgreSQL).

**Site no ar:** <https://gameaval-io.onrender.com>

## 2. Estado atual

| Parte | Estado |
|---|---|
| Frontend (8 páginas) | ✅ Pronto e **ligado à API** (sem mocks, sem `localStorage`). |
| Contrato da API (`docs/api.md`) | ✅ Escrito (22 endpoints). |
| Backend (Phoenix) | ✅ Implementado: os 22 endpoints, sessão por cookie, seeds. |
| Integração frontend ↔ backend | ✅ Feita e testada no navegador (seção 9.1). |
| Dados de demonstração | ✅ Datas deslocadas para terminar "ontem"; liberáveis em produção com `SEED_DEMO=true` (seção 9.3). |
| Testes | ✅ `mix test`: **22 testes, 0 falhas**. `smoke-api.mjs`: **124 verificações, 0 falhas** (seção 7). |
| Deploy | ✅ No ar no Render, a partir da branch `main` (seções 9.2 e 11). |
| Documentação | ✅ README atualizado (site, como rodar, testes, deploy) e este arquivo. |

## 3. Estrutura do repositório

```text
game-ratings-platform/
├── README.md                   # visão geral, site no ar, como rodar, testes e deploy
├── .gitattributes              # força fim de linha LF nos scripts que rodam no Linux do Render
├── docs/
│   ├── api.md                  # CONTRATO da API (o que o frontend consome)
│   └── contexto-projeto.md     # este arquivo
├── frontend/                   # HTML/CSS/JS estático, servido pelo Phoenix
│   ├── Pages/                  # as 8 páginas .html
│   ├── Scripts/                # JS das páginas; api.js, session.js, catalog.js e os *Store.js falam com a API
│   ├── Style/                  # style.css, activity.css, community.css
│   └── assets/images/          # capas dos jogos
└── backend/                    # Aplicação Phoenix
    ├── build.sh                # build de produção usado pelo Render
    ├── rel/overlays/bin/       # server (inicia em produção: migrations + seeds + site), migrate e versões .bat
    ├── lib/game_aval/          # contexts: Accounts, Catalog, Reviews, Social, Community (+ Pagination),
    │                           # Seeds (dados iniciais) e Release (tarefas de banco em produção)
    ├── lib/game_aval_web/      # router, plugs, controllers (*_controller.ex) e JSON (*_json.ex)
    ├── priv/repo/migrations/   # 5 tabelas: users, games, reviews, likes, follows
    ├── priv/repo/seeds.exs     # chama GameAval.Seeds; dados em seeds/games.json e seeds/demo.json
    ├── test/                   # testes ExUnit (api_test.exs, error_json_test.exs)
    └── scripts/smoke-api.mjs   # teste de contrato da API (Node, sem dependências)
```

As pastas `frontend/Mocks/` e `frontend/tests/` **não existem mais** (removidas na integração, seção 9.1).

O Phoenix **também serve o frontend** (`Plug.Static`): página e API ficam na **mesma origem**, então não há CORS e o
cookie de sessão vai automaticamente nos `fetch`. `GET /` redireciona para `/Pages/mainPage.html`.
De onde vêm os arquivos:

- **Desenvolvimento/teste:** direto da pasta `frontend/` do repositório (`Path.expand("../../../frontend", __DIR__)`).
- **Produção:** de `priv/frontend` dentro da release (`{:game_aval, "priv/frontend"}`); o `build.sh` copia o frontend
  para lá antes de compilar. `priv/frontend/` está no `.gitignore`.

Só as pastas `Pages`, `Scripts`, `Style` e `assets` são servidas (`only:` no `endpoint.ex`).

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

Módulos de apoio (adicionados em 06/12/2026):

| Módulo | Responsabilidade |
|---|---|
| `GameAval.Seeds` (`lib/game_aval/seeds.ex`) | carrega catálogo e dados de demonstração (seção 5) |
| `GameAval.Release` (`lib/game_aval/release.ex`) | `migrate/0`, `seed/0` e `rollback/2` para produção, onde o Mix não existe |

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
  compilador C).
- Uma review por usuário por jogo (o `PUT` cria na 1ª vez e edita nas seguintes); o autor vem da sessão, o jogo vem da URL
  e `userId` enviado no corpo é ignorado.
- Não se curte a própria review nem se segue a si mesmo (`422`). Id que não é UUID válido responde `404`, não `500`.
- `limit` acima de 100 vira 100; `limit`/`offset` inválidos, `scope` desconhecido e `userId` inválido respondem `400`.
- Médias com 1 casa decimal; mensagens de validação em inglês, prontas para a tela (`error.message`).
- Erros genéricos (`404`/`500` do Phoenix) também saem no formato do contrato: `{"error": {"code", "message"}}`
  (`ErrorJSON`).

## 5. Dados iniciais (seeds)

Não há mais mocks no frontend: todos os dados vêm do PostgreSQL. A lógica fica em **`GameAval.Seeds.run/1`**
(`lib/game_aval/seeds.ex`), usada por dois caminhos:

| Quem chama | Quando | Dados de demonstração? |
|---|---|---|
| `priv/repo/seeds.exs` | `mix ecto.setup`, `mix ecto.reset`, `mix setup` | em `dev`, ou com `SEED_DEMO=true` |
| `GameAval.Release.seed/0` | toda vez que o site liga em produção (`rel/overlays/bin/server`) | só com `SEED_DEMO=true` |

O que é carregado (dados em `priv/repo/seeds/*.json`, gerados a partir dos antigos mocks):

- **14 jogos**, sempre. Idempotente (`insert_all` com `on_conflict: :nothing`): rodar de novo não duplica.
- **Demonstração:** 5 usuários, 20 reviews, 46 curtidas e 10 relações de seguir. **Só se ainda não houver nenhum
  usuário** no banco, e tudo numa transação (entra tudo ou nada). Em produção isso significa: entra no primeiro
  deploy e depois nunca mais (os dados criados pelos usuários não são apagados).

Detalhes que importam:

- Senha de todos os usuários demo: **`senha12345`**. E-mails: `demo@example.com`, `aria_plays@example.com`,
  `jonquest@example.com`, `leo_checks@example.com`, `mayacodes@example.com`.
- Os ids de texto dos mocks (`u-aria`, `rv-001`) viram **UUIDs gerados** a cada seed; não são estáveis entre `mix ecto.reset`.
- **Datas deslocadas:** o JSON guarda as datas originais (setembro/outubro de 2026). Na hora de inserir, o seed calcula
  quantos dias somar para que o evento mais recente (review, curtida ou follow) caia em **"ontem" (UTC)** e soma esse
  número a todas as datas de reviews (`inserted_at`/`updated_at`), curtidas e follows, mantendo as distâncias entre os
  eventos. Em 06/12/2026 o deslocamento foi de 57 dias. Assim os filtros **"This week"** e **"This month"** da Comunidade
  (`most-liked?period=week|month`) sempre têm conteúdo.
- A **data de cadastro dos usuários (`joinedAt`) não é deslocada** (o `smoke-api` confere `joinedAt` da Aria = `2025-11-08`).
- O seed imprime um resumo, por exemplo:
  `Demonstração: 5 usuários, 20 reviews, 46 curtidas, 10 vínculos de seguir (datas deslocadas 57 dias; senha: senha12345)`.
- Para recriar tudo localmente: `mix ecto.reset` (apaga o banco; o servidor precisa estar desligado).

## 6. Como rodar

Pré-requisitos: **Elixir 1.17+** (com Erlang/OTP), **PostgreSQL** rodando e **Node.js 18+** (para o `smoke-api`).

```bat
cd backend
mix setup             :: deps.get + cria o banco, roda as migrations e as seeds
mix phx.server        :: http://localhost:4000 (abre o frontend e serve /api)
```

Não é preciso Live Server: o próprio Phoenix serve as páginas.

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

### 7.1 `mix test` (ExUnit)

```bat
cd backend
mix test
```

Usa o banco `game_aval_test` (criado sozinho) em modo *sandbox*: cada teste roda isolado e nada fica gravado. Não precisa
do servidor ligado.

**Resultado em 06/12/2026: 22 testes, 0 falhas.** Arquivos:

- `test/game_aval_web/controllers/api_test.exs` (novo, **20 testes**). Cada teste cria os próprios jogos e usuários.
  - **Jogos:** lista e detalhe públicos; jogo inexistente → `404` com `"Game not found."`.
  - **Autenticação:** cadastro abre a sessão e `/api/me` devolve o usuário; cadastro inválido → `422` com os 4 campos;
    e-mail repetido → `422`; login com senha errada → `401` e com a certa (e-mail com espaços/maiúsculas) → `200`;
    logout encerra a sessão; `/api/me` sem sessão → `401`; escrita sem `X-Requested-With` → `403`.
  - **Reviews:** criar, editar (mesma review, uma por pessoa por jogo) e média recalculada (5 → 4.0 com duas → 2.0 após
    edição); validação com as 3 mensagens; review sem login → `401`; `scope=following` sem login → `401`; `limit=abc` → `400`.
  - **Curtidas:** curtir e descurtir a review de outra pessoa (contagem 1 → 0); curtir a própria → `422`.
  - **Seguir:** seguir, `followedByMe` no perfil, deixar de seguir; seguir a si mesmo → `422`.
  - **Comunidade:** `stats` conta membros, reviews, curtidas e média.
  - **Seeds:** `GameAval.Seeds.run(demo: true)` carrega 5 membros / 20 reviews / 46 curtidas, `most-liked` com
    `period=week` e `period=month` **não vazio**, e rodar de novo não duplica (continua com 14 jogos e 5 membros).
- `test/game_aval_web/controllers/error_json_test.exs` (**2 testes**): ajustados para o formato de erro do contrato
  (antes esperavam o formato padrão do Phoenix e falhavam).
- `test/support/conn_case.ex`: removido `use GameAvalWeb, :verified_routes` (essa função não existe mais no projeto e
  impedia qualquer teste com `ConnCase` de compilar).

### 7.2 Teste de contrato (`scripts/smoke-api.mjs`)

Faz requisições HTTP reais contra um servidor rodando, com sessão por cookie, e confere status, formato do JSON,
mensagens de erro e regras de negócio contra o `api.md`.

```bat
cd backend
mix ecto.reset              :: banco zerado com as seeds (obrigatório: o script espera os números exatos das seeds)
mix phx.server              :: terminal 1
node scripts/smoke-api.mjs  :: terminal 2
```

Outro endereço: `set BASE_URL=http://localhost:4001` antes do `node` (no PowerShell: `$env:BASE_URL="..."`).
O script **cria dados** (um usuário `tester_...` e uma review do Demo no Jedi Survivor): rode `mix ecto.reset` depois
para limpar. **Não rode contra o site de produção.**

**Resultados em 06/12/2026: 124 verificações OK, 0 falhas** em dois cenários:
1. servidor de desenvolvimento (`mix phx.server`, porta 4000), banco recém-semeado;
2. **release de produção** gerada pelo `build.sh` (porta 4001, banco separado, `SEED_DEMO=true`), simulando o Render.

Mudança no script em 06/12/2026: a verificação de `most-liked` com `period=week` e `period=month` agora **exige itens**
(antes aceitava lista vazia por causa das datas antigas).

Cobre:

- Raiz e frontend estático; catálogo (14 jogos, `rdr2` com média 4.7 e 3 reviews, campos do contrato, `404`).
- Listagem de reviews: formato, ordem, `likedByMe`, filtros `gameId`/`userId`, paginação sem repetição,
  `limit=500` → 100, `limit=abc`/`offset=-1`/`scope` e `userId` inválidos → `400`, `scope=following` sem login → `401`.
- Comunidade: `stats`, `most-liked` (ordem, desempate, semana e mês com itens), `top-games`, `top-reviewers`.
- Usuários e seguidores: contagens, `joinedAt` só data, sem e-mail em perfil público, `404`, ordem das listas, `limit`.
- Segurança: `403` sem `X-Requested-With`; `401` em todas as rotas que exigem login; logout idempotente.
- Autenticação: senha errada e e-mail desconhecido (mesma mensagem), e-mail com espaços/maiúsculas, cadastro inválido
  (`422` com `fields`), e-mail e username repetidos, cadastro já inicia sessão, logout, novo usuário consegue entrar.
- Perfil (`PATCH /me`), `scope=following`, `suggested-users`, `popular-games` (inclui `limit=0` → `400`).
- Curtidas e follows: idempotência, `422` (própria review / a si mesmo), `404` (inexistente ou id inválido).
- Review: criar e editar (autor da sessão, `createdAt` fixo, `updatedAt` muda, média recalculada, uma review por jogo),
  validação com as 3 mensagens, corpo vazio, jogo inexistente.

### 7.3 Teste no navegador (06/12/2026)

- **Local (porta 4000)**, logado como `demo@example.com`: login e logout, validação do cadastro, criar review (a média do
  jogo atualiza na hora), curtir/descurtir, seguir/deixar de seguir, editar perfil, páginas Activity, Account e Community.
- **Comunidade com datas novas:** "This week" mostrou 12 reviews (antes vinha vazio).
- **Produção** (<https://gameaval-io.onrender.com>), só leitura: página inicial com carrossel e capas; `/api/games` com
  14 jogos; `/api/community/stats` = 5 membros, 20 reviews, 46 curtidas, média 4.6; `most-liked?period=week` com itens;
  `/api/me` sem login = `401`.
- O `401` que aparece no console do navegador como visitante é **esperado**: é o `GET /api/me` perguntando se há sessão.

### 7.4 Testar na mão (`curl`)

```bat
curl -i -c cookies.txt -X POST http://localhost:4000/api/auth/login -H "Content-Type: application/json" -H "X-Requested-With: fetch" -d "{\"email\":\"demo@example.com\",\"password\":\"senha12345\"}"
curl -b cookies.txt http://localhost:4000/api/me
curl http://localhost:4000/api/games/rdr2
```

(`cookies.txt` é local e já está no `.gitignore`.)

## 8. Escopo da verificação (transparência)

Verificado em 06/12/2026: `mix test` (22/22), `smoke-api.mjs` (124/124) no servidor de desenvolvimento e na release de
produção, testes no navegador (local e produção, seção 7.3), build de produção (`build.sh`) e deploy no Render.
**Não verificado:** concorrência, carga, limite de tentativas de login (**não há rate limit**), navegadores além do
Chromium, e o comportamento depois que o banco gratuito do Render expirar (seção 11).

## 9. O que foi feito em 06/12/2026

Commits na `main`, todos do Paulo:

| Commit | Descrição |
|---|---|
| `1650cfd` | feat: integra o frontend com a API do Phoenix |
| `a80386f` | feat: prepara deploy no Render, seeds com datas recentes e testes da API |
| `fb568bc` | docs: atualiza README com site no ar, como rodar, testes e deploy no Render |
| `40bf833` · `32368e1` | docs: ajustes no `contexto-projeto.md` e no comentário do `build.sh` |

Os dois primeiros foram feitos nas branches `feat/integracao-frontend-api` e `feat/deploy-render` e depois levados
para a `main` por *fast-forward* (sem conflito). As branches continuam no GitHub, mas a `main` é a referência.

### 9.1 Integração do frontend com a API (`1650cfd`)

O frontend deixou de usar mocks e `localStorage`: tudo passa pela API.

**Arquivos novos em `frontend/Scripts/`:**

| Arquivo | O que faz |
|---|---|
| `api.js` | Único ponto de contato com a API. `api(path, { method, body })` faz `fetch` em `/api...` na mesma origem (`credentials: "same-origin"`); nas escritas manda `X-Requested-With: fetch` e `Content-Type: application/json`; `204` devolve `null`; erro `{error: {code, message, fields}}` vira um `Error` com `message`, `status`, `code` e `fields`; falha de rede vira "Could not reach the server...". `query(params)` monta a query string ignorando valores vazios. |
| `session.js` | `loadCurrentUser()` chama `GET /api/me` uma vez por página (`401` = visitante, `null`). Substitui o antigo `DEMO_USER_ID`. `loginUrl(mode)` gera o link da tela de login com `next=` para voltar à página atual. `logout()` chama `POST /api/auth/logout` e volta para a home. Também troca o cabeçalho: visitante vê "Register \| Log In"; logado vê "Nome \| Log Out" (o nome leva ao próprio perfil). |
| `catalog.js` | `loadGames()` busca `GET /api/games` uma vez por página e guarda em memória; `getGames()` e `getGameById(id)` leem desse cache (síncronos); `updateGameRating()` atualiza média e contagem no cache depois de salvar uma review. |

**Stores reescritos (agora assíncronos, só chamam a API):**

| Store | Funções | Endpoints |
|---|---|---|
| `reviewStore.js` | `listReviews({gameId, userId, scope, limit, offset})`, `saveReview({gameId, rating, title, body})` | `GET /api/reviews`, `PUT /api/games/:id/review` |
| `likeStore.js` | `setLiked(reviewId, liked)` | `PUT`/`DELETE /api/reviews/:id/like` |
| `followStore.js` | `setFollowing(userId, following)`, `listFollowing`, `listFollowers` | `PUT`/`DELETE /api/users/:id/follow`, `GET .../following`, `.../followers` |
| `userStore.js` | `getUser(userId)`, `updateProfile({displayName, bio})` | `GET /api/users/:id`, `PATCH /api/me` |
| `activityStore.js` | `getFeed`, `getPopularGames`, `getSuggestedUsers` | `GET /api/reviews?scope=following`, `/api/me/popular-games`, `/api/me/suggested-users` |
| `communityStore.js` | `LIKE_PERIODS`, `getCommunityStats`, `getMostLikedReviews`, `getLatestReviews`, `getGamesInConversation`, `getTopReviewers` | `GET /api/community/*`, `GET /api/reviews` |

**Componentes e páginas:**

- `likeButton.js`: `createLikeButton({ review, viewerId, onChange })` usa `review.likeCount` e `review.likedByMe` vindos
  da API; visitante vê "Log in to like reviews"; não aparece como clicável na própria review.
- `followButton.js`: `createFollowButton({ target, viewerId, small, onChange })` usa `followedByMe`; visitante é mandado
  para o login.
- Cards de review usam `review.author` (em vez de procurar o usuário nos mocks); cards de jogo tratam
  `ratingAverage: null` como "No ratings yet".
- Todas as páginas (`mainPage`, `searchPage`, `gamePage`, `profilePage`, `accountPage`, `activityPage`, `communityPage`,
  `authPage`) passaram a carregar dados de forma assíncrona.
- `authPage.js`: login e cadastro enviam para a API de verdade, mostram as mensagens de erro do servidor e redirecionam
  (para `next=` ou para a home).
- `mainPage.html`: os números do topo (jogos, reviews, membros, curtidas) vêm de `GET /api/community/stats`
  (ids `hero-stat-games`, `hero-stat-reviews`, `hero-stat-members`, `hero-stat-likes`), não são mais fixos.
- HTML: removidos o link "Demo Profile" e os avisos de "saved in this browser".

**Removido:** `frontend/Mocks/` (5 arquivos) e `frontend/tests/` (5 smoke tests que testavam os stores antigos).
No `endpoint.ex`, `only:` passou a servir só `Pages Scripts Style assets`.

### 9.2 Preparação para o deploy no Render (`a80386f`)

| Arquivo | Mudança |
|---|---|
| `backend/lib/game_aval/release.ex` (novo) | Gerado por `mix phx.gen.release`. `migrate/0` roda as migrations pendentes; `seed/0` (adicionado) chama `GameAval.Seeds.run(demo: SEED_DEMO == "true")`; `rollback/2`. Garante `:ssl` iniciado. |
| `backend/rel/overlays/bin/server` (novo) | Script que o Render usa para ligar o site: `cd` para a pasta da release, roda `eval GameAval.Release.migrate`, depois `eval GameAval.Release.seed`, e então `PHX_SERVER=true exec ./game_aval start`. Migrations e seeds ficam aqui (e não no build) porque o build do Render não tem acesso garantido ao banco. As duas etapas podem rodar a cada início sem duplicar nada. |
| `backend/rel/overlays/bin/server.bat` | Mesma coisa para Windows (usado no teste local da release). `migrate` e `migrate.bat` vieram do gerador. |
| `backend/build.sh` (novo) | Build de produção: `mix deps.get --only prod`; apaga e recria `priv/frontend`; copia `../frontend/{Pages,Scripts,Style,assets}` para lá; `MIX_ENV=prod mix compile`; `MIX_ENV=prod mix release --overwrite`. Sem `mix assets.deploy` (não há esbuild/tailwind) e sem `mix ecto.migrate` (vai no `server`). O frontend é copiado **antes** de compilar para entrar na release. |
| `backend/lib/game_aval_web/endpoint.ex` | `@frontend_dir`: em `:prod` serve de `{:game_aval, "priv/frontend"}`; nos outros ambientes, da pasta `frontend/` do repositório. |
| `backend/config/runtime.exs` | `host = PHX_HOST \|\| RENDER_EXTERNAL_HOSTNAME \|\| "example.com"`. O Render preenche `RENDER_EXTERNAL_HOSTNAME` sozinho. |
| `backend/.gitignore` | Adicionado `/priv/frontend/` (cópia gerada pelo build). |
| `.gitattributes` (novo, na raiz) | `*.sh`, `rel/overlays/bin/server` e `rel/overlays/bin/migrate` sempre com fim de linha **LF**; `*.bat` com CRLF. Sem isso, o Git no Windows poderia gravar CRLF e o Linux do Render não executaria os scripts. |
| Permissão de execução | `git update-index --chmod=+x` em `build.sh`, `server` e `migrate` (modo `100755` no Git). |

**Teste local da release (antes do deploy):** `./build.sh` no Git Bash (≈30 s) → release em `_build/prod/rel/game_aval`
com o frontend dentro de `lib/game_aval-0.1.0/priv/frontend`. Banco separado `game_aval_prod_test`, `SECRET_KEY_BASE`
temporária, `PORT=4001`, `SEED_DEMO=true` → o `server.bat` rodou as 5 migrations, carregou 14 jogos e a demonstração,
e subiu o site; `smoke-api` 124/124 e página da Comunidade conferida no navegador. Depois o banco temporário foi apagado.
O `force_ssl` de `prod.exs` exclui `localhost`, por isso o teste em `http://localhost` funciona.

### 9.3 Dados de demonstração (`a80386f`)

- Lógica das seeds movida de `priv/repo/seeds.exs` para `lib/game_aval/seeds.ex` (`GameAval.Seeds`), para a produção
  (release, sem Mix) usar o mesmo código. O `seeds.exs` virou uma linha:
  `GameAval.Seeds.run(demo: Mix.env() == :dev or System.get_env("SEED_DEMO") == "true")`.
- Datas deslocadas para terminar "ontem" e variável `SEED_DEMO`: detalhes na seção 5.

### 9.4 Testes (`a80386f`)

Criado `api_test.exs` (20 testes), corrigidos `error_json_test.exs` e `conn_case.ex`, e endurecida a verificação de
semana/mês no `smoke-api.mjs`. Detalhes e resultados na seção 7.

### 9.5 Documentação (`fb568bc`, `40bf833`, `32368e1`)

- **README** reescrito: link do site no ar; tabela com os 5 usuários de demonstração e a senha; removido o aviso de usar
  Live Server; tecnologias com `pbkdf2_elixir` e Render; estrutura de pastas atualizada; seções novas "Como rodar no seu
  computador", "Testes" e "Deploy no Render" (configurações e variáveis, sem valores secretos).
- **Este arquivo**: reescrito com tudo o que está nesta seção.

## 10. O que falta / cuidados

- [ ] **Banco gratuito do Render expira** 30 dias após a criação (criado em 06/12/2026 → por volta de **05/01/2027**),
  com mais 14 dias de tolerância antes de ser apagado. Se a apresentação for depois disso: criar um banco novo
  (mesma região, Oregon), trocar a `DATABASE_URL` do Web Service e fazer um novo deploy (as migrations e os dados de
  demonstração entram sozinhos).
- [ ] **Deploy é manual:** o Web Service foi criado pela URL pública do repositório, então push na `main` **não** publica
  sozinho. Depois de cada mudança: Render → Web Service → **Manual Deploy → Deploy latest commit**.
- [ ] Opcional: ler `DB_PASSWORD` etc. de variáveis de ambiente no `dev.exs`, para ninguém precisar editar o arquivo.
- [ ] Opcional: limite de tentativas de login (não existe hoje).

## 11. Deploy no Render (como está configurado)

Projeto **GameAval.io**, ambiente Production, região **Oregon (US West)**.

**Banco:** PostgreSQL 18, plano Free, banco `gameaval`, usuário `gameaval_user`.

**Web Service:** nome `gameaval.io` → <https://gameaval-io.onrender.com>.

| Configuração | Valor |
|---|---|
| Source | `https://github.com/pedrot00/game-ratings-platform` (Public Git Repository) |
| Branch | `main` |
| Language | Elixir |
| Region | Oregon (US West), a mesma do banco |
| Root Directory | `backend` |
| Build Command | `./build.sh` |
| Start Command | `_build/prod/rel/game_aval/bin/server` |
| Instance Type | Free |

**Variáveis de ambiente** (os valores secretos ficam **só no painel do Render**, nunca no repositório):

| Variável | Valor |
|---|---|
| `DATABASE_URL` | *Internal Database URL* do banco (começa com `postgresql://gameaval_user:...@dpg-...-a/gameaval`) |
| `SECRET_KEY_BASE` | gerada com `mix phx.gen.secret` |
| `ELIXIR_VERSION` | `1.18.4` |
| `ERLANG_VERSION` | `28.0.2` |
| `SEED_DEMO` | `true` |

O Render também define sozinho `MIX_ENV=prod`, `PORT` e `RENDER_EXTERNAL_HOSTNAME`.

**Primeiro deploy (06/12/2026):** commit `a80386f`, build em 2 min 7 s, status "Deploy succeeded". Depois o Web Service
foi trocado para a branch `main`.

**O que acontece em cada deploy:** o Render roda `build.sh` (dependências, cópia do frontend, compilação, release) e
depois o Start Command (`server`), que roda as migrations pendentes, o seed (catálogo sempre; demonstração só se o banco
não tiver usuários) e liga o site. Usuários, reviews e curtidas criados no site **não se perdem** num deploy novo.

**Plano grátis:** depois de ~15 minutos sem visitas o site "dorme"; o primeiro acesso seguinte leva cerca de 50 segundos.

**Se o build falhar:** ver o log no painel. O ponto mais provável é a versão do Elixir/Erlang (localmente usamos Elixir
1.20 / OTP 29; no Render, 1.18.4 / 28.0.2, compatível com o `elixir: "~> 1.17"` do `mix.exs`).

## 12. Convenções para quem for alterar o código

1. **Contrato primeiro:** mudou algo na API? Altere `docs/api.md`, depois backend e frontend.
2. JSON em **camelCase**; banco e Elixir em `snake_case`.
3. **Nunca** versionar credenciais reais, `.env`, `cookies.txt`, `_build/`, `deps/` ou `priv/frontend/`.
4. Migrations já aplicadas não se editam: crie uma nova.
5. Mudou uma regra de validação? Ajuste a seção 4 do `api.md`, o `backend/scripts/smoke-api.mjs` e o `api_test.exs`.
6. Antes de enviar para a `main`: `mix test` e, com `mix ecto.reset` + servidor ligado, `node scripts/smoke-api.mjs`.
7. Scripts que rodam no Render (`*.sh`, `rel/overlays/bin/*`) precisam de fim de linha LF (garantido pelo `.gitattributes`).
