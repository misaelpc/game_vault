defmodule GameVault.Sales do
  @moduledoc """
  Context for order and order item operations.
  All operations are scoped to a tenant via the `prefix` option.
  """

  alias GameVault.Repo
  alias GameVault.Sales.{Order, OrderItem}
  alias GameVault.Catalog.Game

  @doc """
  Creates an order for a customer in the given store.

  ## Params

  - `store_id` - Tenant prefix (e.g. "store_alpha")
  - `params` - Map with :customer_id and :items (list of %{game_id: id, quantity: qty})

  ## Returns

  - `{:ok, %Order{}}` on success
  - `{:error, changeset}` on validation failure

  ## Example

      create_order("store_alpha", %{
        customer_id: 1,
        items: [%{game_id: 10, quantity: 2}, %{game_id: 20, quantity: 1}]
      })
  """
  def create_order(store_id, params) do
    customer_id = params["customer_id"] || params[:customer_id]
    items = params["items"] || params[:items] || []

    if is_nil(customer_id) or items == [] do
      {:error, :invalid_params}
    else
      case build_order_items(store_id, items) do
        {:ok, {total_amount, order_items}} ->
          Repo.transaction(fn ->

        order =
          %Order{}
          |> Order.changeset(%{
            customer_id: customer_id,
            total_amount: total_amount,
            status: "completed",
            ordered_at: DateTime.utc_now()
          })
          |> Repo.insert!(prefix: store_id)

        for item <- order_items do
          %OrderItem{}
          |> OrderItem.changeset(Map.merge(item, %{order_id: order.order_id}))
          |> Repo.insert!(prefix: store_id)
        end

        Repo.preload(order, :order_items, prefix: store_id)
          end)

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp build_order_items(store_id, items) do
    result =
      Enum.reduce_while(items, {:ok, {Decimal.new(0), []}}, fn item, {:ok, {acc_total, acc_items}} ->
        game_id = item["game_id"] || item[:game_id]
        quantity = item["quantity"] || item[:quantity] || 1

        case Repo.get(Game, game_id, prefix: store_id) do
          nil ->
            {:halt, {:error, {:game_not_found, game_id}}}

          game ->
            unit_price = game.price
            line_total = Decimal.mult(unit_price, quantity)
            new_total = Decimal.add(acc_total, line_total)

            new_item = %{
              game_id: game_id,
              quantity: quantity,
              unit_price: unit_price
            }

            {:cont, {:ok, {new_total, [new_item | acc_items]}}}
        end
      end)

    case result do
      {:ok, {total, built}} -> {:ok, {total, Enum.reverse(built)}}
      {:error, _} -> result
    end
  end
end
