defmodule GameAvalWeb.ReviewJSON do
  @moduledoc """
  Serializa reviews no formato Review do api.md (seção 2).
  Espera a review com `user` carregado e com `like_count` e `liked_by_me`
  preenchidos (ver `GameAval.Reviews.decorate/2`).
  """

  def review(review) do
    %{
      id: review.id,
      gameId: review.game_id,
      userId: review.user_id,
      rating: review.rating,
      title: review.title,
      body: review.body,
      createdAt: iso(review.inserted_at),
      updatedAt: iso(review.updated_at),
      author: %{
        id: review.user.id,
        username: review.user.username,
        displayName: review.user.display_name
      },
      likeCount: review.like_count,
      likedByMe: review.liked_by_me
    }
  end

  # utc_datetime já vem sem fração: "2026-09-18T13:45:00Z"
  defp iso(datetime), do: DateTime.to_iso8601(datetime)
end
