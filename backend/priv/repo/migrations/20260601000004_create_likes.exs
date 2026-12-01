defmodule GameAval.Repo.Migrations.CreateLikes do
  use Ecto.Migration

  # Uma curtida por par (review, usuário). Descurtir apaga a linha.
  # "Não curtir a própria review" é regra do contexto Reviews, não do banco.
  def change do
    create table(:likes, primary_key: false) do
      add :review_id, references(:reviews, type: :binary_id, on_delete: :delete_all),
        null: false,
        primary_key: true

      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all),
        null: false,
        primary_key: true

      # inserted_at = data da curtida (usada no ranking por período). Sem updated_at.
      timestamps(type: :utc_datetime, updated_at: false)
    end

    # A PK (review_id, user_id) já cobre buscas por review.
    create index(:likes, [:user_id])
    create index(:likes, [:inserted_at])
  end
end
