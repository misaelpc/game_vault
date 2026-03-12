defmodule GameVault.Recommendations do
  @moduledoc """
  Context for AI-powered game recommendations via Qwen.
  """

  import Ecto.Query
  alias GameVault.Repo
  alias GameVault.Recommendations.{Recommendation, QwenClient}
  alias GameVault.Sales.{Order, OrderItem}
  alias GameVault.Catalog.Game
  alias GameVault.Accounts.Customer

  @purchase_limit 20

  @doc """
  Generates AI recommendations for a customer based on their purchase history.

  1. Queries last N purchases from TiDB
  2. Formats as JSON and sends to Qwen
  3. Parses response and stores in recommendations table
  4. Returns recommendations to client

  ## Returns

  - `{:ok, recommendations}` - Map with :recommendations list and :summary
  - `{:error, :customer_not_found}` - Customer does not exist
  - `{:error, reason}` - Other failure
  """
  def generate_recommendations(store_id, customer_id) do
    customer_id = parse_customer_id(customer_id)

    if is_nil(customer_id) do
      {:error, :customer_not_found}
    else
      with {:ok, _customer} <- get_customer(store_id, customer_id),
           purchase_history <- get_purchase_history(store_id, customer_id),
           {:ok, result} <- QwenClient.recommend(purchase_history),
           {:ok, _rec} <- store_recommendation(store_id, customer_id, result) do
        {:ok, result}
      end
    end
  end

  defp parse_customer_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {int, _} -> int
      :error -> nil
    end
  end

  defp parse_customer_id(id) when is_integer(id), do: id
  defp parse_customer_id(_), do: nil

  defp get_customer(store_id, customer_id) do
    case Repo.get(Customer, customer_id, prefix: store_id) do
      nil -> {:error, :customer_not_found}
      customer -> {:ok, customer}
    end
  end

  defp get_purchase_history(store_id, customer_id) do
    query =
      from(o in Order,
        join: oi in OrderItem,
        on: oi.order_id == o.order_id,
        join: g in Game,
        on: g.game_id == oi.game_id,
        where: o.customer_id == ^customer_id,
        order_by: [desc: o.ordered_at],
        limit: ^@purchase_limit,
        select: %{
          title: g.title,
          genre: g.genre,
          platform: g.platform,
          quantity: oi.quantity
        }
      )

    Repo.all(query, prefix: store_id)
  end

  defp store_recommendation(store_id, customer_id, %{
         recommendations: recs,
         summary: summary
       }) do
    game_ids =
      recs
      |> Enum.map(fn r -> r["title"] || r[:title] end)
      |> Jason.encode!()

    qwen_reasoning = summary

    %Recommendation{}
    |> Recommendation.changeset(%{
      customer_id: customer_id,
      game_ids: game_ids,
      qwen_reasoning: qwen_reasoning,
      generated_at: DateTime.utc_now()
    })
    |> Repo.insert(prefix: store_id)
  end

  defp store_recommendation(_, _, _), do: {:error, :invalid_result}
end
