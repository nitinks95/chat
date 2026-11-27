defmodule ChatWeb.Endpoint do
  @moduledoc """
  Phoenix HTTP & WebSocket endpoint bound to the chat domain port block (3100–3199).
  """

  use Phoenix.Endpoint, otp_app: :chat

  plug Plug.RequestId

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json, ChatWeb.Plugs.ProtobufParser],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug Plug.MethodOverride
  plug Plug.Head
  plug ChatWeb.Router
end
