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

  # Cabeçalhos de segurança em todas as respostas (páginas, arquivos e API):
  # impedem que outro site exiba o GameAval.io dentro de um <iframe> (clickjacking),
  # que o navegador "adivinhe" o tipo de um arquivo e limitam o Referer enviado.
  plug :put_security_headers

  # Serve o frontend na mesma origem da API (ver GameAvalWeb.Frontend: pasta frontend/ em
  # desenvolvimento, priv/frontend na release de produção).
  # Ex.: /Pages/mainPage.html, /Scripts/mainPage.js, /assets/images/elden-ring.jpg
  plug Plug.Static,
    at: "/",
    from: GameAvalWeb.Frontend.static_from(),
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

  defp put_security_headers(conn, _opts), do: Phoenix.Controller.put_secure_browser_headers(conn)
end
