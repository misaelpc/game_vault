defmodule GameVault.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      GameVaultWeb.Telemetry,
      GameVault.Repo,
      {DNSCluster, query: Application.get_env(:game_vault, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: GameVault.PubSub},
      # Start a worker by calling: GameVault.Worker.start_link(arg)
      # {GameVault.Worker, arg},
      # Start to serve requests, typically the last entry
      GameVaultWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: GameVault.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    GameVaultWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
