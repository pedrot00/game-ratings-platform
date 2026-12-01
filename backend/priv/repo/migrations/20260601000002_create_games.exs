defmodule GameAval.Repo.Migrations.CreateGames do
  use Ecto.Migration

  # Catálogo somente leitura, carregado por seed. O id é o slug (ex.: "rdr2").
  # `image` guarda só o nome do arquivo (ex.: "elden-ring.jpg").
  def change do
    create table(:games, primary_key: false) do
      add :id, :string, primary_key: true
      add :title, :string, null: false
      add :description, :text
      add :developer, :string
      add :publisher, :string
      add :release_date, :date
      add :genres, {:array, :string}, null: false, default: []
      add :platforms, {:array, :string}, null: false, default: []
      add :themes, {:array, :string}, null: false, default: []
      add :image, :string, null: false
    end
  end
end
