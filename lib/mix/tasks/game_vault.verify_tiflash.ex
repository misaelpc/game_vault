defmodule Mix.Tasks.GameVault.VerifyTiflash do
  @shortdoc "Verify TiFlash replicas are available for a tenant"
  @moduledoc """
  Checks TiFlash replica status and provides EXPLAIN instructions.

  ## Usage

      mix game_vault.verify_tiflash              # Uses store_alpha
      mix game_vault.verify_tiflash store_beta    # Check specific tenant

  ## Requirements

  - Provisioned tenant with TiFlash (ALTER TABLE ... SET TIFLASH REPLICA 1)
  - Wait 2-5 minutes after provisioning for AVAILABLE = 1
  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    store = List.first(args) || "store_alpha"

    IO.puts("Verifying TiFlash for #{store}...")
    IO.puts("")

    case GameVault.Repo.query(
           """
           SELECT TABLE_NAME, REPLICA_COUNT, AVAILABLE
           FROM information_schema.tiflash_replica
           WHERE TABLE_SCHEMA = ?
           """,
           [store]
         ) do
      {:ok, %{rows: rows}} ->
        IO.puts("TiFlash Replica Status:")
        IO.puts("  TABLE_NAME      | REPLICA_COUNT | AVAILABLE")
        IO.puts("  " <> String.duplicate("-", 45))

        for [table, count, available] <- rows do
          status = if available == 1, do: "OK", else: "PENDING (wait 2-5 min)"

          IO.puts(
            "  #{String.pad_trailing(to_string(table), 14)} | #{count}             | #{status}"
          )
        end

        IO.puts("")
        IO.puts("To verify analytical queries route to TiFlash, run:")
        IO.puts("  EXPLAIN SELECT g.genre, COUNT(*) FROM #{store}.order_items oi")
        IO.puts("  JOIN #{store}.games g ON oi.game_id = g.game_id GROUP BY g.genre;")
        IO.puts("")
        IO.puts("Look for 'cop[tiflash]' in the output.")

      {:error, reason} ->
        Mix.raise("Failed to query TiFlash status: #{inspect(reason)}")
    end
  end
end
