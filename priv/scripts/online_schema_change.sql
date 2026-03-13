-- Online Schema Change Demo (M4)
-- Add a column while another tenant is actively receiving writes.
-- Demonstrates zero-downtime DDL in TiDB.

-- Opción A: Script Elixir automático (recomendado)
-- Terminal 1: mix phx.server
-- Terminal 2: mix run priv/scripts/online_ddl_demo.exs

-- Opción B: Manual
-- 1. Terminal 1: mix phx.server
-- 2. Terminal 2: loop de curl o el script online_ddl_demo.exs
-- 3. Terminal 3: ejecutar este ALTER
ALTER TABLE store_alpha.orders ADD COLUMN discount_pct DECIMAL(5,2) DEFAULT 0.00;

-- 3. Verify:
--    - Write stream continues uninterrupted
--    - Existing rows have discount_pct = 0.00 (default)
--    - New rows can use the column
-- SELECT order_id, total_amount, discount_pct FROM store_alpha.orders LIMIT 5;
