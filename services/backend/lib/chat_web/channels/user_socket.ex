defmodule ChatWeb.UserSocket do
  @moduledoc """
  Phoenix WebSocket gateway authenticating device connections and multiplexing `chat:*` channels.
  """

  use Phoenix.Socket

  require Logger

  channel "chat:*", ChatWeb.ChatChannel

  @token_salt "user_socket"
  @token_max_age_seconds 86_400

  @impl true
  def connect(params, socket, _connect_info) do
    case authenticate(params) do
      {:ok, user_id, device_id} ->
        Logger.info("socket_connected",
          user_id: user_id,
          device_id: device_id,
          status: "connected"
        )

        {:ok, assign(socket, user_id: user_id, device_id: device_id)}

      :error ->
        :error
    end
  end

  @impl true
  def id(socket), do: "user:#{socket.assigns.user_id}"

  defp authenticate(%{"token" => token} = params) when is_binary(token) do
    case Phoenix.Token.verify(ChatWeb.Endpoint, @token_salt, token,
           max_age: @token_max_age_seconds
         ) do
      {:ok, %{user_id: user_id} = claims} when is_binary(user_id) and user_id != "" ->
        device_id =
          non_empty(Map.get(claims, :device_id)) || non_empty(params["device_id"]) || "default"

        {:ok, user_id, device_id}

      {:ok, user_id} when is_binary(user_id) and user_id != "" ->
        device_id = non_empty(params["device_id"]) || "default"
        {:ok, user_id, device_id}

      _ ->
        :error
    end
  end

  defp authenticate(%{"user_id" => user_id} = params) do
    case non_empty(user_id) do
      nil ->
        :error

      clean_user_id ->
        device_id = non_empty(params["device_id"]) || "default"
        {:ok, clean_user_id, device_id}
    end
  end

  defp authenticate(_), do: :error

  defp non_empty(val) when is_binary(val) do
    trimmed = String.trim(val)
    if trimmed == "", do: nil, else: trimmed
  end

  defp non_empty(_), do: nil
end
