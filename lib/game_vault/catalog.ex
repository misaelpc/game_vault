defmodule GameVault.Catalog do
  @moduledoc """
  Context for catalog operations (games).
  """

  import Ecto.Query
  alias GameVault.Repo
  alias GameVault.Catalog.Game

  @doc """
  Lists games for a store, optionally limited to a count.
  """

  def list_games(store_id, limit \\ 20) do
    Game
    |> limit(^limit)
    |> Repo.all(prefix: store_id)
  end
end
