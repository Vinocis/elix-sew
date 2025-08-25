defmodule ElixSewWeb.PageController do
  use ElixSewWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
