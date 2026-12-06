# 🎮 GameAval.io

> **Descubra, avalie e organize sua aventura gamer.**

O GameAval.io é uma plataforma web voltada para o universo dos jogos eletrônicos, inspirada em redes sociais de avaliação como o Letterboxd. O objetivo é centralizar informações, avaliações e opiniões de jogadores sobre títulos de todas as plataformas, permitindo que os usuários descubram novos jogos, registrem suas experiências e compartilhem opiniões com uma comunidade apaixonada.

## 🌐 Site no ar

**https://gameaval-io.onrender.com**

Hospedado no plano gratuito do Render: depois de uns 15 minutos sem visitas o site "dorme", e o primeiro acesso pode levar cerca de 50 segundos.

### Usuários de demonstração

Todos com a senha **`senha12345`**:

| Nome | E-mail |
|------|--------|
| Demo Player | `demo@example.com` |
| Aria | `aria_plays@example.com` |
| Jon | `jonquest@example.com` |
| Leo | `leo_checks@example.com` |
| Maya | `mayacodes@example.com` |

Também é possível criar uma conta nova pela tela de cadastro.

---

## 🎯 Objetivo

Desenvolver uma plataforma voltada para jogos eletrônicos, inspirada no conceito de **redes sociais de avaliação** (como o Letterboxd), que permita:

- Descobrir novos jogos.
- Avaliar títulos já jogados.
- Organizar listas pessoais.
- Compartilhar experiências com outros jogadores.

---

## 👥 Público-Alvo

Pessoas que possuem **interesse em jogos eletrônicos** e que buscam:

- Descobrir novos títulos.
- Avaliar os jogos que já jogaram.
- Compartilhar suas experiências com outros jogadores.

---

## ⚙️ Funcionalidades

1. **Cadastro e Login de Usuários** — Criação de conta e autenticação por sessão.
2. **Perfil do Usuário** — Página com informações básicas e as avaliações do jogador.
3. **Pesquisa de Jogos** — Busca por nome e filtragem por gênero, plataforma, data de lançamento e avaliação.
4. **Página de Detalhes do Jogo** — Nome, descrição, gênero, desenvolvedora, publicadora, data de lançamento e plataformas.
5. **Avaliação de Jogos** — Atribuição de notas e média da comunidade, calculada a partir das avaliações.
6. **Publicação de Avaliações e Opiniões** — Avaliações escritas por usuários (uma por usuário e jogo, editável e removível pelo autor).
7. **Sistema de Seguir Usuários** — Acompanhar as avaliações de outros jogadores.
8. **Feed de Atividades** — Avaliações recentes de quem o usuário segue.
9. **Interação entre Usuários** — Curtidas em avaliações.
10. **Comunidade** — Avaliações mais curtidas, jogos mais comentados e melhores avaliadores.

> **Fora do escopo:** painel administrativo, CRUD de jogos (o catálogo é fixo e carregado por seed), comentários em avaliações, registro de status de jogos, confirmação de e-mail e recuperação de senha.

---

## 🖥️ Telas do Sistema

| # | Tela | Descrição |
|---|------|-----------|
| 1 | **Login e Cadastro** (`authPage`) | Criar conta e/ou fazer login. |
| 2 | **Página Inicial** (`mainPage`) | Jogos em destaque e números da plataforma. |
| 3 | **Busca de Jogos** (`searchPage`) | Pesquisa com filtros por gênero, plataforma, data e avaliação. |
| 4 | **Detalhes do Jogo** (`gamePage`) | Informações completas, média de avaliações e opiniões; avaliação feita por modal. |
| 5 | **Perfil do Usuário** (`profilePage`) | Descrição, avaliações, seguidores e quem o jogador segue. |
| 6 | **Configurações da Conta** (`accountPage`) | Edição do perfil público. |
| 7 | **Atividade** (`activityPage`) | Feed de quem o usuário segue e sugestões de jogadores. |
| 8 | **Comunidade** (`communityPage`) | Avaliações mais curtidas e mais recentes, jogos em alta e melhores avaliadores. |

---

## 🛠️ Tecnologias Utilizadas

| Camada | Tecnologia |
|--------|------------|
| **Frontend** | HTML5, CSS3, JavaScript (Vanilla, módulos ES) |
| **Backend** | Elixir |
| **Framework** | Phoenix (API JSON) |
| **Banco de Dados** | PostgreSQL (via Ecto) |
| **Senhas** | pbkdf2_elixir (hash das senhas) |
| **Hospedagem** | Render (Web Service + PostgreSQL) |

---

## 🏗️ Arquitetura do Projeto

O backend é uma API JSON em **Phoenix**, organizada em camadas: *controllers* recebem a requisição, *contexts* concentram as regras de negócio e *schemas/Repo* (Ecto) cuidam da persistência. O Phoenix também serve o frontend estático, então frontend e API ficam na mesma origem (o login usa cookie de sessão). O contrato entre as duas partes está em [`docs/api.md`](docs/api.md).

```text
GameAval.io/
│
├── backend/                          # Aplicação Phoenix
│   ├── lib/game_aval/                # Contexts: Accounts, Catalog, Reviews, Social; seeds e release
│   ├── lib/game_aval_web/            # Router, plugs (autenticação, CSRF) e controllers
│   ├── priv/repo/                    # Migrations e seeds (catálogo e dados de demonstração)
│   ├── test/                         # Testes automáticos da API (ExUnit)
│   ├── scripts/smoke-api.mjs         # Teste completo da API contra um servidor rodando
│   ├── rel/overlays/bin/server       # Inicia o site em produção (migrations + seeds + servidor)
│   └── build.sh                      # Build de produção usado pelo Render
│
├── docs/
│   ├── api.md                        # Contrato da API (endpoints e formato exato do JSON)
│   └── contexto-projeto.md           # Contexto e decisões do projeto
│
├── frontend/                         # Interface do usuário (servida pelo Phoenix)
│   ├── Pages/                        # authPage, mainPage, searchPage, gamePage,
│   │                                 # profilePage, accountPage, activityPage, communityPage
│   ├── Scripts/                      # JavaScript de cada página; api.js fala com o backend
│   ├── Style/                        # style.css, activity.css, community.css
│   └── assets/images/                # Capas dos jogos (estáticas)
│
└── README.md
```

---

## 💻 Como rodar no seu computador

### Pré-requisitos

- **Elixir** 1.17 ou mais novo (com Erlang/OTP)
- **PostgreSQL** rodando localmente, com usuário `postgres` e senha `postgres` (configurado em `backend/config/dev.exs`)
- **Node.js** 18+ (só para o teste `smoke-api.mjs`)

### Passo a passo

```bash
cd backend
mix setup          # baixa as dependências, cria o banco, as tabelas e carrega os dados
mix phx.server     # liga o site
```

Abra **http://localhost:4000**. O frontend e a API rodam juntos no mesmo servidor; não é preciso Live Server.

Para apagar o banco e recarregar os dados de demonstração do zero:

```bash
mix ecto.reset
```

> Os dados de demonstração têm as datas ajustadas para terminar "ontem", assim os filtros "esta semana" e "este mês" da Comunidade sempre têm conteúdo.

---

## 🧪 Testes

```bash
cd backend
mix test                         # testes automáticos da API (ExUnit)
```

Teste completo da API contra o servidor rodando (precisa de `mix ecto.reset` antes, com o `mix phx.server` ligado em outro terminal):

```bash
node scripts/smoke-api.mjs
```

---

## 🚀 Deploy no Render

O site é publicado como **Web Service** no Render, ligado a um banco **PostgreSQL** do próprio Render (mesma região).

| Configuração | Valor |
|--------------|-------|
| Language | Elixir |
| Branch | `main` |
| Root Directory | `backend` |
| Build Command | `./build.sh` |
| Start Command | `_build/prod/rel/game_aval/bin/server` |

**Variáveis de ambiente:**

| Variável | Valor |
|----------|-------|
| `DATABASE_URL` | *Internal Database URL* do banco no Render |
| `SECRET_KEY_BASE` | gerada com `mix phx.gen.secret` |
| `ELIXIR_VERSION` | `1.18.4` |
| `ERLANG_VERSION` | `28.0.2` |
| `SEED_DEMO` | `true` para carregar os usuários de demonstração |

Ao ligar, o site cria/atualiza as tabelas e carrega os jogos sozinho. Para publicar uma versão nova: **Manual Deploy → Deploy latest commit** no painel do Render.

> O banco gratuito do Render expira 30 dias após a criação.

---

## 👨‍💻 Equipe

| Nome | Matrícula |
|------|-----------|
| Paulo Claudio Jácome | 115849 |
| Pedro Santos Teixeira | 116224 |
| Carlos Eduardo Pereira Oliveira | 116233 |
| Nathan da Silva Lopes | 89384 |

---

## 📄 Licença

Este projeto é desenvolvido para fins acadêmicos. Todos os direitos reservados aos autores.
