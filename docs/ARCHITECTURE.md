# GameVault — Arquitectura

## Diagrama (30 seg para presentar)

```mermaid
flowchart TB
    subgraph Client [Cliente]
        API[API REST]
    end

    subgraph ECS [Alibaba ECS]
        Phoenix[Phoenix App]
    end

    subgraph TiDB [TiDB Cloud]
        Platform[(platform)]
        StoreAlpha[(store_alpha)]
        StoreBeta[(store_beta)]
        StoreGamma[(store_gamma)]
        StoreDelta[(store_delta)]
        StoreEpsilon[(store_epsilon)]
    end

    subgraph External [Servicios Externos]
        Qwen[Model Studio\nQwen API]
        QuickBI[Quick BI]
    end

    API -->|POST /purchase\nGET /recommend| Phoenix
    Phoenix -->|queries con prefix| StoreAlpha
    Phoenix -->|queries con prefix| StoreBeta
    Phoenix -->|queries con prefix| StoreGamma
    Phoenix -->|queries con prefix| StoreDelta
    Phoenix -->|queries con prefix| StoreEpsilon
    Phoenix -->|metadata| Platform
    Phoenix -->|HTTPS\nrecomendaciones IA| Qwen
    QuickBI -->|SELECT en vistas\nsolo lectura| TiDB
```

## Componentes

| Componente | Rol |
|------------|-----|
| **Phoenix (ECS)** | API REST. Recibe requests, aplica `prefix` por tenant, consulta TiDB y llama a Qwen. |
| **TiDB Schemas** | Un schema por tenant (`store_alpha`, etc.). Aislamiento a nivel de base de datos. |
| **platform** | Base compartida para metadata cross-tenant. |
| **Qwen** | Modelo de IA para recomendaciones. Recibe historial de compras en JSON, devuelve sugerencias. |
| **Quick BI** | Dashboards de analytics. Conecta a TiDB y consulta solo vistas (no tablas crudas). |

## Flujo de datos

1. **Compra**: `POST /api/store_alpha/purchase` → Phoenix → `INSERT` en `store_alpha.orders`
2. **Recomendaciones**: `GET /api/store_alpha/recommend/1` → Phoenix consulta compras → Qwen → `INSERT` en `store_alpha.recommendations`
3. **Analytics**: Quick BI ejecuta `SELECT` sobre vistas (`sales_by_genre`, `daily_revenue`, etc.) por tenant.
