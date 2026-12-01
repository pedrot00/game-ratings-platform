defmodule GameAvalWeb.CommunityController do
  use GameAvalWeb, :controller

  alias GameAval.{Community, Pagination}
  alias GameAvalWeb.CommunityJSON

  action_fallback GameAvalWeb.FallbackController

  # GET /api/community/stats -> 200 {members, reviews, likes, averageRating}
  def stats(conn, _params) do
    json(conn, CommunityJSON.stats(Community.stats()))
  end

  # GET /api/community/most-liked?period=week|month|all&limit= -> 200 {items: [{review, likes}]}
  # period desconhecido vale como "all".
  def most_liked(conn, params) do
    with {:ok, limit, _offset} <- Pagination.parse(params) do
      items = Community.most_liked(conn.assigns.current_user, parse_period(params["period"]), limit)
      json(conn, %{items: Enum.map(items, &CommunityJSON.most_liked_item/1)})
    end
  end

  # GET /api/community/top-games?limit= -> 200 {items: [{gameId, reviews, likes, average}]}
  def top_games(conn, params) do
    with {:ok, limit, _offset} <- Pagination.parse(params) do
      json(conn, %{items: Enum.map(Community.top_games(limit), &CommunityJSON.top_game/1)})
    end
  end

  # GET /api/community/top-reviewers?limit= -> 200 {items: [{user: Person, reviews, likes}]}
  def top_reviewers(conn, params) do
    with {:ok, limit, _offset} <- Pagination.parse(params) do
      items = Community.top_reviewers(conn.assigns.current_user, limit)
      json(conn, %{items: Enum.map(items, &CommunityJSON.top_reviewer/1)})
    end
  end

  defp parse_period("week"), do: :week
  defp parse_period("month"), do: :month
  defp parse_period(_other), do: :all
end
