defmodule GameVault.Recommendations.Recommendation do
  @moduledoc """
  Schema for AI-generated game recommendations.
  Stores Qwen output per recommendation call.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:rec_id, :id, autogenerate: true}
  schema "recommendations" do
    field :game_ids, :string
    field :qwen_reasoning, :string
    field :generated_at, :utc_datetime

    belongs_to :customer, GameVault.Accounts.Customer,
      define_field: false,
      foreign_key: :customer_id,
      references: :customer_id

    field :customer_id, :integer

    timestamps(type: :utc_datetime)
  end

  def changeset(recommendation, attrs) do
    recommendation
    |> cast(attrs, [:customer_id, :game_ids, :qwen_reasoning, :generated_at])
    |> validate_required([:customer_id, :qwen_reasoning, :generated_at])
  end
end
