defmodule GameAvalWeb.Router do
  use GameAvalWeb, :router

  # Toda rota /api: exige o header anti-CSRF nas escritas,
  # carrega a sessão e coloca o usuário logado (ou nil) em conn.assigns.current_user.
  pipeline :api do
    plug GameAvalWeb.Plugs.RequireFetchHeader
    plug :accepts, ["json"]
    plug :fetch_session
    plug GameAvalWeb.Plugs.FetchCurrentUser
  end

  # Rotas que exigem login (senão 401 unauthenticated).
  pipeline :require_user do
    plug GameAvalWeb.Plugs.RequireUser
  end

  scope "/", GameAvalWeb do
    get "/", PageController, :home
  end

  # ---- Rotas públicas ----
  scope "/api", GameAvalWeb do
    pipe_through :api

    post "/auth/register", AuthController, :register
    post "/auth/login", AuthController, :login
    post "/auth/logout", AuthController, :logout

    get "/games", GameController, :index
    get "/games/:id", GameController, :show

    # scope=following exige login: o controller devolve 401 nesse caso.
    get "/reviews", ReviewController, :index

    get "/users/:id", UserController, :show
    get "/users/:id/following", UserController, :following
    get "/users/:id/followers", UserController, :followers

    get "/community/stats", CommunityController, :stats
    get "/community/most-liked", CommunityController, :most_liked
    get "/community/top-games", CommunityController, :top_games
    get "/community/top-reviewers", CommunityController, :top_reviewers
  end

  # ---- Rotas que exigem login ----
  scope "/api", GameAvalWeb do
    pipe_through [:api, :require_user]

    # GET /api/me é "público" no doc, mas sem sessão devolve 401: mesmo efeito de :require_user.
    get "/me", MeController, :show
    patch "/me", MeController, :update
    get "/me/suggested-users", MeController, :suggested_users
    get "/me/popular-games", MeController, :popular_games

    put "/games/:id/review", ReviewController, :upsert
    delete "/games/:id/review", ReviewController, :delete

    put "/reviews/:id/like", LikeController, :create
    delete "/reviews/:id/like", LikeController, :delete

    put "/users/:id/follow", FollowController, :create
    delete "/users/:id/follow", FollowController, :delete
  end

  # Página "não encontrada" (tem que ser a última rota: pega qualquer GET sem rota).
  scope "/", GameAvalWeb do
    get "/*path", PageController, :not_found
  end
end
