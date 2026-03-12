# Scenario A: GameVault Corp — Complete Requirements

**Multi-Tenant Video Game Storefront with AI Recommendations**

| | |
|---|---|
| **Duration** | 6 Hours |
| **Team Size** | 3 Developers |
| **Database** | TiDB Cloud (Starter, Free Tier) |
| **Cloud** | Alibaba Cloud |

---

## 1. Business Context

GameVault Corp provides white-label e-commerce infrastructure to independent video game stores. Each store is a tenant on a shared TiDB cluster, completely isolated in data and compute budget. Qwen provides AI-powered game recommendations by reasoning over each customer's purchase history queried directly from TiDB.

**Current scale:** 5 independent video game stores.

---

## 2. Problems to Solve

| Problem | Requirement |
|---------|--------------|
| **Data Isolation** | Store A must never see Store B's customers, orders, or purchase history, even though they share infrastructure. |
| **AI Recommendations** | When a customer browses, the system should recommend games based on their personal purchase history, reasoned by an LLM (Qwen), not just a rules engine. |
| **Scalability** | Adding a 6th, 10th, or 50th store should require zero architectural changes — just provision a new schema, user, and TiFlash replicas. |
| **Analytics** | Each store manager needs a dashboard showing sales by genre, top-selling titles, and revenue trends, scoped to their tenant only. |

---

## 3. Table Structure (Per Store Schema)

### 3.1 Tables

| Table | Key Columns | Purpose |
|-------|-------------|---------|
| `games` | `game_id` (AUTO_RANDOM), `title`, `genre`, `platform`, `price`, `release_date`, `stock` | Per-store product catalog |
| `customers` | `customer_id`, `name`, `email`, `registered_at`, `last_active` | Customer records scoped to each store |
| `orders` | `order_id` (AUTO_RANDOM), `customer_id`, `total_amount`, `status`, `ordered_at` | Transaction records |
| `order_items` | `item_id`, `order_id`, `game_id`, `quantity`, `unit_price` | Line items per order |
| `recommendations` | `rec_id`, `customer_id`, `game_ids` (JSON), `qwen_reasoning` (TEXT), `generated_at` | Stores Qwen output per recommendation call |

### 3.2 Seed Data Requirements

Each store schema must be populated with:

- **100+ games** across 6 genres: Action, RPG, Strategy, Sports, Indie, Horror
- **50+ customers**
- **200+ orders** with varied purchase patterns to make Qwen's recommendations meaningful

---

## 4. Schema Naming Convention

```
-- Per-store databases
CREATE DATABASE store_alpha;
CREATE DATABASE store_beta;
CREATE DATABASE store_gamma;
CREATE DATABASE store_delta;
CREATE DATABASE store_epsilon;

-- Shared platform database for cross-tenant metadata
CREATE DATABASE platform;
```

---

## 5. TiDB Cloud Requirements

### 5.1 Services Used

| Service | Purpose |
|---------|---------|
| TiDB Cloud Starter (Free Tier) | Hosts all tenant schemas and platform schema in one cluster |
| Multi-Tenant Schema | DB per tenant |
| TiFlash HTAP Replicas | Analytics without impacting transactions |
| RBAC | DB users and roles per tenant |
| Horizontal Scalability | Elastic nodes |
| SQL Views | Analytics feeds per tenant |
| TiDB Cloud Branching (beta, free) | Optional stretch goal |

### 5.2 Module 1: Rapid Multi-Tenant Schema Provisioning

**Requirement:** Implement database-per-tenant model. Each tenant gets its own TiDB database (schema), isolating data at the SQL level.

**Deliverables:**

- Provision 5 tenant databases with identical table structures in a single script
- Automated provisioning script that creates a new tenant end-to-end: database, tables, user, resource group, and SQL views
- **Demo:** Add a 6th tenant in under 60 seconds

**Provisioning script must automate:**

- `CREATE DATABASE`
- `CREATE TABLE` (×5)
- `CREATE USER` (with cluster prefix)
- `GRANT`
- `CREATE VIEW` (×3)
- Use `AUTO_RANDOM` on high-write primary keys (`orders`)
- `ALTER TABLE SET TIFLASH REPLICA 1` (on analytical tables)

**Performance tip:** Use `AUTO_RANDOM` instead of `AUTO_INCREMENT` on high-write primary keys. `AUTO_RANDOM` distributes inserts across TiKV regions, preventing write hotspots.

### 5.3 Module 2: Cross-Schema Execution Plan Binding

**Requirement:** Bind optimized execution plans so identical queries across tenant schemas use the same efficient plan, preventing plan regression.

**Deliverables:**

- At least one `GLOBAL BINDING` created for a common analytical query
- Demonstrate that the same plan is reused across tenant schemas
- Explain why this matters for SaaS (predictable performance, SLA commitments)

**Example (TiDB 7.x+):**

```sql
-- Step 1: Identify the optimal plan for a common query
EXPLAIN SELECT g.genre, COUNT(*) FROM order_items oi
JOIN games g ON oi.game_id = g.game_id GROUP BY g.genre;

-- Step 2: Create a cross-schema binding
CREATE GLOBAL BINDING FOR
SELECT g.genre, COUNT(*) FROM order_items oi
JOIN games g ON oi.game_id = g.game_id GROUP BY g.genre
USING
SELECT /*+ HASH_AGG() USE_INDEX(oi, idx_game_id) */ g.genre, COUNT(*)
FROM order_items oi JOIN games g ON oi.game_id = g.game_id GROUP BY g.genre;
```

### 5.4 Module 3: TiFlash HTAP — Analytics Without Impacting Transactions

**Requirement:** Enable TiFlash on analytical tables. Analytical queries route to TiFlash; transactional writes continue on TiKV.

**Deliverables:**

- Enable TiFlash replicas on analytical tables (per tenant schema)
- Verify that queries route to TiFlash (`cop[tiflash]` in `EXPLAIN`)
- Quick BI queries confirmed to route through TiFlash

**SQL:**

```sql
-- Enable TiFlash replicas on analytical tables (per tenant schema)
ALTER TABLE store_alpha.games SET TIFLASH REPLICA 1;
ALTER TABLE store_alpha.orders SET TIFLASH REPLICA 1;
ALTER TABLE store_alpha.order_items SET TIFLASH REPLICA 1;

-- Verify replica sync status (wait for AVAILABLE = 1)
SELECT TABLE_NAME, REPLICA_COUNT, AVAILABLE
FROM information_schema.tiflash_replica
WHERE TABLE_SCHEMA = 'store_alpha';

-- Verify analytical queries route to TiFlash
EXPLAIN SELECT g.genre, COUNT(*) FROM order_items oi
JOIN games g ON oi.game_id = g.game_id GROUP BY g.genre;
-- Look for cop[tiflash] in the output
```

**Note:** After `ALTER TABLE SET TIFLASH REPLICA 1`, wait 2–5 minutes for `AVAILABLE = 1` before querying.

### 5.5 Module 4: Online Schema Change

**Requirement:** Add a column to a table in one tenant schema while another tenant is actively writing. Show zero downtime.

**Demo:**

```sql
-- While tenant_alpha is actively receiving writes:
ALTER TABLE store_alpha.orders ADD COLUMN discount_pct DECIMAL(5,2) DEFAULT 0.00;

-- Verify: the write stream from the application continues uninterrupted
-- Verify: existing rows have the default value, new rows can use the column
```

### 5.6 RBAC — Access Control per Tenant

**Requirement:** Every tenant must have a dedicated database user with permissions scoped only to its own schema.

**Configuration:**

```sql
-- Note: On TiDB Cloud Starter, usernames require a cluster prefix
-- Example: CREATE USER '{prefix}.user_store_alpha'@'%' IDENTIFIED BY '<password>';
-- GRANT SELECT, INSERT, UPDATE ON store_alpha.* TO '{prefix}.user_store_alpha'@'%';

-- Verify isolation: logged in as {prefix}.user_store_alpha
SHOW DATABASES; -- Should only show store_alpha
SELECT * FROM store_beta.orders; -- Should return ACCESS DENIED
```

**Rule:** The admin user is reserved for platform operations and must never be used by the application or Quick BI.

### 5.7 SQL Views for Quick BI (Per-Tenant Analytics)

Quick BI must not query raw tables directly. Per-store SQL views encapsulate analytics logic and enforce tenant isolation at the database layer.

**Required views (3 per tenant):**

```sql
CREATE VIEW store_alpha.sales_by_genre AS
SELECT g.genre, COUNT(oi.item_id) AS units_sold,
       SUM(oi.unit_price * oi.quantity) AS revenue
FROM order_items oi JOIN games g ON oi.game_id = g.game_id
GROUP BY g.genre;

CREATE VIEW store_alpha.top_titles_this_week AS
SELECT g.title, g.genre, COUNT(*) AS purchases
FROM orders o JOIN order_items oi ON o.order_id = oi.order_id
JOIN games g ON oi.game_id = g.game_id
WHERE o.ordered_at >= NOW() - INTERVAL 7 DAY
GROUP BY g.title, g.genre ORDER BY purchases DESC LIMIT 10;

CREATE VIEW store_alpha.daily_revenue AS
SELECT DATE(ordered_at) AS sale_date, SUM(total_amount) AS revenue
FROM orders GROUP BY DATE(ordered_at) ORDER BY sale_date;
```

---

## 6. Alibaba Cloud Requirements

### 6.1 VPC, vSwitch, and Security Group

| Component | Configuration |
|-----------|---------------|
| **VPC** | CIDR block `10.0.0.0/16`. One VPC per team (Singapore recommended). |
| **vSwitch** | Subnet within VPC, e.g. `10.0.1.0/24`, in the availability zone where ECS will be deployed. |
| **Security Group** | Inbound: TCP 22 (SSH, from team IPs only), TCP 80/443 (app API). Outbound: TCP 4000 (TiDB Cloud), TCP 443 (Model Studio HTTPS). |

### 6.2 ECS Instance

| Setting | Value |
|---------|-------|
| OS | Ubuntu 22.04 |
| Size | 4 vCPU / 8 GB RAM (e.g. `ecs.c7.xlarge`) |
| Elastic IP | Required for inbound access |
| Runtime | Python 3.11, Node.js 20, or Elixir/Phoenix |

### 6.3 RAM (IAM)

- Create a RAM user for the team with scoped permissions: ECS access, Model Studio API key management
- Avoid using root account credentials

---

## 7. Network Architecture

### 7.1 ECS ↔ TiDB Cloud (Application Traffic)

- ECS instances live inside a VPC
- Connect to TiDB Cloud's public endpoint via TLS (port 4000)
- ECS public IP must be allowlisted in TiDB Cloud firewall rules
- Security Group on ECS allows outbound TCP 4000 to TiDB Cloud
- App connects using a per-tenant database user (queries automatically scoped to correct schema)

### 7.2 Quick BI ↔ TiDB Cloud (Analytics Traffic)

- Quick BI is a managed SaaS service; it does NOT reside inside your VPC
- Connects to TiDB Cloud via public endpoint over TLS
- **Required:** Add Quick BI's egress IP addresses to TiDB Cloud's IP access list (allowlist)
- Create a dedicated read-only TiDB user for Quick BI with `SELECT` only on SQL views, never on raw tables

### 7.3 ECS ↔ Model Studio (Qwen API Traffic)

- Qwen API called via HTTPS from ECS — no VPC configuration needed
- Base URL: `https://dashscope-intl.aliyuncs.com/compatible-mode/v1` (Singapore region)
- Model: `qwen-plus` (cost-effective, solid reasoning)
- API is OpenAI SDK-compatible

---

## 8. Model Studio — Qwen Integration

### 8.1 Setup Checklist

1. Activate Model Studio in Alibaba Cloud console (accept Terms of Service)
2. Create API Key in Key Management; store securely
3. Set as `DASHSCOPE_API_KEY` environment variable on ECS
4. Use model `qwen-plus`
5. Base URL: `https://dashscope-intl.aliyuncs.com/compatible-mode/v1`

### 8.2 Integration Pattern (Correct)

The app must **NOT** pass raw SQL dumps to Qwen. Correct pattern:

1. Query TiDB for structured context (e.g. last 20 purchases)
2. Format as clean JSON context payload
3. Send to Qwen with a carefully crafted system prompt
4. Parse Qwen's JSON response and store it in TiDB

### 8.3 GameVault System Prompt

```
System: 'You are a video game recommendation engine. You will receive a customer's
purchase history as JSON. Respond ONLY with a JSON object: {"recommendations": [{"title": "...",
"genre": "...", "reason": "..."}], "summary": "brief overall insight"}. No other text.'
```

---

## 9. Application API Endpoints

### 9.1 Write API

| Method | Endpoint | Purpose |
|--------|----------|---------|
| POST | `/api/{store_id}/purchase` | Record a purchase; write to correct tenant schema using tenant DB user |

**Requirements:**

- Correct tenant schema routing
- Invalid `store_id` returns 4xx error

### 9.2 AI API

| Method | Endpoint | Purpose |
|--------|----------|---------|
| GET | `/api/{store_id}/recommend/{customer_id}` | Get AI-powered game recommendations for a customer |

**Requirements:**

- Query TiDB for customer's purchase history
- Format as JSON, send to Qwen
- Parse response, store in `recommendations` table
- Return contextual, coherent recommendations

### 9.3 Environment Variables (ECS)

| Variable | Purpose |
|----------|---------|
| `TIDB_HOST` | TiDB Cloud host |
| `TIDB_PORT` | TiDB port (4000) |
| `TIDB_USER` | Per-tenant or admin user |
| `TIDB_PASSWORD` | Database password |
| `DASHSCOPE_API_KEY` | Model Studio API key (no hardcoded keys) |

---

## 10. Quick BI — Analytics Dashboard

### 10.1 Setup Steps

1. Add Quick BI IPs to TiDB Cloud allowlist
2. Create read-only TiDB user for Quick BI: `GRANT SELECT` only on views, not raw tables
3. Add TiDB as data source in Quick BI: public endpoint, port 4000, `quickbi_reader` credentials
4. Build datasets on SQL views: one Quick BI dataset per view, per tenant

### 10.2 Critical — Tenant Isolation

Quick BI does **NOT** enforce row-level isolation automatically. Tenant isolation **MUST** be enforced at the TiDB layer using schema-scoped SQL views. Correct architecture: one Quick BI dataset per tenant view.

### 10.3 Required Dashboards

**Three datasets per tenant** (built on the three SQL views) for at least one tenant.

**Three live charts:**

| Chart | Data Source |
|-------|-------------|
| Sales by genre (bar chart) | `sales_by_genre` |
| Top titles ranking | `top_titles_this_week` |
| Daily revenue trend | `daily_revenue` |

### 10.4 Tenant Isolation Test

Demonstrate that Store A's dashboard shows **ONLY** Store A's data. Insert data in Store B during demo and show it does **NOT** appear in Store A's dashboard.

---

## 11. Deliverables Summary

### 11.1 TiDB Cloud

| Item | Requirement |
|------|-------------|
| [M1] Rapid Provisioning | 5 tenant databases with full table structures; automated script adds 6th tenant in <60s |
| [M2] Cross-Schema Plan Binding | At least one GLOBAL BINDING for common analytical query |
| [M3] TiFlash HTAP | TiFlash replicas on analytical tables; EXPLAIN shows `cop[tiflash]`; Quick BI routes through TiFlash |
| [M4] Online Schema Change | Add column while another tenant writes; zero downtime |
| RBAC | Verify `user_store_alpha` cannot SELECT from `store_beta` tables |
| SQL Views | At least 3 analytical views per tenant |
| Scalability | Explain TiDB horizontal scaling and how to onboard 50+ tenants |

### 11.2 Alibaba Cloud ECS

| Item | Requirement |
|------|-------------|
| VPC + Security Group | Correct CIDR, vSwitch, scoped rules |
| ECS Instance | App deployed, accessible via public IP, env vars set |
| Write API | `POST /api/{store_id}/purchase` |
| AI API | `GET /api/{store_id}/recommend/{customer_id}` |
| Seed data script | Populates each tenant with 100+ games, 50+ customers, 200+ orders |

### 11.3 Model Studio (Qwen)

| Item | Requirement |
|------|-------------|
| API key | Configured as env variable; no hardcoded keys |
| RAG function | Query TiDB → format JSON → send to Qwen-Plus → parse → store in TiDB |
| Response quality | Coherent, contextually relevant output; JSON correctly parsed |

### 11.4 Quick BI

| Item | Requirement |
|------|-------------|
| Data source | Connection test passes with `quickbi_reader` user |
| Datasets | Three per tenant (one per view) |
| Dashboard | 3 live charts; data reflects demo inserts |
| Tenant isolation | Visually verified by judges |

---

## 12. Evaluation Rubric (100 points)

| Criterion | What Judges Evaluate | Pts | Mandatory |
|-----------|----------------------|-----|-----------|
| [M1] Rapid Provisioning & Isolation | 5 tenant schemas; provisioning script adds 6th in <60s; RBAC verified (ACCESS DENIED cross-tenant) | 30 | **YES** |
| [M3] TiFlash HTAP Verified | TiFlash on analytical tables; EXPLAIN shows cop[tiflash]; team explains HTAP benefit for SaaS | 30 | **YES** |
| [M2] Cross-Schema Plan Binding | At least one GLOBAL BINDING; same plan reused across schemas; explains why it matters | 20 | NO |
| [M4] Online Schema Change | Column added while another tenant writes; zero downtime | 20 | NO |
| Qwen AI Quality | Recommendations coherent with input; output stored in TiDB; JSON parsed correctly | 15 | NO |
| Quick BI Dashboard | 3 charts; live data; tenant isolation visually verified | 10 | NO |
| Write API Correctness | POST writes to correct tenant; invalid tenant_id returns 4xx | 10 | NO |
| Code & Architecture Quality | Clean routing; no hardcoded credentials; automated provisioning; realistic seed data; connection pool; scalability explanation | 10 | NO |

**Note:** Items marked **YES** in Mandatory are binary. If not demonstrated, the team cannot exceed 60 points regardless of other scores.

---

## 13. Demo Script (5 Minutes)

| Time | Phase | What to Do |
|------|-------|------------|
| 0:00–0:30 | Architecture | Present 1-slide architecture diagram: TiDB schemas, ECS, Qwen, Quick BI. Explain scenario and 4 TiDB modules. |
| 0:30–1:15 | Isolation + Resource Groups [M1+M3] | `SHOW DATABASES` as `user_store_alpha` — only own DB visible. `SELECT` on another tenant → show ACCESS DENIED. Show Resource Group binding. |
| 1:15–2:00 | Live Write + AI | `POST /api/store_alpha/purchase` then `GET /api/store_alpha/recommend/{customer_id}`. Show raw Qwen JSON response and contextual reasoning. |
| 2:00–2:45 | Provisioning [M1] | Run provisioning script live to add 6th tenant in <60s. Show new database, user, resource group, views created. |
| 2:45–3:15 | Online DDL [M4] | Start write stream to one tenant. Run `ALTER TABLE ADD COLUMN`. Show writes continue. Show column exists with default values. |
| 3:15–4:00 | Quick BI + Plan Binding [M2] | Open Quick BI dashboard. Show 3 charts. Refresh after live write — charts update. Show Store B dashboard does NOT show Store A data. Show GLOBAL BINDING active (EXPLAIN). |
| 4:00–5:00 | Q&A | Answer: "What if tenant's Resource Group is exhausted?" / "How does plan binding help at 500 tenants?" / "Why qwen-plus over qwen-max?" / "How would you add a 50th tenant?" |

---

## 14. Common Mistakes to Avoid

| Mistake | Fix |
|---------|-----|
| Quick BI IP not allowlisted | Add Quick BI egress IPs to TiDB Cloud access list before event |
| Qwen returns free text instead of JSON | System prompt: "Respond ONLY with valid JSON." |
| Quick BI on raw tables | Use SQL views; one dataset per tenant view |
| Admin user for Quick BI | Use dedicated `quickbi_reader` user |
| TiFlash not ready | Wait for `AVAILABLE = 1` in `information_schema.tiflash_replica` |
| Wrong username format | TiDB Starter requires cluster prefix on usernames |

---

## 15. Horizontal Scalability (TiDB Architecture)

| Component | Role |
|-----------|------|
| **TiDB nodes** | Stateless SQL processing. Add more for increased concurrent connections. |
| **TiKV nodes** | Distributed key-value storage with automatic data sharding. Add more for storage and write throughput. |
| **TiFlash nodes** | Columnar replicas for analytical queries. Useful for Quick BI dashboards. |

---

*Document generated from Alibaba Cloud + TiDB Challenge — Scenario A: GameVault Corp*

