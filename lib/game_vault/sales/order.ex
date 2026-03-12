defmodule GameVault.Sales.Order do
  @moduledoc """
  Schema for orders. Primary key order_id uses AUTO_RANDOM in TiDB.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:order_id, :id, autogenerate: true}
  schema "orders" do
    field :total_amount, :decimal
    field :status, :string
    field :ordered_at, :utc_datetime

    belongs_to :customer, GameVault.Accounts.Customer,
      define_field: false,
      foreign_key: :customer_id,
      references: :customer_id

    field :customer_id, :integer
    has_many :order_items, GameVault.Sales.OrderItem, foreign_key: :order_id

    timestamps(type: :utc_datetime)
  end

  def changeset(order, attrs) do
    order
    |> cast(attrs, [:customer_id, :total_amount, :status, :ordered_at])
    |> validate_required([:customer_id, :total_amount, :ordered_at])
  end
end
