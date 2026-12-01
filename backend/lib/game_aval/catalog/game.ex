defmodule GameAval.Catalog.Game do
  @moduledoc """
  Jogo do catálogo (api.md, seção 5). Somente leitura: carregado por seed.
  O id é o slug (ex.: "rdr2"). `image` guarda só o nome do arquivo.
  """
  use Ecto.Schema

  @primary_key {:id, :string, autogenerate: false}
  schema "games" do
    field :title, :string
    field :description, :string
    field :developer, :string
    field :publisher, :string
    field :release_date, :date
    field :genres, {:array, :string}, default: []
    field :platforms, {:array, :string}, default: []
    field :themes, {:array, :string}, default: []
    field :image, :string

    # Calculados a partir das reviews (não existem na tabela).
    field :rating_average, :float, virtual: true
    field :rating_count, :integer, virtual: true, default: 0
  end
end
