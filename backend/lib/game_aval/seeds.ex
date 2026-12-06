defmodule GameAval.Seeds do
  @moduledoc """
  Dados iniciais do banco, lidos de priv/repo/seeds/*.json (gerados a partir dos antigos mocks do frontend).

    * Catálogo (14 jogos): sempre. Pode rodar de novo sem duplicar.
    * Demonstração (5 usuários, 20 reviews, 46 curtidas, 10 vínculos de seguir): só com `demo: true`
      e só se ainda não houver usuários. Senha de todos: senha12345.

  As datas da demonstração são deslocadas para que o evento mais recente caia em "ontem", mantendo
  as distâncias entre os eventos. Assim os filtros "esta semana" e "este mês" da Comunidade têm dados.
  A data de cadastro dos usuários (joinedAt) não muda.

  Quem chama:
    * `priv/repo/seeds.exs` (mix ecto.setup / mix ecto.reset), com demonstração em desenvolvimento;
    * `GameAval.Release.seed/0` (produção, sem Mix), com demonstração só se SEED_DEMO=true.
  """

  alias GameAval.Repo
  alias GameAval.Accounts.User
  alias GameAval.Catalog.Game
  alias GameAval.Reviews.{Like, Review}
  alias GameAval.Social.Follow

  @demo_password "senha12345"

  def run(opts \\ []) do
    seed_games()

    cond do
      not Keyword.get(opts, :demo, false) ->
        IO.puts("Dados de demonstração: ignorados (desligados neste ambiente)")

      Repo.aggregate(User, :count) > 0 ->
        IO.puts("Dados de demonstração: ignorados (já existem usuários; use `mix ecto.reset` para recomeçar)")

      true ->
        seed_demo()
    end

    :ok
  end

  # ---------------------------------------------------------------- jogos

  defp seed_games do
    games =
      Enum.map(read_json("games.json"), fn game ->
        %{
          id: game["id"],
          title: game["title"],
          description: game["description"],
          developer: game["developer"],
          publisher: game["publisher"],
          release_date: game["release_date"] && Date.from_iso8601!(game["release_date"]),
          genres: game["genres"],
          platforms: game["platforms"],
          themes: game["themes"],
          image: game["image"]
        }
      end)

    {inserted, _} = Repo.insert_all(Game, games, on_conflict: :nothing)
    IO.puts("Jogos: #{inserted} novos (catálogo com #{length(games)})")
  end

  # ---------------------------------------------------------------- demonstração

  defp seed_demo do
    demo = read_json("demo.json")
    shift = date_shift(demo)
    at = fn iso -> iso |> to_datetime() |> DateTime.add(shift, :day) end
    password_hash = Pbkdf2.hash_pwd_salt(@demo_password)

    # Os ids de texto dos mocks (u-aria, rv-001...) viram UUIDs gerados.
    user_ids = Map.new(demo["users"], &{&1["id"], Ecto.UUID.generate()})
    review_ids = Map.new(demo["reviews"], &{&1["id"], Ecto.UUID.generate()})

    users =
      Enum.map(demo["users"], fn user ->
        joined_at = to_datetime(user["joined_at"] <> "T00:00:00Z")

        %{
          id: Map.fetch!(user_ids, user["id"]),
          email: user["email"],
          username: user["username"],
          display_name: user["display_name"],
          bio: user["bio"],
          password_hash: password_hash,
          inserted_at: joined_at,
          updated_at: joined_at
        }
      end)

    reviews =
      Enum.map(demo["reviews"], fn review ->
        %{
          id: Map.fetch!(review_ids, review["id"]),
          user_id: Map.fetch!(user_ids, review["user_id"]),
          game_id: review["game_id"],
          rating: review["rating"],
          title: review["title"],
          body: review["body"],
          inserted_at: at.(review["created_at"]),
          updated_at: at.(review["updated_at"])
        }
      end)

    likes =
      Enum.map(demo["likes"], fn like ->
        %{
          review_id: Map.fetch!(review_ids, like["review_id"]),
          user_id: Map.fetch!(user_ids, like["user_id"]),
          inserted_at: at.(like["at"])
        }
      end)

    follows =
      Enum.map(demo["follows"], fn follow ->
        %{
          follower_id: Map.fetch!(user_ids, follow["follower_id"]),
          followee_id: Map.fetch!(user_ids, follow["followee_id"]),
          inserted_at: at.(follow["at"])
        }
      end)

    # Ordem importa por causa das chaves estrangeiras. Tudo ou nada.
    {:ok, _} =
      Repo.transaction(fn ->
        Repo.insert_all(User, users)
        Repo.insert_all(Review, reviews)
        Repo.insert_all(Like, likes)
        Repo.insert_all(Follow, follows)
      end)

    IO.puts(
      "Demonstração: #{length(users)} usuários, #{length(reviews)} reviews, " <>
        "#{length(likes)} curtidas, #{length(follows)} vínculos de seguir " <>
        "(datas deslocadas #{shift} dias; senha: #{@demo_password})"
    )
  end

  # Quantos dias somar para que o evento mais recente (review, curtida ou follow) caia em "ontem" (UTC).
  defp date_shift(demo) do
    latest =
      Enum.flat_map(demo["reviews"], &[&1["created_at"], &1["updated_at"]])
      |> Kernel.++(Enum.map(demo["likes"], & &1["at"]))
      |> Kernel.++(Enum.map(demo["follows"], & &1["at"]))
      |> Enum.map(&to_datetime/1)
      |> Enum.max(DateTime)

    Date.diff(Date.add(Date.utc_today(), -1), DateTime.to_date(latest))
  end

  # ---------------------------------------------------------------- utilidades

  defp read_json(name) do
    :game_aval
    |> :code.priv_dir()
    |> Path.join("repo/seeds/#{name}")
    |> File.read!()
    |> Jason.decode!()
  end

  # "2026-09-19T10:12:00.000Z" -> DateTime em segundos (o schema usa :utc_datetime)
  defp to_datetime(iso) do
    {:ok, datetime, _offset} = DateTime.from_iso8601(iso)
    DateTime.truncate(datetime, :second)
  end
end
