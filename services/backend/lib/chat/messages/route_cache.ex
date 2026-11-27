defmodule Chat.Messages.RouteCache do
  @moduledoc """
  Lightweight in-memory ETS routing cache mapping `message_id -> sender_id` so
  delivery and read receipts can be routed back to the original sender even when
  messages were dispatched live (without hitting `messages_queue`) or after
  delivery purged the queued copy.

  Stores only routing IDs; never stores payloads or ciphertext.
  """

  use GenServer

  @table :chat_message_routes
  @ttl_seconds 86_400
  @sweep_interval_ms 300_000

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records `message_id -> sender_id` in the routing cache.
  """
  @spec put(String.t(), String.t() | nil) :: :ok
  def put(message_id, sender_id)
      when is_binary(message_id) and is_binary(sender_id) and sender_id != "" do
    if :ets.whereis(@table) != :undefined do
      :ets.insert(@table, {message_id, sender_id, System.monotonic_time(:second)})
    end

    :ok
  end

  def put(_message_id, _sender_id), do: :ok

  @doc """
  Looks up the `sender_id` associated with `message_id`, or `nil`.
  """
  @spec get(String.t()) :: String.t() | nil
  def get(message_id) when is_binary(message_id) do
    if :ets.whereis(@table) != :undefined do
      case :ets.lookup(@table, message_id) do
        [{^message_id, sender_id, _ts}] -> sender_id
        [] -> nil
      end
    else
      nil
    end
  end

  def get(_), do: nil

  @impl true
  def init(_opts) do
    :ets.new(@table, [
      :set,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    schedule_sweep()
    {:ok, %{}}
  end

  @impl true
  def handle_info(:sweep, state) do
    cutoff = System.monotonic_time(:second) - @ttl_seconds
    :ets.select_delete(@table, [{{:_, :_, :"$1"}, [{:<, :"$1", cutoff}], [true]}])
    schedule_sweep()
    {:noreply, state}
  end

  defp schedule_sweep do
    Process.send_after(self(), :sweep, @sweep_interval_ms)
  end
end
