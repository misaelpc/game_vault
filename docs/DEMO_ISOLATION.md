# Demo: Aislamiento de Tenants (Slide 2)

## Por qué Elixir lo hace trivial

El aislamiento en GameVault se logra en dos capas:

### 1. Capa de aplicación (Elixir) — siempre explícito

Cada request lleva el `store_id` en la URL. Ese valor se propaga a **todas** las queries:

```elixir
# El store_id viene de la ruta: /api/store_alpha/purchase
Sales.create_order("store_alpha", params)
  |> Repo.insert!(prefix: "store_alpha")  # ← El prefix aísla el schema
```

**Beneficios de Elixir:**
- **Inmutabilidad**: No hay estado compartido que pueda filtrarse entre tenants
- **Prefix explícito**: Cada `Repo` call requiere `prefix: store_id` — imposible olvidarlo
- **Procesos aislados**: Cada request corre en su propio proceso; no hay variables globales

### 2. Capa de base de datos (TiDB RBAC)

El script de provisioning crea un usuario por tenant con acceso solo a su schema:

```sql
CREATE USER 'prefix.user_store_alpha'@'%' IDENTIFIED BY '...';
GRANT SELECT, INSERT, UPDATE, DELETE ON store_alpha.* TO 'prefix.user_store_alpha'@'%';
```

---

## Cómo demostrarlo en la presentación (45 seg)

### Opción A: Demo en la app (aislamiento a nivel aplicación)

```bash
# 1. Compra en store_alpha
curl -X POST http://localhost:4001/api/store_alpha/purchase \
  -H "Content-Type: application/json" \
  -d '{"customer_id": 1, "items": [{"game_id": 18, "quantity": 1}]}'

# 2. Lista juegos de store_alpha (solo datos de alpha)
curl http://localhost:4001/api/store_alpha/games

# 3. Lista juegos de store_beta (datos diferentes — otro tenant)
curl http://localhost:4001/api/store_beta/games

# 4. store_id inválido → 400 Bad Request
curl http://localhost:4001/api/store_fake/games
```

**Mensaje clave:** La URL define el tenant. El mismo código sirve a todos; el `prefix` garantiza que nunca se mezclen datos.

### Opción B: Demo en TiDB (RBAC — requiere TiDB Cloud)

```bash
# Conectar como user_store_alpha
mysql -h <tidb-host> -P 4000 -u prefix.user_store_alpha -p

# Solo ve su propia DB
SHOW DATABASES;
# → store_alpha

# Intento de acceder a otro tenant → ACCESS DENIED
SELECT * FROM store_beta.orders;
# → ERROR 1142 (42000): SELECT command denied
```

### Opción C: Código como evidencia

Mostrar en pantalla el flujo:

```
Request: POST /api/store_alpha/purchase
    ↓
PurchaseController.create(conn, %{"store_id" => "store_alpha", ...})
    ↓
Sales.create_order("store_alpha", params)
    ↓
Repo.insert!(..., prefix: "store_alpha")  ← SQL: INSERT INTO store_alpha.orders
```

**Una línea resume el aislamiento:** `prefix: store_id` en cada operación de base de datos.
