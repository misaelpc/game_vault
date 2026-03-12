defmodule GameVault.Sales.OrderItem do
  @moduledoc """
  Schema for order line items.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:item_id, :id, autogenerate: true}
  schema "order_items" do
    field :quantity, :integer
    field :unit_price, :decimal

    belongs_to :order, GameVault.Sales.Order,
      define_field: false,
      foreign_key: :order_id,
      references: :order_id

    field :order_id, :integer

    belongs_to :game, GameVault.Catalog.Game,
      define_field: false,
      foreign_key: :game_id,
      references: :game_id

    field :game_id, :integer

    timestamps(type: :utc_datetime)
  end

  def changeset(order_item, attrs) do
    order_item
    |> cast(attrs, [:order_id, :game_id, :quantity, :unit_price])
    |> validate_required([:order_id, :game_id, :quantity, :unit_price])
  end
end
