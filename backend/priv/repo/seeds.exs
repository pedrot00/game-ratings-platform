# Seeds: rode com `mix run priv/repo/seeds.exs` (ou `mix ecto.setup` / `mix ecto.reset`).
#
#   - Catálogo (14 jogos): sempre. Pode rodar de novo sem duplicar.
#   - Dados de demonstração (5 usuários, 20 reviews, 46 curtidas, 10 vínculos de seguir):
#     em desenvolvimento, ou em qualquer ambiente com SEED_DEMO=true; só se ainda não houver
#     usuários. Senha de todos: senha12345. As datas são deslocadas para terminar "ontem".
#
# A lógica fica em lib/game_aval/seeds.ex, para a produção (release, sem Mix) usar a mesma
# coisa por GameAval.Release.seed/0. Os dados vêm de priv/repo/seeds/*.json.

GameAval.Seeds.run(demo: Mix.env() == :dev or System.get_env("SEED_DEMO") == "true")
