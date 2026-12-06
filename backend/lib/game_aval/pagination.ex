defmodule GameAval.Pagination do
  @moduledoc """
  Leitura de `limit` e `offset` da query string (api.md, seção 1 "Paginação").

  - `limit` ausente  -> usa o padrão informado (50 se nada for dito; `nil` = sem limite)
  - `limit` acima de 100 -> vira 100
  - `limit` ou `offset` que não sejam inteiros válidos -> 400 bad_request
  - `offset` acima de 1 bilhão -> 400 bad_request (números gigantes nem cabem no tipo
    inteiro do PostgreSQL e derrubariam a consulta com erro 500)
  """
  import Ecto.Query, only: [limit: 2, offset: 2]

  @max_limit 100
  @max_offset 1_000_000_000

  @doc "Devolve {:ok, limit, offset} ou {:error, {:bad_request, mensagem}}."
  def parse(params, opts \\ []) do
    default = Keyword.get(opts, :default_limit, 50)

    with {:ok, lim} <- parse_limit(params["limit"], default),
         {:ok, off} <- parse_offset(params["offset"]) do
      {:ok, lim, off}
    end
  end

  @doc "Aplica limit/offset na query. `lim` nil = só offset."
  def paginate(query, nil, off), do: offset(query, ^off)
  def paginate(query, lim, off), do: query |> limit(^lim) |> offset(^off)

  defp parse_limit(nil, default), do: {:ok, default}

  defp parse_limit(value, _default) do
    case to_int(value) do
      {:ok, n} when n >= 1 -> {:ok, min(n, @max_limit)}
      _ -> {:error, {:bad_request, "Invalid limit."}}
    end
  end

  defp parse_offset(nil), do: {:ok, 0}

  defp parse_offset(value) do
    case to_int(value) do
      {:ok, n} when n >= 0 and n <= @max_offset -> {:ok, n}
      _ -> {:error, {:bad_request, "Invalid offset."}}
    end
  end

  defp to_int(value) when is_integer(value), do: {:ok, value}

  defp to_int(value) when is_binary(value) do
    case Integer.parse(value) do
      {n, ""} -> {:ok, n}
      _ -> :error
    end
  end

  defp to_int(_value), do: :error
end
