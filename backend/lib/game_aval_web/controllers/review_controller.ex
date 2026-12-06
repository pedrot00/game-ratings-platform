defmodule GameAvalWeb.ReviewController do
  use GameAvalWeb, :controller

  alias GameAval.{Pagination, Reviews}
  alias GameAvalWeb.ReviewJSON

  action_fallback GameAvalWeb.FallbackController

  # GET /api/reviews?gameId=&userId=&scope=all|following&limit=&offset=
  # -> 200 {reviews, total, limit, offset}
  # scope=following sem sessão -> 401 unauthenticated
  def index(conn, params) do
    viewer = conn.assigns.current_user

    with {:ok, scope} <- parse_scope(params["scope"], viewer),
         {:ok, limit, offset} <- Pagination.parse(params),
         filters = %{
           game_id: blank_to_nil(params["gameId"]),
           user_id: blank_to_nil(params["userId"]),
           scope: scope,
           limit: limit,
           offset: offset
         },
         {:ok, reviews, total} <- Reviews.list_reviews(viewer, filters) do
      json(conn, %{
        reviews: Enum.map(reviews, &ReviewJSON.review/1),
        total: total,
        limit: limit,
        offset: offset
      })
    end
  end

  # PUT /api/games/:id/review -> 200 {review, game: {id, ratingAverage, ratingCount}}
  # Cria ou edita a review do usuário logado. O autor vem da sessão, nunca do corpo.
  def upsert(conn, %{"id" => game_id} = params) do
    with {:ok, review, stats} <- Reviews.upsert_review(conn.assigns.current_user, game_id, params) do
      json(conn, %{
        review: ReviewJSON.review(review),
        game: %{id: game_id, ratingAverage: stats.average, ratingCount: stats.count}
      })
    end
  end

  # DELETE /api/games/:id/review -> 200 {game: {id, ratingAverage, ratingCount}}
  # Apaga a review do usuário logado para o jogo. 404 se o jogo ou a review não existem.
  def delete(conn, %{"id" => game_id}) do
    with {:ok, stats} <- Reviews.delete_review(conn.assigns.current_user, game_id) do
      json(conn, %{game: %{id: game_id, ratingAverage: stats.average, ratingCount: stats.count}})
    end
  end

  defp parse_scope(nil, _viewer), do: {:ok, :all}
  defp parse_scope("all", _viewer), do: {:ok, :all}
  defp parse_scope("following", nil), do: {:error, :unauthenticated}
  defp parse_scope("following", _viewer), do: {:ok, :following}
  defp parse_scope(_other, _viewer), do: {:error, {:bad_request, "Invalid scope."}}

  # gameId e userId vazios (?gameId=) são tratados como ausentes.
  defp blank_to_nil(value) when is_binary(value) do
    if String.trim(value) == "", do: nil, else: value
  end

  defp blank_to_nil(_value), do: nil
end
