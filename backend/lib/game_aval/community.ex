defmodule GameAval.Community do
  @moduledoc """
  Contexto da comunidade: estatísticas gerais e rankings (api.md, seção 3.6).
  Tudo é consulta sobre users, reviews e likes: não há tabela própria.
  """
  import Ecto.Query

  alias GameAval.{Repo, Reviews, Social}
  alias GameAval.Accounts.User
  alias GameAval.Reviews.{Like, Review}

  # ------------------------------------------------------------------
  # GET /api/community/stats
  # ------------------------------------------------------------------

  @doc "Devolve %{members:, reviews:, likes:, average_rating:}. A média é nil sem reviews."
  def stats do
    average = Repo.one(from r in Review, select: type(fragment("round(avg(?)::numeric, 1)", r.rating), :float))

    %{
      members: Repo.aggregate(User, :count),
      reviews: Repo.aggregate(Review, :count),
      likes: Repo.aggregate(Like, :count),
      average_rating: average
    }
  end

  # ------------------------------------------------------------------
  # GET /api/community/most-liked?period=week|month|all&limit=
  # ------------------------------------------------------------------

  @doc """
  Reviews mais curtidas no período (`:week` = 7 dias, `:month` = 30 dias, `:all`).
  A curtida conta pela data em que foi dada e só entram reviews com ao menos 1 curtida
  no período. Ordem: mais curtidas no período, curtida mais recente, review mais nova, id.

  Devolve uma lista de %{review: review_decorada, likes: curtidas_no_periodo}.
  `viewer` (usuário logado ou nil) preenche `liked_by_me` das reviews.
  """
  def most_liked(viewer, period, limit) do
    likes =
      from l in Like,
        group_by: l.review_id,
        select: %{review_id: l.review_id, likes: count(), last_like: max(l.inserted_at)}

    likes =
      case since(period) do
        nil -> likes
        at -> where(likes, [l], l.inserted_at >= ^at)
      end

    rows =
      from(r in Review,
        join: l in subquery(likes),
        on: l.review_id == r.id,
        order_by: [desc: l.likes, desc: l.last_like, desc: r.inserted_at, asc: r.id],
        limit: ^limit,
        select: {r, l.likes}
      )
      |> Repo.all()

    reviews =
      rows
      |> Enum.map(&elem(&1, 0))
      |> Repo.preload(:user)
      |> Reviews.decorate(viewer)

    Enum.zip_with(reviews, rows, fn review, {_review, period_likes} ->
      %{review: review, likes: period_likes}
    end)
  end

  defp since(:week), do: days_ago(7)
  defp since(:month), do: days_ago(30)
  defp since(_all), do: nil

  defp days_ago(days) do
    DateTime.utc_now()
    |> DateTime.add(-days * 86_400, :second)
    |> DateTime.truncate(:second)
  end

  # ------------------------------------------------------------------
  # GET /api/community/top-games?limit=
  # ------------------------------------------------------------------

  @doc """
  "Games in conversation". Ordem: mais reviews, mais curtidas recebidas,
  maior média (já arredondada, como aparece na tela), game_id.
  Devolve uma lista de %{game_id:, reviews:, likes:, average:}.
  """
  def top_games(limit) do
    likes_by_game =
      from(l in Like,
        join: r in Review,
        on: r.id == l.review_id,
        group_by: r.game_id,
        select: {r.game_id, count()}
      )
      |> Repo.all()
      |> Map.new()

    from(r in Review,
      group_by: r.game_id,
      select: {r.game_id, count(r.id), type(fragment("round(avg(?)::numeric, 1)", r.rating), :float)}
    )
    |> Repo.all()
    |> Enum.map(fn {game_id, reviews, average} ->
      %{
        game_id: game_id,
        reviews: reviews,
        likes: Map.get(likes_by_game, game_id, 0),
        average: average
      }
    end)
    |> Enum.sort_by(&{-&1.reviews, -&1.likes, -&1.average, &1.game_id})
    |> Enum.take(limit)
  end

  # ------------------------------------------------------------------
  # GET /api/community/top-reviewers?limit=
  # ------------------------------------------------------------------

  @doc """
  Ordem: mais curtidas recebidas nas próprias reviews, mais reviews, id do usuário.
  Só aparece quem tem ao menos uma review.
  Devolve uma lista de %{user:, followed_by_me:, reviews:, likes:} (`viewer` pode ser nil).
  """
  def top_reviewers(viewer, limit) do
    likes_by_user =
      from(l in Like,
        join: r in Review,
        on: r.id == l.review_id,
        group_by: r.user_id,
        select: {r.user_id, count()}
      )
      |> Repo.all()
      |> Map.new()

    ranking =
      from(r in Review, group_by: r.user_id, select: {r.user_id, count(r.id)})
      |> Repo.all()
      |> Enum.map(fn {user_id, reviews} ->
        %{user_id: user_id, reviews: reviews, likes: Map.get(likes_by_user, user_id, 0)}
      end)
      |> Enum.sort_by(&{-&1.likes, -&1.reviews, &1.user_id})
      |> Enum.take(limit)

    ids = Enum.map(ranking, & &1.user_id)
    users = from(u in User, where: u.id in ^ids) |> Repo.all() |> Map.new(&{&1.id, &1})
    followed = Social.followed_set(viewer, ids)

    Enum.map(ranking, fn entry ->
      %{
        user: Map.fetch!(users, entry.user_id),
        followed_by_me: MapSet.member?(followed, entry.user_id),
        reviews: entry.reviews,
        likes: entry.likes
      }
    end)
  end
end
