-- Online Schema Change Demo (M4)
-- Add a column while another tenant is actively receiving writes.
-- Demonstrates zero-downtime DDL in TiDB.

-- 1. Start the application write stream to store_alpha (e.g. POST /api/store_alpha/purchase)
-- 2. Run this ALTER while writes continue:
ALTER TABLE store_alpha.orders ADD COLUMN discount_pct DECIMAL(5,2) DEFAULT 0.00;

-- 3. Verify:
--    - Write stream continues uninterrupted
--    - Existing rows have discount_pct = 0.00 (default)
--    - New rows can use the column
-- SELECT order_id, total_amount, discount_pct FROM store_alpha.orders LIMIT 5;
