defmodule GameAval.Reviews.Review do
  @moduledoc """
  Review de um jogo (api.md, seções 2, 4 e 5).
  No máximo uma por (user_id, game_id). As mensagens de erro são as que o frontend exibe.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias GameAval.Accounts.User
  alias GameAval.Catalog.Game

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "reviews" do
    field :rating, :integer
    field :title, :string
    field :body, :string

    belongs_to :user, User
    belongs_to :game, Game, type: :string

    # Preenchidos pelo contexto Reviews (não existem na tabela).
    field :like_count, :integer, virtual: true, default: 0
    field :liked_by_me, :boolean, virtual: true, default: false

    # Na criação inserted_at e updated_at saem com o mesmo valor (o frontend usa isso
    # para mostrar "Edited review").
    timestamps(type: :utc_datetime)
  end

  @rating_message "Choose a rating from 1 to 5."
  @title_message "Title must be 3–90 characters."
  @body_message "Review must be 20–2500 characters."

  @doc "Aceita só rating, title e body (o autor e o jogo nunca vêm do corpo)."
  def changeset(review, attrs) do
    review
    |> cast(normalize(attrs), [:rating, :title, :body], empty_values: [])
    |> update_change(:title, &trim/1)
    |> update_change(:body, &trim/1)
    |> validate_required([:rating], message: @rating_message)
    |> validate_number(:rating,
      greater_than_or_equal_to: 1,
      less_than_or_equal_to: 5,
      message: @rating_message
    )
    |> validate_required([:title], message: @title_message)
    |> validate_length(:title, min: 3, max: 90, message: @title_message)
    |> validate_required([:body], message: @body_message)
    |> validate_length(:body, min: 20, max: 2500, message: @body_message)
    # Índice único (user_id, game_id): ver migration (passo 7), name: :reviews_user_id_game_id_index
    |> unique_constraint(:user_id,
      name: :reviews_user_id_game_id_index,
      message: "You already reviewed this game."
    )
    |> check_constraint(:rating, name: :reviews_rating_between_1_and_5, message: @rating_message)
  end

  # Valores com tipo errado viram nil, e aí cai na mensagem de "obrigatório" do campo.
  defp normalize(attrs) do
    %{
      "rating" => to_rating(attrs["rating"]),
      "title" => to_text(attrs["title"]),
      "body" => to_text(attrs["body"])
    }
  end

  defp to_rating(value) when is_integer(value), do: value
  defp to_rating(value) when is_float(value) and value == trunc(value), do: trunc(value)

  defp to_rating(value) when is_binary(value) do
    case Integer.parse(String.trim(value)) do
      {n, ""} -> n
      _ -> nil
    end
  end

  defp to_rating(_value), do: nil

  defp to_text(value) when is_binary(value), do: value
  defp to_text(_value), do: nil

  defp trim(value) when is_binary(value), do: String.trim(value)
  defp trim(value), do: value
end
