defmodule GameVaultWeb.Api.PurchaseController do
  use GameVaultWeb, :controller

  alias GameVault.Sales

  def create(conn, %{"store_id" => store_id} = params) do
    if valid_store?(store_id) do
      case Sales.create_order(store_id, params) do
        {:ok, order} ->
          conn
          |> put_status(:created)
          |> json(%{
            order_id: order.order_id,
            customer_id: order.customer_id,
            total_amount: Decimal.to_string(order.total_amount),
            status: order.status
          })

        {:error, :invalid_params} ->
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{error: "customer_id and items are required"})

        {:error, {:game_not_found, game_id}} ->
          conn
          |> put_status(:not_found)
          |> json(%{
            error: "Game not found",
            game_id: game_id,
            hint: "Use GET /api/:store_id/games to list valid game IDs"
          })

        {:error, _} ->
          conn
          |> put_status(:unprocessable_entity)
          |> json(%{error: "Failed to create order"})
      end
    else
      conn
      |> put_status(:bad_request)
      |> json(%{error: "Invalid store_id"})
    end
  end

  def create(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "store_id is required"})
  end

  defp valid_store?(store_id) when is_binary(store_id) do
    store_id in Application.get_env(:game_vault, :allowed_tenants, [])
  end

  defp valid_store?(_), do: false
end
