defmodule GameAval.Accounts do
  @moduledoc """
  Contexto de contas (a "service" desta parte): cadastro, login e perfil.
  Os controllers só chamam estas funções e devolvem o resultado.
  """
  alias GameAval.Repo
  alias GameAval.Accounts.User

  @doc "Busca usuário por id. Devolve nil se não existir ou se o id não for UUID válido."
  def get_user(id) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} -> Repo.get(User, uuid)
      :error -> nil
    end
  end

  @doc "Cria a conta. Devolve {:ok, user} ou {:error, changeset}."
  def register_user(attrs) do
    %User{}
    |> User.registration_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Confere e-mail e senha. Devolve {:ok, user} ou {:error, :invalid_credentials}
  (nunca diz qual dos dois estava errado).
  """
  def authenticate(email, password) when is_binary(email) and is_binary(password) do
    user = Repo.get_by(User, email: email |> String.trim() |> String.downcase())

    cond do
      user && Pbkdf2.verify_pass(password, user.password_hash) ->
        {:ok, user}

      user ->
        {:error, :invalid_credentials}

      true ->
        # gasta o mesmo tempo de um login real (evita descobrir e-mails pelo tempo de resposta)
        Pbkdf2.no_user_verify()
        {:error, :invalid_credentials}
    end
  end

  def authenticate(_email, _password), do: {:error, :invalid_credentials}

  @doc "Atualiza displayName e bio. Devolve {:ok, user} ou {:error, changeset}."
  def update_profile(%User{} = user, attrs) do
    user
    |> User.profile_changeset(attrs)
    |> Repo.update()
  end
end
