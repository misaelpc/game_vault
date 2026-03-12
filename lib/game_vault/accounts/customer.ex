defmodule GameVault.Accounts.Customer do
  @moduledoc """
  Schema for customers scoped to each store.
  """
  use Ecto.Schema

  @primary_key {:customer_id, :id, autogenerate: true}
  schema "customers" do
    field :name, :string
    field :email, :string
    field :registered_at, :utc_datetime
    field :last_active, :utc_datetime

    has_many :orders, GameVault.Sales.Order, foreign_key: :customer_id
    has_many :recommendations, GameVault.Recommendations.Recommendation, foreign_key: :customer_id

    timestamps(type: :utc_datetime)
  end
end
