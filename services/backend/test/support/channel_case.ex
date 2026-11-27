defmodule ChatWeb.ChannelCase do
  @moduledoc """
  ExUnit case template for Phoenix Channel and WebSocket gateway tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      @endpoint ChatWeb.Endpoint

      import Phoenix.ChannelTest
      import ChatWeb.ChannelCase
    end
  end

  setup tags do
    Chat.DataCase.setup_sandbox(tags)
    :ok
  end
end
