defmodule GameVaultWeb.PageController do
  use GameVaultWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
