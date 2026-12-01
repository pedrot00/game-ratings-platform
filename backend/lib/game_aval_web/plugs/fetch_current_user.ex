defmodule GameAvalWeb.Plugs.FetchCurrentUser do
  @moduledoc """
  Lê o user_id da sessão e carrega o usuário em `conn.assigns.current_user`
  (nil para visitante). Depende de `GameAval.Accounts.get_user/1` (passo 2).
  """
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    user =
      case get_session(conn, :user_id) do
        nil -> nil
        user_id -> GameAval.Accounts.get_user(user_id)
      end

    assign(conn, :current_user, user)
  end
end
