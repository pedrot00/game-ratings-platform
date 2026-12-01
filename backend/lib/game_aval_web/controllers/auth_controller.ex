defmodule GameAvalWeb.AuthController do
  use GameAvalWeb, :controller

  alias GameAval.Accounts
  alias GameAvalWeb.UserJSON

  action_fallback GameAvalWeb.FallbackController

  # POST /api/auth/register -> 201 {user: Me} (já inicia a sessão)
  def register(conn, params) do
    with {:ok, user} <- Accounts.register_user(params) do
      conn
      |> start_session(user)
      |> put_status(:created)
      |> json(%{user: UserJSON.me(user)})
    end
  end

  # POST /api/auth/login -> 200 {user: Me} | 401 invalid_credentials
  def login(conn, params) do
    with {:ok, user} <- Accounts.authenticate(params["email"], params["password"]) do
      conn
      |> start_session(user)
      |> json(%{user: UserJSON.me(user)})
    end
  end

  # POST /api/auth/logout -> 204 (idempotente: também funciona sem sessão)
  def logout(conn, _params) do
    conn
    |> configure_session(drop: true)
    |> send_resp(:no_content, "")
  end

  # Limpa qualquer sessão anterior (evita session fixation) e guarda só o user_id.
  defp start_session(conn, user) do
    conn
    |> configure_session(renew: true)
    |> clear_session()
    |> put_session(:user_id, user.id)
  end
end
