defmodule Chat.Application do
  @moduledoc """
  OTP supervision tree for the untrusted E2EE chat backend.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      Chat.Repo,
      {Phoenix.PubSub, name: Chat.PubSub},
      ChatWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: Chat.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    ChatWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
