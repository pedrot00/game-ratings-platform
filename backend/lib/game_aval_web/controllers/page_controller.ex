defmodule GameAvalWeb.PageController do
  use GameAvalWeb, :controller

  # "/" leva para a página inicial do frontend.
  def home(conn, _params), do: redirect(conn, to: "/Pages/mainPage.html")
end
