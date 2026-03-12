import Config

# Configure your database (TiDB/MySQL)
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
# For local MySQL: use root with empty password, or set TIDB_* env vars
config :game_vault, GameVault.Repo,
  username: System.get_env("TIDB_USER") || "root",
  password: System.get_env("TIDB_PASSWORD") || "",
  hostname: System.get_env("TIDB_HOST") || "localhost",
  port: String.to_integer(System.get_env("TIDB_PORT") || "3306"),
  database: "game_vault_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :game_vault, GameVaultWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "BeD8QYEO/i7lmp5lae+Ai5ZwsEoNx1Q39fZYOE5ZZu95BJfw8UJCbl+hmnlegqjh",
  server: false

# In test we don't send emails
config :game_vault, GameVault.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true
