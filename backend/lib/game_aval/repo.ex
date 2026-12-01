defmodule GameAval.Repo do
  use Ecto.Repo,
    otp_app: :game_aval,
    adapter: Ecto.Adapters.Postgres
end
