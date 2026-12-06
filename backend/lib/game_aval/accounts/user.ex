defmodule GameAval.Accounts.User do
  @moduledoc """
  Schema e validações do usuário (api.md, seções 4 e 5).
  As mensagens de erro já são as que o frontend exibe direto na tela.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "users" do
    field :email, :string
    field :username, :string
    field :display_name, :string
    field :bio, :string, default: ""
    field :password, :string, virtual: true, redact: true
    field :password_hash, :string, redact: true

    # joinedAt = data (UTC) de inserted_at
    timestamps(type: :utc_datetime)
  end

  @doc "Cadastro: displayName, username, email, password."
  def registration_changeset(user, attrs) do
    user
    |> cast(normalize(attrs), [:display_name, :username, :email, :password], empty_values: [])
    |> update_change(:display_name, &trim/1)
    |> update_change(:username, &trim/1)
    |> update_change(:email, &(&1 |> trim() |> downcase()))
    |> validate_display_name()
    |> validate_username()
    |> validate_email()
    |> validate_password()
    |> put_password_hash()
  end

  @doc "Edição de perfil: só displayName e bio."
  def profile_changeset(user, attrs) do
    user
    |> cast(normalize(attrs), [:display_name, :bio], empty_values: [])
    |> update_change(:display_name, &trim/1)
    |> update_change(:bio, fn
      nil -> ""
      bio -> String.trim(bio)
    end)
    |> validate_display_name()
    |> validate_length(:bio, max: 300, message: "Biography cannot exceed 300 characters.")
  end

  # ---- validações ----

  defp validate_display_name(changeset) do
    message = "Display name must be 2–60 characters."

    changeset
    |> validate_required([:display_name], message: message)
    |> validate_length(:display_name, min: 2, max: 60, message: message)
  end

  defp validate_username(changeset) do
    message = "Username must be 3–20 letters, numbers or underscores."

    changeset
    |> validate_required([:username], message: message)
    |> validate_format(:username, ~r/^[A-Za-z0-9_]{3,20}$/, message: message)
    # Índice único em lower(username): ver migration (passo 7), name: :users_username_lower_index
    |> unique_constraint(:username,
      name: :users_username_lower_index,
      message: "Username is already taken."
    )
  end

  defp validate_email(changeset) do
    message = "Enter a valid email address."

    changeset
    |> validate_required([:email], message: message)
    |> validate_format(:email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/, message: message)
    |> validate_length(:email, max: 160, message: message)
    |> unique_constraint(:email, message: "Email is already registered.")
  end

  defp validate_password(changeset) do
    changeset
    |> validate_required([:password], message: "Password must be at least 8 characters.")
    |> validate_length(:password, min: 8, message: "Password must be at least 8 characters.")
    # limite de 72 bytes definido no api.md
    |> validate_length(:password,
      max: 72,
      count: :bytes,
      message: "Password cannot exceed 72 characters."
    )
  end

  defp put_password_hash(%Ecto.Changeset{valid?: true, changes: %{password: password}} = cs) do
    cs
    |> put_change(:password_hash, Pbkdf2.hash_pwd_salt(password))
    |> delete_change(:password)
  end

  defp put_password_hash(changeset), do: changeset

  # ---- auxiliares ----

  # O JSON usa camelCase; o schema usa snake_case.
  # Valor que não é texto (ex.: displayName: 123) vira nil e cai na mensagem do campo
  # ("Display name must be 2–60 characters."), em vez do genérico "is invalid" do Ecto.
  @text_fields ~w(display_name username email password bio)

  defp normalize(attrs) when is_map(attrs) do
    Map.new(attrs, fn {key, value} ->
      key = if key == "displayName", do: "display_name", else: key
      value = if key in @text_fields and not is_binary(value), do: nil, else: value
      {key, value}
    end)
  end

  defp trim(value) when is_binary(value), do: String.trim(value)
  defp trim(value), do: value

  defp downcase(value) when is_binary(value), do: String.downcase(value)
  defp downcase(value), do: value
end
