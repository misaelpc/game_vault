defmodule GameVaultWeb.Api.RecommendController do
  use GameVaultWeb, :controller

  alias GameVault.Recommendations

  def show(conn, %{"store_id" => store_id, "customer_id" => customer_id}) do
    if valid_store?(store_id) do
      case Recommendations.generate_recommendations(store_id, customer_id) do
        {:ok, %{recommendations: recs, summary: summary}} ->
          json(conn, %{
            recommendations: recs,
            summary: summary
          })

        {:error, :customer_not_found} ->
          conn
          |> put_status(:not_found)
          |> json(%{error: "Customer not found"})

        {:error, reason} ->
          conn
          |> put_status(:internal_server_error)
          |> json(%{error: "Failed to generate recommendations", details: inspect(reason)})
      end
    else
      conn
      |> put_status(:bad_request)
      |> json(%{error: "Invalid store_id"})
    end
  end

  defp valid_store?(store_id) when is_binary(store_id) do
    store_id in Application.get_env(:game_vault, :allowed_tenants, [])
  end

  defp valid_store?(_), do: false
end
