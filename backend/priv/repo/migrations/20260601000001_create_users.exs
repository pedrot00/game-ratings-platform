defmodule GameAval.Repo.Migrations.CreateUsers do
  use Ecto.Migration

  def change do
    create table(:users, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :email, :string, null: false
      add :username, :string, null: false
      add :display_name, :string, null: false
      # bio aceita até 300 caracteres (string do Ecto = varchar(255))
      add :bio, :text, null: false, default: ""
      add :password_hash, :string, null: false

      timestamps(type: :utc_datetime)
    end

    # O e-mail é gravado em minúsculas (ver User.registration_changeset).
    # Nome padrão: users_email_index
    create unique_index(:users, [:email])

    # Username único sem diferenciar maiúsculas. O nome precisa ser este:
    # o changeset usa name: :users_username_lower_index.
    create unique_index(:users, ["lower(username)"], name: :users_username_lower_index)
  end
end
