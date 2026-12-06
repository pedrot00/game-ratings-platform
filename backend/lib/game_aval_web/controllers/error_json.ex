defmodule GameAvalWeb.ErrorJSON do
  @moduledoc """
  Formato único de erro da API (api.md, seção 1):

      {"error": {"code": "...", "message": "...", "fields": {...}}}

  `fields` só existe em erros de validação.
  Também é o módulo usado pelo Phoenix em `render_errors` (rota inexistente, JSON inválido, 500).
  """

  @statuses %{
    bad_request: 400,
    unauthenticated: 401,
    invalid_credentials: 401,
    forbidden: 403,
    not_found: 404,
    validation_failed: 422
  }

  def status(code), do: Map.fetch!(@statuses, code)

  def body(code, message, fields \\ nil) do
    error = %{code: Atom.to_string(code), message: message}
    %{error: if(fields, do: Map.put(error, :fields, fields), else: error)}
  end

  # Envia a resposta de erro (usado por plugs e pelo FallbackController).
  def send_error(conn, code, message, fields \\ nil) do
    conn
    |> Plug.Conn.put_status(status(code))
    |> Phoenix.Controller.json(body(code, message, fields))
  end

  # Chamado pelo Phoenix (render_errors).
  def render("400.json", _assigns), do: body(:bad_request, "Invalid JSON or parameter.")
  def render("404.json", _assigns), do: body(:not_found, "Not found.")

  # Outros erros do Phoenix (ex.: 406 quando o cliente não aceita JSON, 500).
  # 4xx usa o nome do status ("not_acceptable"); 5xx é sempre "internal_error".
  def render(template, _assigns) do
    status = template |> String.split(".") |> hd() |> String.to_integer()

    code =
      if status >= 500,
        do: "internal_error",
        else: status |> Plug.Conn.Status.reason_atom() |> Atom.to_string()

    %{error: %{code: code, message: Phoenix.Controller.status_message_from_template(template)}}
  end
end
