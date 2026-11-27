defmodule ChatWeb.ConnCase do
  @moduledoc """
  ExUnit case template for Phoenix HTTP endpoint tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      @endpoint ChatWeb.Endpoint

      import Plug.Conn
      import Phoenix.ConnTest
      import ChatWeb.ConnCase
    end
  end

  setup tags do
    Chat.DataCase.setup_sandbox(tags)
    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end
end
