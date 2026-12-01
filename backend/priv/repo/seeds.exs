# Seeds: rode com `mix run priv/repo/seeds.exs` (ou `mix ecto.setup` / `mix ecto.reset`).
#
#   - Catálogo (14 jogos): sempre. Pode rodar de novo sem duplicar.
#   - Dados de demonstração (5 usuários, 20 reviews, 46 curtidas, 10 vínculos de seguir):
#     SÓ em desenvolvimento e só se ainda não houver usuários. Senha de todos: senha12345
#
# Os dados vêm de priv/repo/seeds/*.json, gerados a partir de frontend/Mocks.
# Os ids de texto dos mocks (u-aria, rv-001...) viram UUIDs gerados.

alias GameAval.Repo
alias GameAval.Accounts.User
alias GameAval.Catalog.Game
alias GameAval.Reviews.{Like, Review}
alias GameAval.Social.Follow

seeds_dir = Path.expand("seeds", __DIR__)
read_json = fn name -> seeds_dir |> Path.join(name) |> File.read!() |> Jason.decode!() end

# "2026-09-19T10:12:00.000Z" -> DateTime em segundos (o schema usa :utc_datetime)
to_datetime = fn iso ->
  {:ok, datetime, _offset} = DateTime.from_iso8601(iso)
  DateTime.truncate(datetime, :second)
end

# ---------------------------------------------------------------- jogos

games =
  Enum.map(read_json.("games.json"), fn game ->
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

# ---------------------------------------------------------------- demonstração

cond do
  Mix.env() != :dev ->
    IO.puts("Dados de demonstração: ignorados (só em desenvolvimento)")

  Repo.aggregate(User, :count) > 0 ->
    IO.puts("Dados de demonstração: ignorados (já existem usuários; use `mix ecto.reset` para recomeçar)")

  true ->
    demo = read_json.("demo.json")
    password_hash = Pbkdf2.hash_pwd_salt("senha12345")

    user_ids = Map.new(demo["users"], &{&1["id"], Ecto.UUID.generate()})
    review_ids = Map.new(demo["reviews"], &{&1["id"], Ecto.UUID.generate()})

    users =
      Enum.map(demo["users"], fn user ->
        joined_at = to_datetime.(user["joined_at"] <> "T00:00:00Z")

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
          inserted_at: to_datetime.(review["created_at"]),
          updated_at: to_datetime.(review["updated_at"])
        }
      end)

    likes =
      Enum.map(demo["likes"], fn like ->
        %{
          review_id: Map.fetch!(review_ids, like["review_id"]),
          user_id: Map.fetch!(user_ids, like["user_id"]),
          inserted_at: to_datetime.(like["at"])
        }
      end)

    follows =
      Enum.map(demo["follows"], fn follow ->
        %{
          follower_id: Map.fetch!(user_ids, follow["follower_id"]),
          followee_id: Map.fetch!(user_ids, follow["followee_id"]),
          inserted_at: to_datetime.(follow["at"])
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
        "#{length(likes)} curtidas, #{length(follows)} vínculos de seguir (senha: senha12345)"
    )
end
