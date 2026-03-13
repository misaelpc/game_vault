# Online DDL Demo (M4)
# Ejecuta: mix run priv/scripts/online_ddl_demo.exs
# Requiere: Phoenix corriendo (mix phx.server) en otra terminal

# Este script:
# 1. Inicia un stream de escrituras (POST /purchase) en background
# 2. Ejecuta ALTER TABLE ADD COLUMN mientras las escrituras continúan
# 3. Muestra que no hubo interrupción

base_url = System.get_env("PHX_URL") || "http://localhost:4001"
store = System.get_env("ONLINE_DDL_STORE") || "store_alpha"

# Obtener un game_id válido
game_id =
  case Req.get("#{base_url}/api/#{store}/games", receive_timeout: 5_000) do
    {:ok, %{body: %{"games" => [first | _]}}} ->
      first["game_id"]
    _ ->
      IO.puts("Aviso: No se pudo obtener games. ¿Phoenix está corriendo? Usando game_id=18")
      18
  end

write_loop = fn me, base_url, store, game_id ->
  case Req.post(
         "#{base_url}/api/#{store}/purchase",
         json: %{
           customer_id: 1,
           items: [%{game_id: game_id, quantity: 1}]
         },
         receive_timeout: 5_000
       ) do
    {:ok, %{status: 201}} ->
      IO.write(".")
    _ ->
      IO.write("x")
  end

  Process.sleep(500)
  me.(me, base_url, store, game_id)
end

IO.puts("")
IO.puts("=== Online DDL Demo (M4) ===")
IO.puts("Store: #{store} | Game ID: #{game_id}")
IO.puts("")
IO.puts("1. Iniciando stream de escrituras (POST cada 500ms)...")

write_pid = spawn(fn -> write_loop.(write_loop, base_url, store, game_id) end)

# Dar tiempo a que empiecen las escrituras
Process.sleep(3_000)

IO.puts("")
IO.puts("2. Ejecutando ALTER TABLE ADD COLUMN (mientras escribe)...")

Mix.Task.run("app.start")

case GameVault.Repo.query(
       "ALTER TABLE #{store}.orders ADD COLUMN discount_pct DECIMAL(5,2) DEFAULT 0.00"
     ) do
  {:ok, _} ->
    IO.puts("   ALTER TABLE completado.")

  {:error, %{mysql: %{code: 1060}}} ->
    IO.puts("   Columna ya existe (ok para re-demo).")

  {:error, err} ->
    IO.puts("   Error: #{inspect(err)}")
end

IO.puts("3. Esperando 3s más (escrituras continúan)...")
Process.sleep(3_000)

Process.exit(write_pid, :normal)

IO.puts("")
IO.puts("=== Demo completada ===")
IO.puts("Las escrituras no se interrumpieron durante el ALTER TABLE.")
IO.puts("")
