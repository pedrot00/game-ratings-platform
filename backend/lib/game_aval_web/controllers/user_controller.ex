defmodule GameAvalWeb.UserController do
  use GameAvalWeb, :controller

  alias GameAval.{Pagination, Social}
  alias GameAvalWeb.UserJSON

  action_fallback GameAvalWeb.FallbackController

  # GET /api/users/:id -> 200 {user: PublicUser + followerCount, followingCount, followedByMe}
  # 404 "User not found."
  def show(conn, %{"id" => id}) do
    with {:ok, profile} <- Social.get_profile(id, conn.assigns.current_user) do
      json(conn, %{user: UserJSON.profile(profile)})
    end
  end

  # GET /api/users/:id/following -> 200 {users: [Person], total}
  # Sem `limit` devolve todos; com `limit`/`offset` pagina (máx. 100).
  def following(conn, %{"id" => id} = params) do
    with {:ok, limit, offset} <- Pagination.parse(params, default_limit: nil),
         {:ok, people, total} <- Social.list_following(id, conn.assigns.current_user, limit, offset) do
      json(conn, %{users: Enum.map(people, &UserJSON.person/1), total: total})
    end
  end

  # GET /api/users/:id/followers -> 200 {users: [Person], total}
  def followers(conn, %{"id" => id} = params) do
    with {:ok, limit, offset} <- Pagination.parse(params, default_limit: nil),
         {:ok, people, total} <- Social.list_followers(id, conn.assigns.current_user, limit, offset) do
      json(conn, %{users: Enum.map(people, &UserJSON.person/1), total: total})
    end
  end
end
