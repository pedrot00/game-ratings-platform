# GameAval.io — Contrato da API (v1)

Este documento descreve **o que o frontend espera consumir**. Ele foi derivado dos stores e das páginas em `frontend/Scripts` e dos dados em `frontend/Mocks`. Se algo precisar mudar, muda-se **aqui primeiro**, depois no backend e no frontend.

**Princípios**

- Poucos endpoints. Onde um filtro resolve, usamos um filtro (por exemplo, `GET /api/reviews` serve jogo, perfil, comunidade e feed).
- O backend já devolve o que o frontend precisaria calcular ou juntar (`author`, `likeCount`, `likedByMe`, médias).
- Toda mensagem de erro em `error.message` já está pronta para ser exibida na tela (o modal de review exibe `cause.message` direto).

---

## 1. Convenções

| Item | Regra |
|---|---|
| Base | `/api`. Frontend e API ficam na **mesma origem** (o Phoenix serve `frontend/`). Não há CORS. |
| Formato | JSON em UTF-8. Todo corpo de sucesso é um **objeto** (`{ "user": ... }`, `{ "games": [...] }`), nunca um array solto. |
| Chaves | `camelCase` no JSON (o banco usa `snake_case`; o serializador converte). |
| IDs | Sempre **strings**. Jogos usam slug (`"rdr2"`). Usuários e reviews usam UUID. |
| Datas | `createdAt`/`updatedAt`: ISO 8601 UTC com segundos, ex. `"2026-09-18T13:45:00Z"`. `joinedAt` e `releaseDate`: apenas data, `"YYYY-MM-DD"` (o frontend faz `new Date(joinedAt + "T00:00:00Z")`). |
| Médias | Arredondadas a **1 casa decimal** no servidor (o frontend exibe com `toFixed(1)`, e o filtro "4.5+" precisa bater com o que aparece). |
| Texto | `title`, `body`, `displayName` e `bio` são aparados (`trim`) no servidor. |

### Autenticação (sessão por cookie)

- Login cria um cookie de sessão assinado e criptografado, `HttpOnly`, `SameSite=Lax`, `Secure` em produção, validade de 7 dias. Ele guarda **apenas o `user_id`**.
- Login renova a sessão (evita *session fixation*). Logout a destrói.
- O frontend usa `fetch` de mesma origem (o cookie vai automaticamente).
- **Proteção contra CSRF:** toda requisição `POST`, `PUT`, `PATCH` ou `DELETE` deve enviar o header `X-Requested-With: fetch`. Quando houver corpo, `Content-Type: application/json`. Sem o header, a resposta é `403 forbidden`.
- Coluna **Auth** nas tabelas abaixo: `público` funciona sem login; `login` exige sessão (senão `401`).

### Erros

Formato único:

```json
{
  "error": {
    "code": "validation_failed",
    "message": "Title must be 3–90 characters.",
    "fields": { "title": "Title must be 3–90 characters." }
  }
}
```

`fields` só existe em erros de validação. `message` é sempre a primeira mensagem do erro.

| HTTP | `code` | Quando |
|---|---|---|
| 400 | `bad_request` | JSON inválido ou parâmetro inválido. |
| 401 | `unauthenticated` | Rota com `login` sem sessão. Mensagem: `"You need to log in."` |
| 401 | `invalid_credentials` | Login com e-mail ou senha errados. Mensagem: `"Invalid email or password."` (não diz qual dos dois). |
| 403 | `forbidden` | Faltou o header `X-Requested-With`. |
| 404 | `not_found` | Jogo, review ou usuário inexistente. |
| 422 | `validation_failed` | Dados inválidos ou regra de negócio violada (inclui unicidade e "curtir a própria review"). |

### Paginação

Listas que podem crescer aceitam `limit` e `offset` (padrão `limit=50`, máximo `100`, `offset=0`, `offset` até 1.000.000.000) e devolvem `total`. Valores inválidos ou fora desses limites respondem `400`. O frontend usa `total` para exibir "Load more (N left)".

---

## 2. Formatos (recursos)

### PublicUser

```json
{ "id": "3b9e…", "username": "aria_plays", "displayName": "Aria", "bio": "Stories and discoveries.", "joinedAt": "2025-11-08" }
```

`avatarUrl` existe nos mocks, mas nenhuma tela usa. Fica **fora** da API (o avatar é a inicial do nome).

### Person

`PublicUser` + o estado do botão Follow para quem está olhando.

```json
{ "id": "3b9e…", "username": "aria_plays", "displayName": "Aria", "bio": "…", "joinedAt": "2025-11-08", "followedByMe": true }
```

`followedByMe` é `false` para visitante anônimo.

### Me

`PublicUser` + `email`. Só aparece em `/api/auth/*` e `/api/me`. **E-mail e senha nunca aparecem em outros usuários.**

### Game

```json
{
  "id": "rdr2",
  "title": "Red Dead Redemption II",
  "description": "Winner of over 175 Game of the Year Awards…",
  "developer": "Rockstar Games",
  "publisher": "Rockstar Games",
  "releaseDate": "2018-10-26",
  "genres": ["Action", "Adventure"],
  "platforms": ["PC", "PlayStation", "Xbox"],
  "themes": ["Open World"],
  "ratingAverage": 4.7,
  "ratingCount": 3,
  "images": {
    "coverUrl": "../assets/images/red-dead-redemption-2.jpg",
    "backgroundUrl": "../assets/images/red-dead-redemption-2.jpg"
  }
}
```

- `ratingAverage` e `ratingCount` são **calculados** a partir das reviews. Sem reviews: `ratingAverage: null`, `ratingCount: 0`.
- `releaseDate` pode ser `null`. `themes` pode ser `[]`.
- `images`: o banco guarda só o nome do arquivo (`red-dead-redemption-2.jpg`). O serializador monta `../assets/images/<arquivo>`, o mesmo caminho dos mocks (relativo a `frontend/Pages/`). `coverUrl` e `backgroundUrl` são iguais nos 14 jogos.
- `price` fica **fora** da API. Só 3 dos 14 jogos têm preço, o botão "Buy Now" está desabilitado e `gamePage.js` já ignora o campo quando ausente (`if (game.price)`).

### Review

```json
{
  "id": "0f3a8c52-7d1e-4b6a-9c21-5e8d4a7b1f30",
  "gameId": "rdr2",
  "userId": "3b9e…",
  "rating": 5,
  "title": "A world that stays with you",
  "body": "The slow moments are what made this adventure memorable…",
  "createdAt": "2026-09-18T13:45:00Z",
  "updatedAt": "2026-09-18T13:45:00Z",
  "author": { "id": "3b9e…", "username": "aria_plays", "displayName": "Aria" },
  "likeCount": 4,
  "likedByMe": false
}
```

- `author` evita o frontend ter de buscar o usuário de cada review.
- `likeCount` é o total de curtidas. `likedByMe` é `false` para visitante anônimo.
- O frontend mostra "Edited review" quando `updatedAt !== createdAt`. Por isso, **na criação, os dois valores têm de ser idênticos** (use `timestamps(type: :utc_datetime)`).

---

## 3. Endpoints

### Resumo

| # | Método e rota | Auth | Usado por |
|---|---|---|---|
| 1 | `POST /api/auth/register` | público | `authPage` |
| 2 | `POST /api/auth/login` | público | `authPage` |
| 3 | `POST /api/auth/logout` | público | cabeçalho |
| 4 | `GET /api/me` | público | todas as páginas (quem sou eu) |
| 5 | `PATCH /api/me` | login | `accountPage` |
| 6 | `GET /api/games` | público | home, busca, perfil, cards |
| 7 | `GET /api/games/:id` | público | `gamePage` |
| 8 | `GET /api/reviews` | público\* | jogo, perfil, feed, home, comunidade |
| 9 | `PUT /api/games/:id/review` | login | `gamePage`, `profilePage` |
| 10 | `DELETE /api/games/:id/review` | login | `gamePage`, `profilePage` (modal de review) |
| 11 | `PUT /api/reviews/:id/like` | login | botão de curtir |
| 12 | `DELETE /api/reviews/:id/like` | login | botão de curtir |
| 13 | `GET /api/users/:id` | público | `profilePage` |
| 14 | `GET /api/users/:id/following` | público | `profileFollow` |
| 15 | `GET /api/users/:id/followers` | público | `profileFollow` |
| 16 | `PUT /api/users/:id/follow` | login | botão Follow |
| 17 | `DELETE /api/users/:id/follow` | login | botão Follow |
| 18 | `GET /api/me/suggested-users` | login | `activityPage` |
| 19 | `GET /api/me/popular-games` | login | `activityPage` |
| 20 | `GET /api/community/stats` | público | `communityPage` |
| 21 | `GET /api/community/most-liked` | público | `communityPage` |
| 22 | `GET /api/community/top-games` | público | `communityPage` |
| 23 | `GET /api/community/top-reviewers` | público | `communityPage` |

\* `scope=following` exige login.

---

### 3.1 Autenticação e conta

#### `POST /api/auth/register` → `201`

```json
{ "displayName": "Demo Player", "username": "demo_player", "email": "demo@example.com", "password": "senha12345" }
```

Cria a conta **e já inicia a sessão**. Resposta: `{ "user": Me }`. Erros `422` com `fields` (`displayName`, `username`, `email`, `password`). O `confirmPassword` do formulário é validado só no frontend e não é enviado.

#### `POST /api/auth/login` → `200`

```json
{ "email": "demo@example.com", "password": "senha12345" }
```

Resposta: `{ "user": Me }`. Erro: `401 invalid_credentials`.

#### `POST /api/auth/logout` → `204`

Sem corpo. Idempotente (também devolve `204` sem sessão).

#### `GET /api/me` → `200`

`{ "user": Me }`. **Sem sessão devolve `401 unauthenticated`.** O frontend usa isso para saber se há usuário logado (substitui `DEMO_USER_ID`).

#### `PATCH /api/me` → `200`

```json
{ "displayName": "Demo Player", "bio": "Exploring one game at a time." }
```

Só `displayName` e `bio` podem ser alterados (`username`, `email` e `joinedAt` são somente leitura na tela de conta). Resposta: `{ "user": Me }`.

---

### 3.2 Jogos

#### `GET /api/games` → `200`

`{ "games": [Game, …] }` com o catálogo completo (14 jogos), sem paginação e sem filtros. O frontend carrega **uma vez** por página e mantém em memória: a busca (`searchPage.js`) continua filtrando e ordenando no cliente, e `getGameById` continua síncrono depois do carregamento.

#### `GET /api/games/:id` → `200`

`{ "game": Game }`. `404 not_found` se o slug não existir.

---

### 3.3 Reviews

#### `GET /api/reviews` → `200`

Filtros (todos opcionais e combináveis):

| Parâmetro | Valores | Efeito |
|---|---|---|
| `gameId` | slug | Só reviews desse jogo (página do jogo). |
| `userId` | UUID | Só reviews desse usuário (perfil). |
| `scope` | `all` (padrão) \| `following` | `following`: só reviews de quem o usuário logado segue, **nunca as próprias** (feed, home, aba "People you follow"). Exige login. |
| `limit`, `offset` | inteiros | Paginação. |

Ordem: `createdAt` decrescente, empate por `id`.

```json
{ "reviews": [Review, …], "total": 20, "limit": 50, "offset": 0 }
```

Usos no frontend:

| Tela | Chamada |
|---|---|
| Página do jogo | `?gameId=rdr2` |
| Perfil | `?userId=<id>` (as estatísticas "Reviews / Games reviewed / Average" e a ordenação "highest"/"game" continuam calculadas no cliente) |
| Feed (`activityPage`) | `?scope=following&limit=12&offset=0` |
| Prévia na home | `?scope=following&limit=6` |
| Comunidade, "Latest" | `?scope=all&limit=6` ou `?scope=following&limit=6` |

O "feed de atividades" é só a lista de reviews de quem se segue, por isso não há endpoint `/feed` separado.

#### `PUT /api/games/:id/review` → `200`

Cria **ou** edita a review do usuário logado para esse jogo (no máximo uma por usuário e jogo). O autor vem da sessão, nunca do corpo.

```json
{ "rating": 5, "title": "An unforgettable journey", "body": "I came for the open world and stayed for the characters…" }
```

```json
{
  "review": { "…": "Review" },
  "game": { "id": "rdr2", "ratingAverage": 4.7, "ratingCount": 3 }
}
```

`game` traz a nova média para a tela atualizar o cabeçalho. Ao editar, `createdAt` permanece e `updatedAt` muda.

#### `DELETE /api/games/:id/review` → `200`

Apaga a review do usuário logado para esse jogo (só a própria: o autor vem da sessão). As curtidas dessa review são apagadas junto. Sem corpo.

```json
{ "game": { "id": "rdr2", "ratingAverage": 4.5, "ratingCount": 2 } }
```

`404` com `"Game not found."` se o jogo não existe e com `"Review not found."` se o usuário não tem review nesse jogo.

---

### 3.4 Curtidas

Uma curtida por par (review, usuário). Quem decide entre `PUT` e `DELETE` é o frontend, a partir de `likedByMe`. Ambos são idempotentes.

#### `PUT /api/reviews/:id/like` → `200`

```json
{ "liked": true, "likeCount": 5 }
```

`422` com `"You can't like your own review."` se o autor for o usuário logado.

#### `DELETE /api/reviews/:id/like` → `200`

```json
{ "liked": false, "likeCount": 4 }
```

---

### 3.5 Usuários e seguidores

#### `GET /api/users/:id` → `200`

```json
{
  "user": {
    "id": "3b9e…", "username": "aria_plays", "displayName": "Aria", "bio": "…", "joinedAt": "2025-11-08",
    "followerCount": 3, "followingCount": 2, "followedByMe": false
  }
}
```

`404 not_found` se não existir (a página exibe "Profile not found").

#### `GET /api/users/:id/following` e `GET /api/users/:id/followers` → `200`

```json
{ "users": [Person, …], "total": 2 }
```

Ordenados pelo vínculo mais recente. Cada `Person` traz `followedByMe`, usado no botão de cada linha.

#### `PUT /api/users/:id/follow` → `200`

```json
{ "following": true, "followerCount": 4 }
```

`422` com `"You can't follow yourself."` se `:id` for o usuário logado.

#### `DELETE /api/users/:id/follow` → `200`

```json
{ "following": false, "followerCount": 3 }
```

#### `GET /api/me/suggested-users?limit=4` → `200`

Jogadores sugeridos na tela de atividade: **não** é o usuário logado, **não** é seguido por ele. Ordem: mais reviews primeiro, depois `displayName` A–Z.

```json
{ "users": [ { "…": "Person", "reviewCount": 5 } ] }
```

#### `GET /api/me/popular-games?limit=4` → `200`

"Popular with your circle": jogos mais avaliados por quem o usuário segue.

```json
{ "items": [ { "gameId": "rdr2", "players": 2, "average": 4.5 } ] }
```

`players` = quantidade de pessoas seguidas que avaliaram o jogo. `average` = média das notas dessas reviews. Ordem: `players` decrescente, `average` decrescente, `gameId` crescente.

---

### 3.6 Comunidade

#### `GET /api/community/stats` → `200`

```json
{ "members": 5, "reviews": 20, "likes": 46, "averageRating": 4.6 }
```

`averageRating` é `null` quando não há reviews.

#### `GET /api/community/most-liked?period=week&limit=6` → `200`

`period`: `week` (últimos 7 dias), `month` (últimos 30 dias) ou `all` (padrão; valor desconhecido também vale como `all`). A curtida conta pela data em que foi dada.

```json
{ "items": [ { "review": Review, "likes": 3 } ] }
```

`likes` = curtidas **dentro do período** (usadas no ranking e em "3 likes this week"); `review.likeCount` = total. Só entram reviews com pelo menos 1 curtida no período. Desempate: curtida mais recente, depois review mais nova, depois `id`.

#### `GET /api/community/top-games?limit=5` → `200`

"Games in conversation".

```json
{ "items": [ { "gameId": "rdr2", "reviews": 3, "likes": 9, "average": 4.7 } ] }
```

Ordem: mais reviews, mais curtidas recebidas, maior média, `gameId`.

#### `GET /api/community/top-reviewers?limit=5` → `200`

```json
{ "items": [ { "user": Person, "reviews": 3, "likes": 9 } ] }
```

Ordem: mais curtidas recebidas nas próprias reviews, mais reviews, `id`.

---

## 4. Regras de validação e mensagens

As mensagens em inglês reaproveitam as que o frontend já usa.

| Campo | Regra | Mensagem |
|---|---|---|
| `rating` | inteiro de 1 a 5 | `Choose a rating from 1 to 5.` |
| `title` | 3–90 caracteres | `Title must be 3–90 characters.` |
| `body` | 20–2500 caracteres | `Review must be 20–2500 characters.` |
| `displayName` | 2–60 caracteres | `Display name must be 2–60 characters.` |
| `bio` | até 300 caracteres (pode ser vazia) | `Biography cannot exceed 300 characters.` |
| `username` | `^[A-Za-z0-9_]{3,20}$` | `Username must be 3–20 letters, numbers or underscores.` |
| `username` | único (sem diferenciar maiúsculas) | `Username is already taken.` |
| `email` | formato válido, normalizado em minúsculas | `Enter a valid email address.` |
| `email` | único | `Email is already registered.` |
| `password` | mínimo 8, máximo 72 caracteres | `Password must be at least 8 characters.` |
| jogo / review / usuário inexistente | `404` | `Game not found.` / `Review not found.` / `User not found.` |
| curtir a própria review | `422` | `You can't like your own review.` |
| seguir a si mesmo | `422` | `You can't follow yourself.` |

---

## 5. Modelo de dados implicado

Cinco tabelas (o status "played/playing/planned" do game log **não** existe mais).

| Tabela | Colunas principais | Restrições |
|---|---|---|
| `users` | `id` uuid, `email`, `username`, `display_name`, `bio` (padrão `""`), `password_hash`, timestamps | `email` único em minúsculas; `username` único em minúsculas. `joinedAt` = data (UTC) de `inserted_at`. |
| `games` | `id` string (slug), `title`, `description`, `developer`, `publisher`, `release_date` (nulo), `genres`, `platforms`, `themes` (`{:array, :string}`), `image` (nome do arquivo) | Somente leitura, carregada por seed. |
| `reviews` | `id` uuid, `user_id`, `game_id`, `rating` (1–5), `title`, `body`, timestamps (`:utc_datetime`) | **Único** `(user_id, game_id)`; `check rating between 1 and 5`. |
| `likes` | `review_id`, `user_id`, `inserted_at` | PK `(review_id, user_id)`; apagar a review apaga as curtidas. "Não curtir a própria" é regra do contexto. |
| `follows` | `follower_id`, `followee_id`, `inserted_at` | PK `(follower_id, followee_id)`; `check follower_id <> followee_id`. |

Descurtir e deixar de seguir **apagam a linha** (os mocks usam `liked: false` e `following: false`, que não são necessários no banco).

Tudo o que é derivado (médias, contagens, rankings, "popular", sugestões) é consulta SQL, sem tabela própria.

## 6. Seeds

- `games`: os 14 jogos de `frontend/Mocks/games.js`. O `image` é o nome do arquivo de `coverUrl` (ex. `elden-ring.jpg`). `ratingAverage`, `ratingCount` e `price` dos mocks são **descartados** (os dois primeiros passam a ser calculados).
- Dados de demonstração, **só em desenvolvimento**: 5 usuários, 20 reviews, 46 curtidas e as relações de seguir de `Mocks/users.js`, `reviews.js`, `likes.js` e `follows.js`, todos com a senha de desenvolvimento `senha12345`. Os IDs de texto dos mocks (`u-aria`, `rv-001`) viram UUIDs gerados; nada no frontend depende deles depois que `DEMO_USER_ID` sair. `Mocks/gameLog.js` já foi removido.

## 7. O que o frontend precisará adaptar na integração

Sem pressa agora, para fazer de uma vez junto com a troca dos mocks:

1. Trocar `Mocks/*` e `localStorage` por `fetch`, com um `api.js` que envia o header `X-Requested-With: fetch` nas escritas e converte `error.message` em `Error`.
2. Carregar `GET /api/games` uma vez por página (cache em memória), para manter `getGameById` síncrono.
3. Substituir `DEMO_USER_ID` pelo usuário de `GET /api/me` (`401` = visitante).
4. Usar `review.author`, `review.likeCount` e `review.likedByMe` em vez de `getPublicUser(review.userId)`, `getLikeCount` e `hasLiked`.
5. Tratar `ratingAverage: null` em `gameCards.js`, `gamePage.js` e `searchPage.js` ("No ratings yet"; o filtro de nota mínima exclui jogos sem nota; na ordenação, jogos sem nota vão para o fim).
6. Remover toda a lógica e mensagens de `persisted` ("saved in this browser").
7. Fazer `authPage.js` enviar os formulários de verdade, redirecionar após login e adicionar logout; alternar o link "Log In" do cabeçalho conforme a sessão.
8. O modal de review (`reviewModal.js`) já aceita `onSave` assíncrono e exibe `error.message`, então não precisa mudar.

## 8. Decisão assumida

A autenticação usa **cookie de sessão** (seção 1). Se a disciplina exigir token explícito, só mudam a seção de autenticação e o `api.js` (header `Authorization: Bearer` com `Phoenix.Token`); o restante do contrato permanece igual.
