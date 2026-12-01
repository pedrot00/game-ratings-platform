defmodule GameAval.Social do
  @moduledoc """
  Contexto de usuários e seguidores: perfil, listas, seguir/deixar de seguir,
  sugestões e jogos populares entre quem o usuário segue.
  """
  import Ecto.Query

  alias GameAval.{Accounts, Pagination, Repo}
  alias GameAval.Accounts.User
  alias GameAval.Reviews.Review
  alias GameAval.Social.Follow

  # ------------------------------------------------------------------
  # Perfil (GET /api/users/:id)
  # ------------------------------------------------------------------

  @doc """
  Devolve {:ok, %{user:, follower_count:, following_count:, followed_by_me:}}
  ou {:error, {:not_found, "User not found."}}. `viewer` pode ser nil.
  """
  def get_profile(id, viewer) do
    with {:ok, user} <- fetch_user(id) do
      {:ok,
       %{
         user: user,
         follower_count: count_followers(user.id),
         following_count: count_following(user.id),
         followed_by_me: MapSet.member?(followed_set(viewer, [user.id]), user.id)
       }}
    end
  end

  # ------------------------------------------------------------------
  # Listas (GET /api/users/:id/following e /followers)
  # ------------------------------------------------------------------

  @doc """
  Quem o usuário segue, do vínculo mais recente para o mais antigo.
  `lim` nil = sem limite. Devolve {:ok, [%{user:, followed_by_me:}], total}.
  """
  def list_following(id, viewer, lim \\ nil, off \\ 0) do
    with {:ok, user} <- fetch_user(id) do
      query =
        from f in Follow,
          join: u in User,
          on: u.id == f.followee_id,
          where: f.follower_id == ^user.id

      {people, total} = list_people(query, viewer, lim, off)
      {:ok, people, total}
    end
  end

  @doc "Quem segue o usuário, do vínculo mais recente para o mais antigo."
  def list_followers(id, viewer, lim \\ nil, off \\ 0) do
    with {:ok, user} <- fetch_user(id) do
      query =
        from f in Follow,
          join: u in User,
          on: u.id == f.follower_id,
          where: f.followee_id == ^user.id

      {people, total} = list_people(query, viewer, lim, off)
      {:ok, people, total}
    end
  end

  # `query` tem os bindings f (Follow) e u (User). Empate no horário: id do usuário.
  defp list_people(query, viewer, lim, off) do
    total = Repo.aggregate(query, :count)

    users =
      query
      |> order_by([f, u], desc: f.inserted_at, asc: u.id)
      |> Pagination.paginate(lim, off)
      |> select([f, u], u)
      |> Repo.all()

    followed = followed_set(viewer, Enum.map(users, & &1.id))
    people = Enum.map(users, &%{user: &1, followed_by_me: MapSet.member?(followed, &1.id)})

    {people, total}
  end

  # ------------------------------------------------------------------
  # Seguir / deixar de seguir (PUT e DELETE /api/users/:id/follow) — idempotentes
  # ------------------------------------------------------------------

  @doc """
  Segue o usuário. Devolve {:ok, %{following: true, follower_count: n}},
  {:error, {:not_found, "User not found."}} ou
  {:error, {:unprocessable, "You can't follow yourself."}}.
  """
  def follow(viewer, target_id) do
    with {:ok, target} <- fetch_user(target_id),
         :ok <- ensure_not_self(viewer, target) do
      Repo.insert!(%Follow{follower_id: viewer.id, followee_id: target.id},
        on_conflict: :nothing,
        conflict_target: [:follower_id, :followee_id]
      )

      {:ok, %{following: true, follower_count: count_followers(target.id)}}
    end
  end

  @doc "Deixa de seguir (não dá erro se já não seguia). Devolve {:ok, %{following: false, follower_count: n}}."
  def unfollow(viewer, target_id) do
    with {:ok, target} <- fetch_user(target_id) do
      Repo.delete_all(from f in Follow, where: f.follower_id == ^viewer.id and f.followee_id == ^target.id)
      {:ok, %{following: false, follower_count: count_followers(target.id)}}
    end
  end

  defp ensure_not_self(%{id: id}, %{id: id}), do: {:error, {:unprocessable, "You can't follow yourself."}}
  defp ensure_not_self(_viewer, _target), do: :ok

  # ------------------------------------------------------------------
  # GET /api/me/suggested-users
  # ------------------------------------------------------------------

  @doc """
  Jogadores que o usuário não segue e que não são ele, com `review_count`.
  Ordem: mais reviews primeiro, depois nome A–Z (e id para desempatar).
  Devolve uma lista de %{user:, followed_by_me: false, review_count: n}.
  """
  def suggested_users(viewer, lim) do
    review_counts =
      from r in Review, group_by: r.user_id, select: %{user_id: r.user_id, n: count(r.id)}

    followed = from f in Follow, where: f.follower_id == ^viewer.id, select: f.followee_id

    from(u in User,
      left_join: rc in subquery(review_counts),
      on: rc.user_id == u.id,
      where: u.id != ^viewer.id and not (u.id in subquery(followed)),
      order_by: [desc: coalesce(rc.n, 0), asc: fragment("lower(?)", u.display_name), asc: u.id],
      limit: ^lim,
      select: {u, coalesce(rc.n, 0)}
    )
    |> Repo.all()
    |> Enum.map(fn {user, n} -> %{user: user, followed_by_me: false, review_count: n} end)
  end

  # ------------------------------------------------------------------
  # GET /api/me/popular-games
  # ------------------------------------------------------------------

  @doc """
  "Popular with your circle": jogos mais avaliados por quem o usuário segue.
  `players` = pessoas seguidas que avaliaram; `average` = média dessas notas (1 casa).
  Ordem: players, average (já arredondada, como aparece na tela), game_id.
  Devolve uma lista de %{game_id:, players:, average:}.
  """
  def popular_games(viewer, lim) do
    from(r in Review,
      join: f in Follow,
      on: f.followee_id == r.user_id and f.follower_id == ^viewer.id,
      group_by: r.game_id,
      select: {r.game_id, count(r.id), type(fragment("round(avg(?)::numeric, 1)", r.rating), :float)}
    )
    |> Repo.all()
    |> Enum.map(fn {game_id, players, average} ->
      %{game_id: game_id, players: players, average: average}
    end)
    |> Enum.sort_by(&{-&1.players, -&1.average, &1.game_id})
    |> Enum.take(lim)
  end

  # ------------------------------------------------------------------
  # auxiliares
  # ------------------------------------------------------------------

  defp fetch_user(id) do
    case Accounts.get_user(id) do
      nil -> {:error, {:not_found, "User not found."}}
      user -> {:ok, user}
    end
  end

  defp count_followers(user_id),
    do: Repo.aggregate(from(f in Follow, where: f.followee_id == ^user_id), :count)

  defp count_following(user_id),
    do: Repo.aggregate(from(f in Follow, where: f.follower_id == ^user_id), :count)

  @doc """
  Dos ids de usuário recebidos, quais o `viewer` segue (MapSet; vazio para visitante).
  Usado para preencher `followedByMe`.
  """
  def followed_set(nil, _ids), do: MapSet.new()

  def followed_set(viewer, ids) do
    from(f in Follow, where: f.follower_id == ^viewer.id and f.followee_id in ^ids, select: f.followee_id)
    |> Repo.all()
    |> MapSet.new()
  end
end
