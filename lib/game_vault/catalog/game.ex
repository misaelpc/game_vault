defmodule GameVault.Catalog.Game do
  @moduledoc """
  Schema for games in the product catalog.
  Primary key game_id uses AUTO_RANDOM in TiDB for distributed writes.
  """
  use Ecto.Schema

  @primary_key {:game_id, :id, autogenerate: true}
  schema "games" do
    field :title, :string
    field :genre, :string
    field :platform, :string
    field :price, :decimal
    field :release_date, :date
    field :stock, :integer

    timestamps(type: :utc_datetime)
  end
end
