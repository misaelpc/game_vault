defmodule Mix.Tasks.GameVault.SetupQuickbi do
  @shortdoc "Create quickbi_reader user with SELECT only on SQL views"
  @moduledoc """
  Creates a read-only TiDB user for Quick BI with SELECT only on views.
  Never grant on raw tables - tenant isolation is enforced via schema-scoped views.

  ## Usage

      mix game_vault.setup_quickbi

  ## Requirements

  - TIDB_CLUSTER_PREFIX (TiDB Cloud Starter)
  - TIDB_QUICKBI_PASSWORD - password for quickbi_reader
  - Provisioned tenants with views

  ## Manual step

  Add Quick BI egress IP addresses to TiDB Cloud's IP access list (allowlist).
  """

  use Mix.Task

  @tenants ~w(store_alpha store_beta store_gamma store_delta store_epsilon store_zeta)
  @views ~w(sales_by_genre top_titles_this_week daily_revenue)

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")

    prefix = System.get_env("TIDB_CLUSTER_PREFIX")
    password = System.get_env("TIDB_QUICKBI_PASSWORD")

    if is_nil(prefix) or prefix == "" do
      Mix.raise("TIDB_CLUSTER_PREFIX is required for TiDB Cloud Starter")
    end

    if is_nil(password) or password == "" do
      Mix.raise("TIDB_QUICKBI_PASSWORD is required")
    end

    user = "#{prefix}.quickbi_reader"
    escaped_password = String.replace(password, "'", "''")

    Mix.shell().info("Creating Quick BI reader user: #{user}")

    GameVault.Repo.query(
      "CREATE USER IF NOT EXISTS '#{user}'@'%' IDENTIFIED BY '#{escaped_password}'"
    )

    for tenant <- @tenants do
      for view <- @views do
        sql = "GRANT SELECT ON #{tenant}.#{view} TO '#{user}'@'%'"

        case GameVault.Repo.query(sql) do
          {:ok, _} ->
            Mix.shell().info("  Granted SELECT on #{tenant}.#{view}")

          {:error, %{mysql: %{code: 1146}}} ->
            # Table/view doesn't exist (tenant not provisioned)
            :ok

          {:error, reason} ->
            Mix.shell().error("  Failed #{tenant}.#{view}: #{inspect(reason)}")
        end
      end
    end

    Mix.shell().info("")
    Mix.shell().info("Quick BI setup complete. Add Quick BI IPs to TiDB Cloud allowlist.")
  end
end
