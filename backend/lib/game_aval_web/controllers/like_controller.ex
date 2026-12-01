defmodule GameAvalWeb.LikeController do
  use GameAvalWeb, :controller

  alias GameAval.Reviews

  action_fallback GameAvalWeb.FallbackController

  # PUT /api/reviews/:id/like -> 200 {liked: true, likeCount}
  # 404 se a review não existe; 422 "You can't like your own review."
  def create(conn, %{"id" => review_id}) do
    with {:ok, result} <- Reviews.like_review(conn.assigns.current_user, review_id) do
      json(conn, %{liked: result.liked, likeCount: result.like_count})
    end
  end

  # DELETE /api/reviews/:id/like -> 200 {liked: false, likeCount} (idempotente)
  def delete(conn, %{"id" => review_id}) do
    with {:ok, result} <- Reviews.unlike_review(conn.assigns.current_user, review_id) do
      json(conn, %{liked: result.liked, likeCount: result.like_count})
    end
  end
end
