# GameVault Tenant Seed Script
# Run with: mix run priv/scripts/seed_tenants.exs
# Requires: provisioned tenant databases (mix game_vault.provision)

alias GameVault.Repo
alias GameVault.Catalog.Game
alias GameVault.Accounts.Customer
alias GameVault.Sales.{Order, OrderItem}

@tenants ~w(store_alpha store_beta store_gamma store_delta store_epsilon)

@genres ~w(Action RPG Strategy Sports Indie Horror)
@platforms ~w(PC PlayStation Xbox Nintendo Switch)

@game_titles %{
  "Action" => ~w(Elden_Ring Dark_Souls Sekiro Bloodborne Devil_May_Cry God_of_War
    Spider_Man Uncharted Doom Halo Gears_of_War Call_of_Duty Battlefield
    Apex_Legends Fortnite Valorant Counter_Strike Metal_Gear_Solid),
  "RPG" => ~w(Skyrim Witcher_3 Cyberpunk Dragon_Quest Persona Final_Fantasy
    Baldurs_Gate Diablo Mass_Effect Fallout Starfield Dragon_Age
    Monster_Hunter Xenoblade Chrono_Trigger Fire_Emblem),
  "Strategy" => ~w(Civilization Starcraft Age_of_Empires XCOM Total_War
    Crusader_Kings Hearts_of_Iron Europa_Universalis Company_of_Heroes
    Warcraft Command_Conquer Frostpunk RimWorld),
  "Sports" => ~w(FIFA Madden NBA_2K UFC UFC_4 Rocket_League
    Tony_Hawk Pro_Evolution_Soccer Gran_Turismo Forza),
  "Indie" => ~w(Hollow_Knight Celeste Stardew_Valley Hades Undertale
    Dead_Cells Slay_the_Spire Among_Us Vampire_Survivors
    Terraria Minecraft Subnautica Outer_Wilds),
  "Horror" => ~w(Resident_Evil Silent_Hill Dead_Space Alien_Isolation
    Outlast Phasmophobia Five_Nights_At_Freddys
    The_Evil_Within Until_Dawn)
}

defmodule Seed do
  def run do
    for tenant <- @tenants do
      IO.puts("Seeding #{tenant}...")
      seed_tenant(tenant)
    end
    IO.puts("Seeding complete.")
  end

  defp seed_tenant(tenant) do
    games = seed_games(tenant)
    customers = seed_customers(tenant)
    seed_orders(tenant, games, customers)
  end

  defp seed_games(tenant) do
    now = DateTime.utc_now() |> DateTime.to_naive()
    games = []

    games =
      Enum.reduce(@genres, games, fn genre, acc ->
        titles = Map.get(@game_titles, genre, ["Game_#{genre}"])
        platform = Enum.random(@platforms)

        genre_games =
          Enum.map(1..18, fn i ->
            title = Enum.at(titles, rem(i, length(titles))) |> String.replace("_", " ")
            %{
              title: "#{title} #{i}",
              genre: genre,
              platform: platform,
              price: Decimal.new(Enum.random(9..99) * 10 + Enum.random(0..9)),
              release_date: Date.add(Date.utc_today(), -Enum.random(100..1000)),
              stock: Enum.random(10..100),
              inserted_at: now,
              updated_at: now
            }
          end)

        acc ++ genre_games
      end)

    {_, inserted} =
      Repo.insert_all(Game, games,
        prefix: tenant,
        returning: [:game_id]
      )

    game_ids = Enum.map(inserted, & &1.game_id)
    games_with_ids = Enum.zip(games, game_ids) |> Enum.map(fn {g, id} -> Map.put(g, :game_id, id) end)
    games_with_ids
  end

  defp seed_customers(tenant) do
    now = DateTime.utc_now() |> DateTime.to_naive()

    customers =
      Enum.map(1..55, fn i ->
        %{
          name: "Customer #{i}",
          email: "customer#{i}@store#{tenant}.example.com",
          registered_at: now,
          last_active: now,
          inserted_at: now,
          updated_at: now
        }
      end)

    {_, inserted} =
      Repo.insert_all(Customer, customers,
        prefix: tenant,
        returning: [:customer_id]
      )

    Enum.map(inserted, & &1.customer_id)
  end

  defp seed_orders(tenant, games, customer_ids) do
    now = DateTime.utc_now() |> DateTime.to_naive()
    game_ids = Enum.map(games, & &1.game_id)
    game_prices = Map.new(games, fn g -> {g.game_id, g.price} end)

    # 200+ orders with varied patterns
    for _ <- 1..210 do
      customer_id = Enum.random(customer_ids)
      num_items = Enum.random(1..5)
      items = Enum.take_random(game_ids, num_items) |> Enum.uniq()

      order_items_spec =
        Enum.map(items, fn gid ->
          qty = Enum.random(1..3)
          price = Map.get(game_prices, gid, Decimal.new(10))
          %{game_id: gid, quantity: qty, unit_price: price}
        end)

      total =
        Enum.reduce(order_items_spec, Decimal.new(0), fn %{quantity: qty, unit_price: price}, acc ->
          Decimal.add(acc, Decimal.mult(price, qty))
        end)

      order_data = [
        %{
          customer_id: customer_id,
          total_amount: total,
          status: "completed",
          ordered_at: NaiveDateTime.add(now, -Enum.random(0..1000) * 3600),
          inserted_at: now,
          updated_at: now
        }
      ]

      {_, [%{order_id: order_id}]} =
        Repo.insert_all(Order, order_data,
          prefix: tenant,
          returning: [:order_id]
        )

      order_items =
        Enum.map(order_items_spec, fn %{game_id: gid, quantity: qty, unit_price: price} ->
          %{
            order_id: order_id,
            game_id: gid,
            quantity: qty,
            unit_price: price,
            inserted_at: now,
            updated_at: now
          }
        end)

      Repo.insert_all(OrderItem, order_items, prefix: tenant)
    end
  end
end

Seed.run()
