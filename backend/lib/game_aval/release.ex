defmodule GameAval.Release do
  @moduledoc """
  Tarefas de banco para produção, onde o Mix não existe (release).
  Chamadas por rel/overlays/bin/server antes de ligar o site:

      bin/game_aval eval GameAval.Release.migrate
      bin/game_aval eval GameAval.Release.seed
  """
  @app :game_aval

  # Cria ou atualiza as tabelas (roda as migrations pendentes).
  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  # Carrega o catálogo de jogos (sem duplicar) e, se SEED_DEMO=true, os dados de demonstração.
  def seed do
    load_app()
    demo? = System.get_env("SEED_DEMO") == "true"
    {:ok, _, _} = Ecto.Migrator.with_repo(GameAval.Repo, fn _repo -> GameAval.Seeds.run(demo: demo?) end)
  end

  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    # Many platforms require SSL when connecting to the database
    Application.ensure_all_started(:ssl)
    Application.ensure_loaded(@app)
  end
end
