defmodule GameAvalWeb.PageController do
  use GameAvalWeb, :controller

  alias GameAvalWeb.{ErrorJSON, Frontend}

  # "/" leva para a página inicial do frontend.
  def home(conn, _params), do: redirect(conn, to: "/Pages/mainPage.html")

  # Qualquer GET que não achou rota nem arquivo cai aqui (última rota do router).
  # /api/... continua respondendo JSON; o resto mostra a página "não encontrada" do site.
  def not_found(conn, %{"path" => ["api" | _]}),
    do: ErrorJSON.send_error(conn, :not_found, "Not found.")

  def not_found(conn, _params) do
    conn
    |> put_resp_content_type("text/html")
    |> send_file(404, Frontend.path("Pages/notFoundPage.html"))
  end
end
