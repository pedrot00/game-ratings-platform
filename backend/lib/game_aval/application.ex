defmodule GameAval.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      GameAvalWeb.Telemetry,
      GameAval.Repo,
      {DNSCluster, query: Application.get_env(:game_aval, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: GameAval.PubSub},
      # Start a worker by calling: GameAval.Worker.start_link(arg)
      # {GameAval.Worker, arg},
      # Start to serve requests, typically the last entry
      GameAvalWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: GameAval.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    GameAvalWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
