-- GameVault Tenant Provisioning Script
-- Usage: Run against TiDB with tenant name replaced, or use mix game_vault.provision
-- Replace {db_name} with store_alpha, store_beta, store_gamma, store_delta, store_epsilon, or store_zeta

-- 1. Create database
CREATE DATABASE IF NOT EXISTS {db_name};

-- 2. Create tables (TiDB-specific: AUTO_RANDOM for high-write keys)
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
);

CREATE TABLE IF NOT EXISTS {db_name}.customers (
  customer_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  email VARCHAR(255) NOT NULL,
  registered_at DATETIME,
  last_active DATETIME,
  inserted_at DATETIME,
  updated_at DATETIME
);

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
);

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
);

CREATE TABLE IF NOT EXISTS {db_name}.recommendations (
  rec_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  customer_id BIGINT NOT NULL,
  game_ids JSON,
  qwen_reasoning TEXT,
  generated_at DATETIME NOT NULL,
  inserted_at DATETIME,
  updated_at DATETIME,
  INDEX idx_customer_id (customer_id)
);

-- 3. Enable TiFlash replicas on analytical tables
ALTER TABLE {db_name}.games SET TIFLASH REPLICA 1;
ALTER TABLE {db_name}.orders SET TIFLASH REPLICA 1;
ALTER TABLE {db_name}.order_items SET TIFLASH REPLICA 1;

-- 4. Create views for Quick BI
CREATE OR REPLACE VIEW {db_name}.sales_by_genre AS
SELECT g.genre, COUNT(oi.item_id) AS units_sold,
       SUM(oi.unit_price * oi.quantity) AS revenue
FROM {db_name}.order_items oi JOIN {db_name}.games g ON oi.game_id = g.game_id
GROUP BY g.genre;

CREATE OR REPLACE VIEW {db_name}.top_titles_this_week AS
SELECT g.title, g.genre, COUNT(*) AS purchases
FROM {db_name}.orders o JOIN {db_name}.order_items oi ON o.order_id = oi.order_id
JOIN {db_name}.games g ON oi.game_id = g.game_id
WHERE o.ordered_at >= NOW() - INTERVAL 7 DAY
GROUP BY g.title, g.genre ORDER BY purchases DESC LIMIT 10;

CREATE OR REPLACE VIEW {db_name}.daily_revenue AS
SELECT DATE(o.ordered_at) AS sale_date, SUM(o.total_amount) AS revenue
FROM {db_name}.orders o GROUP BY DATE(o.ordered_at) ORDER BY sale_date;

-- 5. RBAC: Create tenant user (requires TIDB_CLUSTER_PREFIX on TiDB Cloud Starter)
-- Example: CREATE USER 'abc123.user_store_alpha'@'%' IDENTIFIED BY 'secure_password';
-- GRANT SELECT, INSERT, UPDATE, DELETE ON store_alpha.* TO 'abc123.user_store_alpha'@'%';
-- Run these manually with your cluster prefix and password
