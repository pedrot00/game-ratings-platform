defmodule GameAval.Repo.Migrations.CreateFollows do
  use Ecto.Migration

  # follower_id segue followee_id. Deixar de seguir apaga a linha.
  def change do
    create table(:follows, primary_key: false) do
      add :follower_id, references(:users, type: :binary_id, on_delete: :delete_all),
        null: false,
        primary_key: true

      add :followee_id, references(:users, type: :binary_id, on_delete: :delete_all),
        null: false,
        primary_key: true

      # inserted_at = quando passou a seguir (ordena as listas). Sem updated_at.
      timestamps(type: :utc_datetime, updated_at: false)
    end

    # A PK (follower_id, followee_id) já cobre "quem este usuário segue".
    # Este índice cobre "quem segue este usuário".
    create index(:follows, [:followee_id])

    create constraint(:follows, :follows_no_self_follow, check: "follower_id <> followee_id")
  end
end
