defmodule Chat.Messages.Queue do
  @moduledoc """
  Durable store-and-forward queue backed by SQLite `messages_queue`.

  Stores opaque encrypted payloads strictly until the target recipient confirms
  delivery (`DELIVERED`), ensuring per-recipient isolation and idempotent retries.
  Never logs payload bytes or ciphertext.
  """

  import Ecto.Query, warn: false
  require Logger

  alias Chat.Messages.{QueuedMessage, RouteCache}
  alias Chat.Repo

  @doc """
  Enqueues an opaque payload for an offline recipient.

  Idempotent on `(message_id, recipient_id, kind)` so client retries never create
  duplicate deliveries.
  """
  @spec enqueue(String.t(), String.t(), binary(), keyword()) :: :ok | {:error, term()}
  def enqueue(message_id, recipient_id, payload, opts \\ [])

  def enqueue(message_id, recipient_id, payload, opts)
      when is_binary(message_id) and is_binary(recipient_id) and is_binary(payload) do
    sender_id = Keyword.get(opts, :sender_id)
    kind = Keyword.get(opts, :kind, "message")
    payload_format = Keyword.get(opts, :payload_format, "raw")

    attrs = %{
      message_id: message_id,
      recipient_id: recipient_id,
      sender_id: sender_id,
      payload: payload,
      kind: kind,
      payload_format: payload_format,
      state: "pending"
    }

    changeset = QueuedMessage.changeset(%QueuedMessage{}, attrs)

    if changeset.valid? do
      if is_binary(sender_id) and sender_id != "" and kind == "message" do
        RouteCache.put(message_id, sender_id)
      end

      case Repo.insert(changeset,
             log: false,
             on_conflict: :nothing,
             conflict_target: [:message_id, :recipient_id, :kind]
           ) do
        {:ok, _record} ->
          Logger.info("message_queued",
            msg_id: message_id,
            from: sender_id,
            to: recipient_id,
            type: kind,
            status: "queued"
          )

          :ok

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, changeset}
    end
  end

  def enqueue(_message_id, _recipient_id, _payload, _opts) do
    {:error, :invalid_arguments}
  end

  @doc """
  Returns the count of pending queued chat messages for `recipient_id`.
  """
  @spec pending_count(String.t()) :: non_neg_integer()
  def pending_count(recipient_id) when is_binary(recipient_id) do
    Repo.aggregate(
      from(q in QueuedMessage,
        where: q.recipient_id == ^recipient_id and q.kind == "message"
      ),
      :count,
      :id,
      log: false
    )
  end

  def pending_count(_), do: 0

  @doc """
  Lists pending queued entries for `recipient_id` in FIFO order without deleting them.
  """
  @spec list_pending(String.t(), String.t()) :: [QueuedMessage.t()]
  def list_pending(recipient_id, kind \\ "message") when is_binary(recipient_id) do
    from(q in QueuedMessage,
      where: q.recipient_id == ^recipient_id and q.kind == ^kind,
      order_by: [asc: q.inserted_at, asc: q.id]
    )
    |> Repo.all(log: false)
  end

  @doc """
  Purges the queued message copy for `(message_id, recipient_id)` upon `DELIVERED` ACK.
  """
  @spec acknowledge_delivery(String.t(), String.t()) :: :ok
  def acknowledge_delivery(message_id, recipient_id)
      when is_binary(message_id) and is_binary(recipient_id) do
    {deleted_count, _} =
      from(q in QueuedMessage,
        where:
          q.message_id == ^message_id and q.recipient_id == ^recipient_id and q.kind == "message"
      )
      |> Repo.delete_all(log: false)

    Logger.info("message_acknowledged",
      msg_id: message_id,
      to: recipient_id,
      status: if(deleted_count > 0, do: "purged", else: "acked_noop")
    )

    :ok
  end

  def acknowledge_delivery(_message_id, _recipient_id), do: :ok

  @doc """
  Purges a queued offline receipt once delivered to the reconnected sender.
  """
  @spec acknowledge_receipt(String.t(), String.t()) :: :ok
  def acknowledge_receipt(message_id, recipient_id)
      when is_binary(message_id) and is_binary(recipient_id) do
    from(q in QueuedMessage,
      where:
        q.message_id == ^message_id and q.recipient_id == ^recipient_id and q.kind == "receipt"
    )
    |> Repo.delete_all(log: false)

    :ok
  end

  @doc """
  Purges a queued offline group event once flushed to the reconnected member.
  """
  @spec acknowledge_group_event(String.t(), String.t()) :: :ok
  def acknowledge_group_event(message_id, recipient_id)
      when is_binary(message_id) and is_binary(recipient_id) do
    from(q in QueuedMessage,
      where:
        q.message_id == ^message_id and q.recipient_id == ^recipient_id and
          q.kind == "group_event"
    )
    |> Repo.delete_all(log: false)

    :ok
  end

  @doc """
  Records `message_id -> sender_id` for receipt return routing.
  """
  @spec record_route(String.t(), String.t() | nil) :: :ok
  def record_route(message_id, sender_id) do
    RouteCache.put(message_id, sender_id)
  end

  @doc """
  Resolves the original `sender_id` for `message_id` from cache or queued metadata.
  """
  @spec lookup_sender(String.t()) :: String.t() | nil
  def lookup_sender(message_id) when is_binary(message_id) do
    case RouteCache.get(message_id) do
      nil ->
        from(q in QueuedMessage,
          where: q.message_id == ^message_id and not is_nil(q.sender_id),
          select: q.sender_id,
          limit: 1
        )
        |> Repo.one(log: false)

      sender_id ->
        sender_id
    end
  end

  def lookup_sender(_), do: nil
end
