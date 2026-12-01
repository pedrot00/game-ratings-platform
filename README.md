# 🎮 GameAval.io

> **Descubra, avalie e organize sua aventura gamer.**

O GameAval.io é uma plataforma web voltada para o universo dos jogos eletrônicos, inspirada em redes sociais de avaliação como o Letterboxd. O objetivo é centralizar informações, avaliações e opiniões de jogadores sobre títulos de todas as plataformas, permitindo que os usuários descubram novos jogos, registrem suas experiências e compartilhem opiniões com uma comunidade apaixonada.

## ⚠️ Importante — Execução do Projeto

O frontend deve ser executado por um servidor HTTP local, como o **Live Server** (extensão do VS Code), devido ao uso de módulos JavaScript (`import` e `export`).

**Para executar:** abra `frontend/Pages/mainPage.html` no VS Code, clique com o botão direito e selecione **Open with Live Server**.

> ⚠️ Não abra os arquivos HTML diretamente (`file://`), pois isso pode impedir o carregamento dos módulos JavaScript.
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
6. **Publicação de Avaliações e Opiniões** — Avaliações escritas por usuários (uma por usuário e jogo, editável).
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
| 2 | **Página Inicial** (`mainPage`) | Jogos em destaque e prévia das avaliações de quem o usuário segue. |
| 3 | **Busca de Jogos** (`searchPage`) | Pesquisa com filtros por gênero, plataforma, data e avaliação. |
| 4 | **Detalhes do Jogo** (`gamePage`) | Informações completas, média de avaliações e opiniões; avaliação feita por modal. |
| 5 | **Perfil do Usuário** (`profilePage`) | Descrição e avaliações do jogador. |
| 6 | **Configurações da Conta** (`accountPage`) | Edição do perfil público. |
| 7 | **Atividade** (`activityPage`) | Feed de quem o usuário segue e sugestões de jogadores. |
| 8 | **Comunidade** (`communityPage`) | Avaliações mais curtidas e mais recentes, jogos em alta e melhores avaliadores. |

---

## 🛠️ Tecnologias Utilizadas

| Camada | Tecnologia |
|--------|------------|
| **Frontend** | HTML5, CSS3, JavaScript (Vanilla) |
| **Backend** | Elixir |
| **Framework** | Phoenix |
| **Banco de Dados** | PostgreSQL (via Ecto) |

---

## 🏗️ Arquitetura do Projeto

O backend é uma API JSON em **Phoenix**, organizada em camadas: *controllers* recebem a requisição, *contexts* concentram as regras de negócio e *schemas/Repo* (Ecto) cuidam da persistência. O Phoenix também serve o frontend estático, então frontend e API ficam na mesma origem. O contrato entre as duas partes está em [`docs/api.md`](docs/api.md).

```text
GameAval.io/
│
├── backend/                          # Aplicação Phoenix (a ser criada)
│   ├── lib/game_aval/                # Contexts: Accounts, Catalog, Reviews, Social
│   ├── lib/game_aval_web/            # Router, plugs (autenticação) e controllers
│   └── priv/repo/                    # Migrations e seeds (catálogo de jogos)
│
├── docs/
│   └── api.md                        # Contrato da API (endpoints e formato exato do JSON)
│
├── frontend/                         # Interface do usuário
│   ├── Pages/                        # authPage, mainPage, searchPage, gamePage,
│   │                                 # profilePage, accountPage, activityPage, communityPage
│   ├── Scripts/                      # JavaScript de cada página e stores de dados
│   ├── Style/                        # style.css, activity.css, community.css
│   ├── Mocks/                        # Dados fictícios (serão substituídos pela API)
│   ├── assets/images/                # Capas dos jogos (estáticas)
│   └── tests/                        # Testes de fumaça do frontend
│
└── README.md
```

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
