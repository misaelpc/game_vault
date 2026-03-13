defmodule GameVaultWeb.Api.StatusController do
  @moduledoc """
  Endpoint para demo de aislamiento: muestra que cada request está
  scoped al tenant indicado en la URL. Todas las queries usan prefix: store_id.
  """
  use GameVaultWeb, :controller

  alias GameVault.Repo
  alias GameVault.Catalog.Game
  alias GameVault.Sales.Order

  def show(conn, %{"store_id" => store_id}) do
    if valid_store?(store_id) do
      games_count = Repo.aggregate(Game, :count, :game_id, prefix: store_id)
      orders_count = Repo.aggregate(Order, :count, :order_id, prefix: store_id)

      json(conn, %{
        store_id: store_id,
        isolation: "Todas las queries usan prefix: #{store_id}",
        stats: %{
          games: games_count,
          orders: orders_count
        },
        message: "Este tenant solo ve sus propios datos. Otro store_id devuelve otros números."
      })
    else
      conn
      |> put_status(:bad_request)
      |> json(%{error: "Invalid store_id", hint: "Usa store_alpha, store_beta, etc."})
    end
  end

  defp valid_store?(store_id) when is_binary(store_id) do
    store_id in Application.get_env(:game_vault, :allowed_tenants, [])
  end

  defp valid_store?(_), do: false
end
