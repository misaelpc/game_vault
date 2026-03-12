-- Cross-Schema Execution Plan Binding (TiDB 7.x+)
-- Run after provisioning to bind optimized plans for common analytical queries.
-- The same plan is reused across all tenant schemas for predictable performance.

-- Step 1: Identify the optimal plan (run EXPLAIN first)
-- EXPLAIN SELECT g.genre, COUNT(*) FROM store_alpha.order_items oi
-- JOIN store_alpha.games g ON oi.game_id = g.game_id GROUP BY g.genre;

-- Step 2: Create GLOBAL BINDING for the sales_by_genre analytical query
-- This ensures identical queries across tenant schemas use the same efficient plan.
CREATE GLOBAL BINDING FOR
SELECT g.genre, COUNT(*) FROM order_items oi
JOIN games g ON oi.game_id = g.game_id GROUP BY g.genre
USING
SELECT /*+ HASH_AGG() USE_INDEX(oi, idx_game_id) */ g.genre, COUNT(*)
FROM order_items oi JOIN games g ON oi.game_id = g.game_id GROUP BY g.genre;

-- Note: Run this in the context of each tenant database, or use qualified names
-- if your TiDB version supports cross-schema bindings.
-- For per-tenant binding, run with USE store_alpha; before the CREATE GLOBAL BINDING.
