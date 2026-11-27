defmodule Chat.Presence do
  @moduledoc """
  Tracks online user/device WebSocket channel processes via Phoenix Presence.
  """

  use Phoenix.Presence,
    otp_app: :chat,
    pubsub_server: Chat.PubSub

  @doc """
  Returns `true` if `user_id` currently has at least one active channel process.
  """
  @spec online?(String.t()) :: boolean()
  def online?(user_id) when is_binary(user_id) and user_id != "" do
    map_size(list("chat:#{user_id}")) > 0
  end

  def online?(_), do: false
end
