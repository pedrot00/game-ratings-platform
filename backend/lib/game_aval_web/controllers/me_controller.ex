defmodule GameAvalWeb.MeController do
  use GameAvalWeb, :controller

  alias GameAval.{Accounts, Pagination, Social}
  alias GameAvalWeb.UserJSON

  action_fallback GameAvalWeb.FallbackController

  # GET /api/me -> 200 {user: Me} (sem sessão, o plug RequireUser já devolveu 401)
  def show(conn, _params) do
    json(conn, %{user: UserJSON.me(conn.assigns.current_user)})
  end

  # PATCH /api/me -> 200 {user: Me}. Só displayName e bio são alterados.
  def update(conn, params) do
    with {:ok, user} <- Accounts.update_profile(conn.assigns.current_user, params) do
      json(conn, %{user: UserJSON.me(user)})
    end
  end

  # GET /api/me/suggested-users?limit=4 -> 200 {users: [Person + reviewCount]}
  def suggested_users(conn, params) do
    with {:ok, limit, _offset} <- Pagination.parse(params, default_limit: 4) do
      users = Social.suggested_users(conn.assigns.current_user, limit)
      json(conn, %{users: Enum.map(users, &UserJSON.suggested/1)})
    end
  end

  # GET /api/me/popular-games?limit=4 -> 200 {items: [{gameId, players, average}]}
  def popular_games(conn, params) do
    with {:ok, limit, _offset} <- Pagination.parse(params, default_limit: 4) do
      items =
        conn.assigns.current_user
        |> Social.popular_games(limit)
        |> Enum.map(&%{gameId: &1.game_id, players: &1.players, average: &1.average})

      json(conn, %{items: items})
    end
  end
end
