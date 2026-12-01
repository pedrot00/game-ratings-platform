defmodule GameAval.Social.Follow do
  @moduledoc """
  Vínculo de seguir. Chave primária composta (follower_id, followee_id).
  Deixar de seguir apaga a linha. A migration (passo 7) tem
  `check follower_id <> followee_id`; a regra também é validada no contexto Social.
  """
  use Ecto.Schema

  alias GameAval.Accounts.User

  @primary_key false
  @foreign_key_type :binary_id
  schema "follows" do
    belongs_to :follower, User, primary_key: true
    belongs_to :followee, User, primary_key: true

    timestamps(type: :utc_datetime, updated_at: false)
  end
end
