defmodule GameAvalWeb.CommunityJSON do
  @moduledoc "Serializa as respostas de /api/community/* (api.md, seção 3.6)."

  alias GameAvalWeb.{ReviewJSON, UserJSON}

  def stats(stats) do
    %{
      members: stats.members,
      reviews: stats.reviews,
      likes: stats.likes,
      averageRating: stats.average_rating
    }
  end

  # likes = curtidas dentro do período; review.likeCount = total.
  def most_liked_item(%{review: review, likes: likes}) do
    %{review: ReviewJSON.review(review), likes: likes}
  end

  def top_game(game) do
    %{gameId: game.game_id, reviews: game.reviews, likes: game.likes, average: game.average}
  end

  def top_reviewer(entry) do
    %{user: UserJSON.person(entry), reviews: entry.reviews, likes: entry.likes}
  end
end
