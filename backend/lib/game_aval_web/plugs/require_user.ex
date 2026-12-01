defmodule GameAvalWeb.Plugs.RequireUser do
  @moduledoc "Exige sessão válida; senão 401 unauthenticated."
  import Plug.Conn

  alias GameAvalWeb.ErrorJSON

  def init(opts), do: opts

  def call(%Plug.Conn{assigns: %{current_user: user}} = conn, _opts) when not is_nil(user), do: conn

  def call(conn, _opts) do
    conn
    |> ErrorJSON.send_error(:unauthenticated, "You need to log in.")
    |> halt()
  end
end
