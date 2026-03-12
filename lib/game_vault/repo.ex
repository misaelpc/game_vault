defmodule GameVault.Repo do
  use Ecto.Repo,
    otp_app: :game_vault,
    adapter: Ecto.Adapters.Postgres
end
