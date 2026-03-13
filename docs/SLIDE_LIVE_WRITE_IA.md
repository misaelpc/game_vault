# Slide: Live Write + IA

## Contenido para la lámina

### Título
**Live Write + IA**

### Bullets (GameVault)

1. **POST** `/api/store_alpha/purchase` — Registrar compra
2. **GET** `/api/store_alpha/recommend/{customer_id}` — Recomendaciones con Qwen
3. **Respuesta Qwen** — JSON con `recommendations` y razonamiento contextual

---

## Ejemplo de respuesta (para mostrar en la demo)

```json
{
  "summary": "Customer favors narrative-driven and strategically engaging games...",
  "recommendations": [
    {
      "title": "Octopath Traveler II",
      "genre": "RPG",
      "reason": "Customer enjoys RPGs (Final Fantasy 5) and Nintendo platform titles; critically acclaimed modern RPG with deep storytelling"
    },
    {
      "title": "Starfield",
      "genre": "RPG",
      "reason": "Blends RPG depth with action—aligns with Elden Ring, Halo; expansive world-building"
    },
    {
      "title": "Stardew Valley",
      "genre": "Simulation/Strategy",
      "reason": "Strategy and resource management akin to Frostpunk; accessible charm, cross-platform"
    }
  ]
}
```

**Punto clave:** Qwen razona sobre el historial real del cliente (títulos comprados) y sugiere juegos coherentes.

---

## Script para la demo (45 seg)

```bash
# 1. Registrar compra
curl -X POST http://localhost:4001/api/store_alpha/purchase \
  -H "Content-Type: application/json" \
  -d '{"customer_id": 1, "items": [{"game_id": 18, "quantity": 1}]}'

# 2. Obtener recomendaciones (Qwen razona sobre compras previas)
curl http://localhost:4001/api/store_alpha/recommend/1
```

**Frase para la presentación:** "Qwen recibe el historial de compras en JSON, razona sobre los géneros y plataformas que prefiere el cliente, y devuelve recomendaciones con justificación contextual—no reglas fijas."
