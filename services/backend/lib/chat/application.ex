defmodule Chat.Application do
  @moduledoc """
  OTP supervision tree for the untrusted E2EE chat backend.
  """

  use Application

  @impl true
  def start(_type, _args) do
    ChatWeb.Endpoint.validate_port_config!()

    children = [
      Chat.Repo,
      {Phoenix.PubSub, name: Chat.PubSub},
      Chat.Presence,
      Chat.Messages.RouteCache,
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
