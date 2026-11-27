defmodule ChatWeb.Endpoint do
  @moduledoc """
  Phoenix HTTP & WebSocket endpoint bound to the chat domain port block (3100–3199).
  """

  use Phoenix.Endpoint, otp_app: :chat

  @default_port 3100
  @allowed_port_range 3100..3199

  socket "/socket", ChatWeb.UserSocket,
    websocket: [connect_info: [:peer_data, :x_headers]],
    longpoll: false

  plug Plug.RequestId

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json, ChatWeb.Plugs.ProtobufParser],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug Plug.MethodOverride
  plug Plug.Head
  plug ChatWeb.Router

  @doc """
  Enforces that `ChatWeb.Endpoint` is configured within the chat domain port block (`3100..3199`),
  defaulting to `3100` when no HTTP port is explicitly set.
  """
  @spec validate_port_config!() :: :ok
  def validate_port_config! do
    endpoint_cfg = Application.get_env(:chat, __MODULE__, [])

    case Keyword.get(endpoint_cfg, :http) do
      http when is_list(http) ->
        port = Keyword.get(http, :port, @default_port)

        unless is_integer(port) and port in @allowed_port_range do
          raise ArgumentError,
                "ChatWeb.Endpoint port must be within 3100..3199, got: #{inspect(port)}"
        end

        if is_nil(Keyword.get(http, :port)) do
          updated_http = Keyword.put(http, :port, @default_port)
          Application.put_env(:chat, __MODULE__, Keyword.put(endpoint_cfg, :http, updated_http))
        end

        :ok

      _ ->
        :ok
    end
  end
end
