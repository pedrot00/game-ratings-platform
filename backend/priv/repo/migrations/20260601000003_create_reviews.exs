defmodule GameAval.Repo.Migrations.CreateReviews do
  use Ecto.Migration

  def change do
    create table(:reviews, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :game_id, references(:games, type: :string, on_delete: :delete_all), null: false
      add :rating, :integer, null: false
      add :title, :string, null: false
      add :body, :text, null: false

      # createdAt = inserted_at, updatedAt = updated_at
      timestamps(type: :utc_datetime)
    end

    # No máximo uma review por usuário e jogo.
    # Nome padrão: reviews_user_id_game_id_index (o changeset depende dele).
    create unique_index(:reviews, [:user_id, :game_id])

    # Listagem por jogo e médias por jogo.
    create index(:reviews, [:game_id])

    # Nota de 1 a 5. O nome precisa ser este: o changeset usa check_constraint com ele.
    create constraint(:reviews, :reviews_rating_between_1_and_5, check: "rating between 1 and 5")
  end
end
