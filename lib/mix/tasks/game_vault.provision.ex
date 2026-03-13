defmodule Mix.Tasks.GameVault.Provision do
  @shortdoc "Provision one or all tenant databases in TiDB"
  @moduledoc """
  Provisions tenant databases with tables, TiFlash replicas, and views.

  ## Usage

      mix game_vault.provision              # Provisions all 5 default tenants
      mix game_vault.provision store_zeta   # Provisions a single tenant (e.g. 6th for demo)

  ## Requirements

  - TIDB_HOST, TIDB_USER, TIDB_PASSWORD (and TIDB_PORT if not 4000)
  - Database user must have CREATE DATABASE, CREATE TABLE, ALTER, CREATE VIEW privileges

  ## RBAC (optional)

  Set TIDB_CLUSTER_PREFIX and TIDB_TENANT_PASSWORD to create per-tenant users.
  On TiDB Cloud Starter, usernames require the cluster prefix.
  """

  use Mix.Task

  @default_tenants ~w(store_alpha store_beta store_gamma store_delta store_epsilon)

  @statements [
    "CREATE DATABASE IF NOT EXISTS {db_name}",
    """
    CREATE TABLE IF NOT EXISTS {db_name}.games (
      game_id BIGINT PRIMARY KEY AUTO_RANDOM,
      title VARCHAR(255) NOT NULL,
      genre VARCHAR(64) NOT NULL,
      platform VARCHAR(64) NOT NULL,
      price DECIMAL(10,2) NOT NULL,
      release_date DATE,
      stock INT DEFAULT 0,
      inserted_at DATETIME,
      updated_at DATETIME
    )
    """,
    """
    CREATE TABLE IF NOT EXISTS {db_name}.customers (
      customer_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      name VARCHAR(255) NOT NULL,
      email VARCHAR(255) NOT NULL,
      registered_at DATETIME,
      last_active DATETIME,
      inserted_at DATETIME,
      updated_at DATETIME
    )
    """,
    """
    CREATE TABLE IF NOT EXISTS {db_name}.orders (
      order_id BIGINT PRIMARY KEY AUTO_RANDOM,
      customer_id BIGINT NOT NULL,
      total_amount DECIMAL(12,2) NOT NULL,
      status VARCHAR(32) DEFAULT 'completed',
      ordered_at DATETIME NOT NULL,
      inserted_at DATETIME,
      updated_at DATETIME,
      INDEX idx_customer_id (customer_id),
      INDEX idx_ordered_at (ordered_at)
    )
    """,
    """
    CREATE TABLE IF NOT EXISTS {db_name}.order_items (
      item_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      order_id BIGINT NOT NULL,
      game_id BIGINT NOT NULL,
      quantity INT NOT NULL,
      unit_price DECIMAL(10,2) NOT NULL,
      inserted_at DATETIME,
      updated_at DATETIME,
      INDEX idx_order_id (order_id),
      INDEX idx_game_id (game_id)
    )
    """,
    """
    CREATE TABLE IF NOT EXISTS {db_name}.recommendations (
      rec_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      customer_id BIGINT NOT NULL,
      game_ids JSON,
      qwen_reasoning TEXT,
      generated_at DATETIME NOT NULL,
      inserted_at DATETIME,
      updated_at DATETIME,
      INDEX idx_customer_id (customer_id)
    )
    """,
    "ALTER TABLE {db_name}.games SET TIFLASH REPLICA 1",
    "ALTER TABLE {db_name}.orders SET TIFLASH REPLICA 1",
    "ALTER TABLE {db_name}.order_items SET TIFLASH REPLICA 1",
    """
    CREATE OR REPLACE VIEW {db_name}.sales_by_genre AS
    SELECT g.genre, COUNT(oi.item_id) AS units_sold,
           SUM(oi.unit_price * oi.quantity) AS revenue
    FROM {db_name}.order_items oi JOIN {db_name}.games g ON oi.game_id = g.game_id
    GROUP BY g.genre
    """,
    """
    CREATE OR REPLACE VIEW {db_name}.top_titles_this_week AS
    SELECT g.title, g.genre, COUNT(*) AS purchases
    FROM {db_name}.orders o JOIN {db_name}.order_items oi ON o.order_id = oi.order_id
    JOIN {db_name}.games g ON oi.game_id = g.game_id
    WHERE o.ordered_at >= NOW() - INTERVAL 7 DAY
    GROUP BY g.title, g.genre ORDER BY purchases DESC LIMIT 10
    """,
    """
    CREATE OR REPLACE VIEW {db_name}.daily_revenue AS
    SELECT DATE(o.ordered_at) AS sale_date, SUM(o.total_amount) AS revenue
    FROM {db_name}.orders o GROUP BY DATE(o.ordered_at) ORDER BY sale_date
    """
  ]

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    tenants =
      case args do
        [] ->
          ensure_platform_db()
          @default_tenants

        [name | _] ->
          [name]
      end

    for tenant <- tenants do
      provision_tenant(tenant)
    end

    Mix.shell().info("Provisioned #{length(tenants)} tenant(s): #{inspect(tenants)}")
  end

  defp ensure_platform_db do
    GameVault.Repo.query("CREATE DATABASE IF NOT EXISTS platform")
    Mix.shell().info("Ensured platform database exists")
  end

  defp provision_tenant(db_name) do
    Mix.shell().info("Provisioning #{db_name}...")

    for stmt <- @statements do
      sql = String.replace(stmt, "{db_name}", db_name) |> String.trim()

      case GameVault.Repo.query(sql) do
        {:ok, _} ->
          :ok

        {:error, %{mysql: %{code: 1050}}} ->
          # Table already exists
          :ok

        {:error, %{mysql: %{code: 1105}} = err} ->
          # TiFlash not available (e.g. local Docker has no TiFlash nodes)
          if String.contains?(sql, "TIFLASH") do
            Mix.shell().info("  Skipping TiFlash (not available in local Docker)")
          else
            Mix.raise("Failed to execute SQL: #{inspect(err)}\nSQL: #{sql}")
          end

        {:error, reason} ->
          Mix.raise("Failed to execute SQL: #{inspect(reason)}\nSQL: #{sql}")
      end
    end

    create_tenant_user(db_name)
  end

  defp create_tenant_user(db_name) do
    prefix = System.get_env("TIDB_CLUSTER_PREFIX")
    password = System.get_env("TIDB_TENANT_PASSWORD")

    if prefix && password do
      user = "#{prefix}.user_#{db_name}"

      create_user =
        "CREATE USER IF NOT EXISTS '#{user}'@'%' IDENTIFIED BY '#{String.replace(password, "'", "''")}'"

      grant = "GRANT SELECT, INSERT, UPDATE, DELETE ON #{db_name}.* TO '#{user}'@'%'"

      GameVault.Repo.query(create_user)
      GameVault.Repo.query(grant)
      Mix.shell().info("  Created RBAC user #{user}")
    end
  end
end
