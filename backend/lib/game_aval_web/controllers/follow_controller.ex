defmodule GameAvalWeb.FollowController do
  use GameAvalWeb, :controller

  alias GameAval.Social

  action_fallback GameAvalWeb.FallbackController

  # PUT /api/users/:id/follow -> 200 {following: true, followerCount}
  # 404 "User not found."; 422 "You can't follow yourself."
  def create(conn, %{"id" => id}) do
    with {:ok, result} <- Social.follow(conn.assigns.current_user, id) do
      json(conn, %{following: result.following, followerCount: result.follower_count})
    end
  end

  # DELETE /api/users/:id/follow -> 200 {following: false, followerCount} (idempotente)
  def delete(conn, %{"id" => id}) do
    with {:ok, result} <- Social.unfollow(conn.assigns.current_user, id) do
      json(conn, %{following: result.following, followerCount: result.follower_count})
    end
  end
end
