defmodule GameVaultWeb.Api.GamesController do
  use GameVaultWeb, :controller

  alias GameVault.Catalog

  def index(conn, %{"store_id" => store_id} = params) do
    if valid_store?(store_id) do
      limit = params["limit"] |> parse_limit() |> min(100)
      games = Catalog.list_games(store_id, limit)

      json(conn, %{
        games:
          Enum.map(games, fn g ->
            %{
              game_id: g.game_id,
              title: g.title,
              genre: g.genre,
              platform: g.platform,
              price: Decimal.to_string(g.price)
            }
          end)
      })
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

  defp parse_limit(nil), do: 20

  defp parse_limit(limit) when is_binary(limit) do
    case Integer.parse(limit) do
      {n, _} -> n
      :error -> 20
    end
  end

  defp parse_limit(_), do: 20
end
