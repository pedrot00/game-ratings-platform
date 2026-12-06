defmodule GameAvalWeb.Frontend do
  @moduledoc """
  Onde ficam os arquivos do frontend (HTML/CSS/JS).

    * Desenvolvimento e teste: na pasta `frontend/` do repositório (irmã de `backend/`).
      `__DIR__` = backend/lib/game_aval_web, então ../../../frontend = <raiz do repo>/frontend.
    * Produção (release no Render): a pasta do repositório não existe; o `build.sh` copia o
      frontend para `priv/frontend`, que vai dentro da release.

  Usado pelo `Plug.Static` do endpoint e pela página 404 (`PageController.not_found/2`).
  """

  @prod Mix.env() == :prod

  @doc "Valor de `from:` do Plug.Static (calculado na compilação)."
  def static_from do
    if @prod, do: {:game_aval, "priv/frontend"}, else: Path.expand("../../../frontend", __DIR__)
  end

  @doc "Caminho absoluto de um arquivo do frontend, ex.: path(\"Pages/notFoundPage.html\")."
  def path(relative) do
    root =
      case static_from() do
        {app, dir} -> Application.app_dir(app, dir)
        dir -> dir
      end

    Path.join(root, relative)
  end
end
