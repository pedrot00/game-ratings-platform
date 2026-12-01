defmodule GameAval.Catalog do
  @moduledoc """
  Contexto do catálogo de jogos (somente leitura).
  Os jogos saem já com `rating_average` (1 casa decimal, nil sem reviews)
  e `rating_count`, calculados a partir da tabela `reviews`.
  """
  import Ecto.Query

  alias GameAval.Repo
  alias GameAval.Catalog.Game

  @doc "Catálogo completo, em ordem alfabética."
  def list_games do
    stats = rating_stats_by_game()

    Game
    |> order_by([g], asc: g.title)
    |> Repo.all()
    |> Enum.map(&put_stats(&1, stats))
  end

  @doc "Um jogo pelo slug, ou nil se não existir."
  def get_game(id) when is_binary(id) do
    case Repo.get(Game, id) do
      nil -> nil
      game -> put_stats(game, rating_stats_by_game(id))
    end
  end

  def get_game(_id), do: nil

  @doc """
  Média e quantidade de reviews de um jogo: %{average: 4.7 | nil, count: 3}.
  (Usada na resposta de PUT /games/:id/review.)
  """
  def rating_stats(game_id) do
    case Map.get(rating_stats_by_game(game_id), game_id) do
      nil -> %{average: nil, count: 0}
      {average, count} -> %{average: average, count: count}
    end
  end

  # ---- privado ----

  # %{"rdr2" => {4.7, 3}}. Jogo sem reviews não aparece no mapa.
  # A tabela é citada pelo nome ("reviews"), assim o Catalog não depende do schema Review.
  defp rating_stats_by_game(game_id \\ nil) do
    query =
      from r in "reviews",
        group_by: r.game_id,
        select: {r.game_id, type(fragment("round(avg(?)::numeric, 1)", r.rating), :float), count(r.rating)}

    query = if game_id, do: where(query, [r], r.game_id == ^game_id), else: query

    query
    |> Repo.all()
    |> Map.new(fn {id, average, count} -> {id, {average, count}} end)
  end

  defp put_stats(game, stats) do
    {average, count} = Map.get(stats, game.id, {nil, 0})
    %{game | rating_average: average, rating_count: count}
  end
end
