defmodule GameAvalWeb.GameJSON do
  @moduledoc "Serializa jogos no formato Game do api.md (seção 2)."

  # O banco guarda só o nome do arquivo; o caminho é relativo a frontend/Pages/.
  @images_path "../assets/images/"

  def game(game) do
    %{
      id: game.id,
      title: game.title,
      description: game.description,
      developer: game.developer,
      publisher: game.publisher,
      releaseDate: game.release_date && Date.to_iso8601(game.release_date),
      genres: game.genres,
      platforms: game.platforms,
      themes: game.themes,
      ratingAverage: game.rating_average,
      ratingCount: game.rating_count,
      images: %{
        coverUrl: @images_path <> game.image,
        backgroundUrl: @images_path <> game.image
      }
    }
  end
end
