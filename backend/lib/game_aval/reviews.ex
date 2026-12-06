defmodule GameAval.Reviews do
  @moduledoc """
  Contexto de reviews e curtidas (a "service" desta parte).
  Os controllers só chamam estas funções e devolvem o resultado.
  """
  import Ecto.Query

  alias GameAval.{Pagination, Repo}
  alias GameAval.Catalog
  alias GameAval.Catalog.Game
  alias GameAval.Reviews.{Like, Review}
  alias GameAval.Social.Follow

  # ------------------------------------------------------------------
  # Listagem (GET /api/reviews)
  # ------------------------------------------------------------------

  @doc """
  Lista reviews, da mais nova para a mais antiga (empate por id).

  `filters` é um mapa com as chaves opcionais:
  `:game_id`, `:user_id`, `:scope` (`:all` | `:following`), `:limit`, `:offset`.
  `viewer` é o usuário logado ou nil. `scope: :following` exige viewer
  (o controller já devolve 401 antes de chamar aqui).

  Devolve {:ok, reviews, total} ou {:error, {:bad_request, mensagem}}.
  """
  def list_reviews(viewer, filters) do
    with {:ok, query} <- build_query(viewer, filters) do
      total = Repo.aggregate(query, :count)

      reviews =
        query
        |> order_by([r], desc: r.inserted_at, asc: r.id)
        |> Pagination.paginate(Map.get(filters, :limit), Map.get(filters, :offset, 0))
        |> preload(:user)
        |> Repo.all()
        |> decorate(viewer)

      {:ok, reviews, total}
    end
  end

  defp build_query(viewer, filters) do
    with {:ok, query} <- filter_user(from(r in Review), Map.get(filters, :user_id)) do
      query =
        query
        |> filter_game(Map.get(filters, :game_id))
        |> filter_scope(viewer, Map.get(filters, :scope, :all))

      {:ok, query}
    end
  end

  defp filter_user(query, nil), do: {:ok, query}

  defp filter_user(query, user_id) do
    case Ecto.UUID.cast(user_id) do
      {:ok, uuid} -> {:ok, where(query, [r], r.user_id == ^uuid)}
      :error -> {:error, {:bad_request, "Invalid userId."}}
    end
  end

  defp filter_game(query, nil), do: query
  defp filter_game(query, game_id), do: where(query, [r], r.game_id == ^game_id)

  defp filter_scope(query, _viewer, :all), do: query

  # Só reviews de quem o usuário segue, nunca as próprias.
  defp filter_scope(query, viewer, :following) do
    followed = from f in Follow, where: f.follower_id == ^viewer.id, select: f.followee_id
    where(query, [r], r.user_id in subquery(followed) and r.user_id != ^viewer.id)
  end

  # ------------------------------------------------------------------
  # Criar ou editar (PUT /api/games/:id/review)
  # ------------------------------------------------------------------

  @doc """
  Cria ou edita a review do usuário para o jogo (no máximo uma por usuário e jogo).
  Devolve {:ok, review, %{average: _, count: _}}, {:error, changeset}
  ou {:error, {:not_found, "Game not found."}}.
  Ao editar, `inserted_at` (createdAt) permanece e `updated_at` muda.
  """
  def upsert_review(user, game_id, attrs) do
    case Repo.get(Game, game_id) do
      nil ->
        {:error, {:not_found, "Game not found."}}

      _game ->
        review =
          Repo.get_by(Review, user_id: user.id, game_id: game_id) ||
            %Review{user_id: user.id, game_id: game_id}

        with {:ok, saved} <- review |> Review.changeset(attrs) |> Repo.insert_or_update() do
          [saved] = decorate([%{saved | user: user}], user)
          {:ok, saved, Catalog.rating_stats(game_id)}
        end
    end
  end

  # ------------------------------------------------------------------
  # Apagar (DELETE /api/games/:id/review)
  # ------------------------------------------------------------------

  @doc """
  Apaga a review do usuário para o jogo (só a própria: o autor vem da sessão).
  As curtidas dela somem junto (on_delete: :delete_all na migration).
  Devolve {:ok, %{average: _, count: _}} com a nova média do jogo,
  {:error, {:not_found, "Game not found."}} ou {:error, {:not_found, "Review not found."}}.
  """
  def delete_review(user, game_id) do
    with %Game{} <- Repo.get(Game, game_id) || {:error, {:not_found, "Game not found."}},
         %Review{} = review <-
           Repo.get_by(Review, user_id: user.id, game_id: game_id) ||
             {:error, {:not_found, "Review not found."}} do
      Repo.delete!(review)
      {:ok, Catalog.rating_stats(game_id)}
    end
  end

  # ------------------------------------------------------------------
  # Curtidas (PUT / DELETE /api/reviews/:id/like) — ambas idempotentes
  # ------------------------------------------------------------------

  @doc """
  Curte a review. Devolve {:ok, %{liked: true, like_count: n}},
  {:error, {:not_found, "Review not found."}} ou
  {:error, {:unprocessable, "You can't like your own review."}}.
  """
  def like_review(user, review_id) do
    with {:ok, review} <- fetch_review(review_id),
         :ok <- ensure_not_author(review, user) do
      Repo.insert!(%Like{review_id: review.id, user_id: user.id},
        on_conflict: :nothing,
        conflict_target: [:review_id, :user_id]
      )

      {:ok, %{liked: true, like_count: count_likes(review.id)}}
    end
  end

  @doc "Remove a curtida (não dá erro se ela não existia). Devolve {:ok, %{liked: false, like_count: n}}."
  def unlike_review(user, review_id) do
    with {:ok, review} <- fetch_review(review_id) do
      Repo.delete_all(from l in Like, where: l.review_id == ^review.id and l.user_id == ^user.id)
      {:ok, %{liked: false, like_count: count_likes(review.id)}}
    end
  end

  defp fetch_review(id) do
    with {:ok, uuid} <- Ecto.UUID.cast(id),
         %Review{} = review <- Repo.get(Review, uuid) do
      {:ok, review}
    else
      _ -> {:error, {:not_found, "Review not found."}}
    end
  end

  defp ensure_not_author(%Review{user_id: user_id}, %{id: user_id}),
    do: {:error, {:unprocessable, "You can't like your own review."}}

  defp ensure_not_author(_review, _user), do: :ok

  defp count_likes(review_id) do
    Repo.aggregate(from(l in Like, where: l.review_id == ^review_id), :count)
  end

  # ------------------------------------------------------------------
  # likeCount e likedByMe de uma lista de reviews, em 2 consultas
  # (e não uma consulta por review).
  # ------------------------------------------------------------------

  @doc "Preenche `like_count` e `liked_by_me` (sempre false para visitante)."
  def decorate([], _viewer), do: []

  def decorate(reviews, viewer) do
    ids = Enum.map(reviews, & &1.id)

    counts =
      from(l in Like,
        where: l.review_id in ^ids,
        group_by: l.review_id,
        select: {l.review_id, count()}
      )
      |> Repo.all()
      |> Map.new()

    liked = liked_ids(viewer, ids)

    Enum.map(reviews, fn review ->
      %{review | like_count: Map.get(counts, review.id, 0), liked_by_me: MapSet.member?(liked, review.id)}
    end)
  end

  defp liked_ids(nil, _ids), do: MapSet.new()

  defp liked_ids(viewer, ids) do
    from(l in Like, where: l.review_id in ^ids and l.user_id == ^viewer.id, select: l.review_id)
    |> Repo.all()
    |> MapSet.new()
  end
end
