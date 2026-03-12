defmodule Mix.Tasks.GameVault.Seed do
  @shortdoc "Seed all tenant databases with games, customers, and orders"
  @moduledoc """
  Populates each tenant with:
  - 100+ games across 6 genres (Action, RPG, Strategy, Sports, Indie, Horror)
  - 50+ customers
  - 200+ orders with varied purchase patterns

  ## Usage

      mix game_vault.seed

  ## Requirements

  - Provisioned tenant databases (run mix game_vault.provision first)
  - Database connection configured via TIDB_* env vars or config
  """

  use Mix.Task

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")
    Code.eval_file("priv/scripts/seed_tenants.exs")
  end
end
