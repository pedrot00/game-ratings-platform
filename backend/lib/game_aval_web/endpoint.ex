defmodule GameAvalWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :game_aval

  # Cookie de sessão: assinado + criptografado, HttpOnly, SameSite=Lax,
  # validade de 7 dias. Guarda apenas o user_id (ver api.md, seção 1).
  @session_options [
    store: :cookie,
    key: "_game_aval_key",
    signing_salt: "gameaval-signing-salt",
    encryption_salt: "gameaval-encryption-salt",
    same_site: "Lax",
    http_only: true,
    secure: Mix.env() == :prod,
    max_age: 7 * 24 * 60 * 60
  ]

  # Serve o frontend (pasta frontend/, irmã de backend/) na mesma origem da API.
  # __DIR__ = backend/lib/game_aval_web, então ../../../frontend = <raiz do repo>/frontend
  # (não depende de onde o `mix` foi executado).
  # Ex.: /Pages/mainPage.html, /Scripts/mainPage.js, /assets/images/elden-ring.jpg
  # Em produção (release no Render) a pasta do repo não existe: o build.sh copia o frontend
  # para priv/frontend, que vai dentro da release.
  @frontend_dir if Mix.env() == :prod,
                  do: {:game_aval, "priv/frontend"},
                  else: Path.expand("../../../frontend", __DIR__)

  plug Plug.Static,
    at: "/",
    from: @frontend_dir,
    only: ~w(Pages Scripts Style assets)

  # Recarrega o código em desenvolvimento (só existe quando code_reloader: true no dev.exs).
  if code_reloading? do
    plug Phoenix.CodeReloader
    plug Phoenix.Ecto.CheckRepoStatus, otp_app: :game_aval
  end

  plug Plug.RequestId

  plug Plug.Parsers,
    parsers: [:urlencoded, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug Plug.Head
  plug Plug.Session, @session_options
  plug GameAvalWeb.Router
end
