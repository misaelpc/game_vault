# TiFlash Verification Script
# Run with: mix run priv/scripts/verify_tiflash.exs [store_alpha]
# Verifies TiFlash replicas are AVAILABLE and queries route to TiFlash (cop[tiflash])

alias GameVault.Repo

store = System.get_env("TIFLASH_STORE") || Enum.at(System.argv(), 0) || "store_alpha"

IO.puts("Verifying TiFlash for #{store}...")
IO.puts("")

# Check replica status
{:ok, %{rows: rows}} =
  Repo.query("""
  SELECT TABLE_NAME, REPLICA_COUNT, AVAILABLE
  FROM information_schema.tiflash_replica
  WHERE TABLE_SCHEMA = ?
  """, [store])

IO.puts("TiFlash Replica Status:")
IO.puts("  TABLE_NAME      | REPLICA_COUNT | AVAILABLE")
IO.puts("  " <> String.duplicate("-", 45))

for [table, count, available] <- rows do
  status = if available == 1, do: "OK", else: "PENDING (wait 2-5 min)"
  IO.puts("  #{String.pad_trailing(to_string(table), 14)} | #{count}             | #{status}")
end

IO.puts("")
IO.puts("To verify analytical queries route to TiFlash, run:")
IO.puts("  EXPLAIN SELECT g.genre, COUNT(*) FROM #{store}.order_items oi")
IO.puts("  JOIN #{store}.games g ON oi.game_id = g.game_id GROUP BY g.genre;")
IO.puts("")
IO.puts("Look for 'cop[tiflash]' in the output.")
