defmodule GameAvalWeb.Plugs.RequireFetchHeader do
  @moduledoc """
  Proteção contra CSRF: POST/PUT/PATCH/DELETE precisam do header
  `X-Requested-With: fetch`. Sem ele, 403 forbidden.
  """
  import Plug.Conn

  alias GameAvalWeb.ErrorJSON

  @unsafe_methods ~w(POST PUT PATCH DELETE)

  def init(opts), do: opts

  def call(%Plug.Conn{method: method} = conn, _opts) when method in @unsafe_methods do
    case get_req_header(conn, "x-requested-with") do
      ["fetch"] ->
        conn

      _ ->
        conn
        |> ErrorJSON.send_error(:forbidden, "Missing X-Requested-With header.")
        |> halt()
    end
  end

  def call(conn, _opts), do: conn
end
