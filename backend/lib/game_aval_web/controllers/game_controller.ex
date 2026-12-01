defmodule GameAvalWeb.GameController do
  use GameAvalWeb, :controller

  alias GameAval.Catalog
  alias GameAvalWeb.GameJSON

  action_fallback GameAvalWeb.FallbackController

  # GET /api/games -> 200 {games: [Game]} (catálogo completo, sem paginação)
  def index(conn, _params) do
    json(conn, %{games: Enum.map(Catalog.list_games(), &GameJSON.game/1)})
  end

  # GET /api/games/:id -> 200 {game: Game} | 404 not_found
  def show(conn, %{"id" => id}) do
    case Catalog.get_game(id) do
      nil -> {:error, {:not_found, "Game not found."}}
      game -> json(conn, %{game: GameJSON.game(game)})
    end
  end
end
