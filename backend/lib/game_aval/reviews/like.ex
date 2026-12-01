defmodule GameAval.Reviews.Like do
  @moduledoc """
  Curtida de uma review. Chave primária composta (review_id, user_id): uma curtida por par.
  Descurtir apaga a linha. `inserted_at` guarda a data da curtida (usada na comunidade).
  """
  use Ecto.Schema

  alias GameAval.Accounts.User
  alias GameAval.Reviews.Review

  @primary_key false
  @foreign_key_type :binary_id
  schema "likes" do
    belongs_to :review, Review, primary_key: true
    belongs_to :user, User, primary_key: true

    timestamps(type: :utc_datetime, updated_at: false)
  end
end
