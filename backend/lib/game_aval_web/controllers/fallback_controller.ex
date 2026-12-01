defmodule GameAvalWeb.FallbackController do
  @moduledoc """
  Traduz `{:error, ...}` devolvido pelos contexts em respostas JSON de erro.
  Cada controller declara `action_fallback GameAvalWeb.FallbackController`.

  Retornos aceitos dos contexts/controllers:

      {:error, %Ecto.Changeset{}}            -> 422 validation_failed (com fields)
      {:error, {:unprocessable, "mensagem"}} -> 422 validation_failed (regra de negócio)
      {:error, {:not_found, "Game not found."}} / {:error, :not_found} -> 404
      {:error, {:bad_request, "mensagem"}} / {:error, :bad_request}    -> 400
      {:error, :unauthenticated}             -> 401
      {:error, :invalid_credentials}         -> 401
      {:error, :forbidden}                   -> 403
  """
  use GameAvalWeb, :controller

  alias GameAvalWeb.ErrorJSON

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    # Ecto guarda os erros do mais recente para o mais antigo: invertemos.
    errors = Enum.reverse(changeset.errors)

    fields =
      Enum.reduce(errors, %{}, fn {field, {message, _opts}}, acc ->
        Map.put_new(acc, camelize(field), message)
      end)

    [{_field, {message, _opts}} | _] = errors

    ErrorJSON.send_error(conn, :validation_failed, message, fields)
  end

  def call(conn, {:error, {:unprocessable, message}}),
    do: ErrorJSON.send_error(conn, :validation_failed, message)

  def call(conn, {:error, {:not_found, message}}),
    do: ErrorJSON.send_error(conn, :not_found, message)

  def call(conn, {:error, :not_found}),
    do: ErrorJSON.send_error(conn, :not_found, "Not found.")

  def call(conn, {:error, {:bad_request, message}}),
    do: ErrorJSON.send_error(conn, :bad_request, message)

  def call(conn, {:error, :bad_request}),
    do: ErrorJSON.send_error(conn, :bad_request, "Invalid JSON or parameter.")

  def call(conn, {:error, :unauthenticated}),
    do: ErrorJSON.send_error(conn, :unauthenticated, "You need to log in.")

  def call(conn, {:error, :invalid_credentials}),
    do: ErrorJSON.send_error(conn, :invalid_credentials, "Invalid email or password.")

  def call(conn, {:error, :forbidden}),
    do: ErrorJSON.send_error(conn, :forbidden, "Forbidden.")

  # display_name -> displayName (o JSON da API usa camelCase)
  defp camelize(field) do
    [first | rest] = field |> to_string() |> String.split("_")
    Enum.join([first | Enum.map(rest, &String.capitalize/1)])
  end
end
