# Slide: Demo — Aislamiento y uso de Resource Groups

## Contenido para la lámina

### Título
**Demo: Aislamiento y uso de Resource Groups**

### Bullets (copiar a la diapositiva)

1. **Aislamiento en Phoenix** — `prefix: store_id` en cada query; el tenant viene de la URL
2. **Endpoint de demo** — `GET /api/:store_id/status` devuelve stats scoped al tenant
3. **RBAC en TiDB** — Usuario `user_store_alpha` solo ve `store_alpha`; `SELECT store_beta.*` → ACCESS DENIED
4. **Resource Group** — Límites `RU_PER_SEC` por tenant (TiDB Cloud)

---

## Demo desde Phoenix (45 seg)

```bash
# 1. store_alpha — stats de ese tenant
curl http://localhost:4001/api/store_alpha/status

# 2. store_beta — otro tenant, otros datos
curl http://localhost:4001/api/store_beta/status

# 3. store_id inválido → 400
curl http://localhost:4001/api/store_fake/status
```

**Respuesta ejemplo:**
```json
{
  "store_id": "store_alpha",
  "isolation": "Todas las queries usan prefix: store_alpha",
  "stats": {"games": 108, "orders": 210}
}
```

---

## Demo en TiDB (si usas TiDB Cloud)

```bash
mysql -h <host> -P 4000 -u prefix.user_store_alpha -p
SHOW DATABASES;                    # → solo store_alpha
SELECT * FROM store_beta.orders;   # → ACCESS DENIED
```

---

## Nota

Resource Groups son de TiDB Cloud Serverless. En Docker local solo se demuestra el aislamiento en la capa Phoenix.
