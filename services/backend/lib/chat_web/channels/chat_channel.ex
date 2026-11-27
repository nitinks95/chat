defmodule ChatWeb.ChatChannel do
  @moduledoc """
  Per-connection Phoenix Channel handling blind message routing, offline queue flushing,
  and delivery/read receipt forwarding.

  Enforces strict metadata-only logging (`msg_id`, `from`, `to`, `type`, `status`);
  message content and ciphertext bytes are never logged or traced.
  """

  use Phoenix.Channel, log_handle_in: false

  require Logger

  alias Chat.Groups
  alias Chat.Messages.Queue
  alias Chat.Presence
  alias Chat.Protocol.V1.{EncryptedGroupMessage, Envelope, ReceiptMessage}

  @valid_receipt_types ~w(SENT DELIVERED READ)

  @impl true
  def join("chat:" <> target_user_id, _payload, socket) do
    user_id = socket.assigns[:user_id]
    device_id = socket.assigns[:device_id] || "default"

    if is_binary(user_id) and user_id != "" and user_id == target_user_id do
      {:ok, _ref} =
        Presence.track(self(), "chat:#{target_user_id}", device_id, %{
          online_at: System.system_time(:millisecond)
        })

      send(self(), :after_join)

      Logger.info("channel_joined",
        user_id: user_id,
        device_id: device_id,
        status: "joined"
      )

      {:ok, socket}
    else
      {:error, %{reason: "unauthorized"}}
    end
  end

  @impl true
  def handle_info(:after_join, socket) do
    user_id = socket.assigns.user_id

    for entry <- Queue.list_pending(user_id, "message") do
      Queue.record_route(entry.message_id, entry.sender_id)

      push_inbound_message(socket, %{
        id: entry.message_id,
        from: entry.sender_id,
        payload: entry.payload,
        format: entry.payload_format
      })

      Logger.info("queued_message_flushed",
        msg_id: entry.message_id,
        from: entry.sender_id,
        to: user_id,
        type: entry.payload_format,
        status: "flushed"
      )
    end

    for entry <- Queue.list_pending(user_id, "receipt") do
      case Jason.decode(entry.payload) do
        {:ok, %{"id" => msg_id, "from" => from_id, "type" => event_type}} ->
          push(socket, "receipt:inbound", %{id: msg_id, from: from_id, type: event_type})
          Queue.acknowledge_receipt(entry.message_id, user_id)

          Logger.info("queued_receipt_flushed",
            msg_id: msg_id,
            from: from_id,
            to: user_id,
            type: event_type,
            status: "flushed"
          )

        _ ->
          Queue.acknowledge_receipt(entry.message_id, user_id)
      end
    end

    for entry <- Queue.list_pending(user_id, "group_event") do
      case Jason.decode(entry.payload) do
        {:ok,
         %{
           "type" => event_type,
           "group_id" => group_id,
           "epoch" => epoch,
           "removed_user_id" => removed_user_id,
           "actor_user_id" => actor_user_id
         }} ->
          push(socket, "group:event", %{
            type: event_type,
            group_id: group_id,
            epoch: epoch,
            removed_user_id: removed_user_id,
            actor_user_id: actor_user_id
          })

          Queue.acknowledge_group_event(entry.message_id, user_id)

        _ ->
          Queue.acknowledge_group_event(entry.message_id, user_id)
      end
    end

    {:noreply, socket}
  end

  def handle_info({:deliver_message, message}, socket) do
    push_inbound_message(socket, message)
    {:noreply, socket}
  end

  def handle_info({:deliver_receipt, receipt}, socket) do
    push(socket, "receipt:inbound", receipt)
    {:noreply, socket}
  end

  def handle_info({:group_event, event}, socket) do
    push(socket, "group:event", event)
    {:noreply, socket}
  end

  @impl true
  def handle_in("message:send", {:binary, raw_bytes}, socket) when is_binary(raw_bytes) do
    sender_id = socket.assigns.user_id

    case Protox.decode(raw_bytes, Envelope) do
      {:ok, %Envelope{source_device_id: src_device} = env} ->
        allowed_devices =
          [socket.assigns[:user_id], socket.assigns[:device_id]]
          |> Enum.reject(&(is_nil(&1) or &1 == ""))

        if src_device not in allowed_devices do
          {:reply, {:error, %{reason: "invalid_source_device"}}, socket}
        else
          case env.payload do
            {:receipt, %ReceiptMessage{} = receipt} ->
              handle_proto_receipt(receipt, env.destination_id, sender_id, socket)

            {:encrypted_group, %EncryptedGroupMessage{} = group_msg} ->
              with msg_id when is_binary(msg_id) <- non_empty(env.message_id),
                   group_id when is_binary(group_id) <-
                     non_empty(group_msg.group_id) || non_empty(env.destination_id) do
                fan_out_and_reply(sender_id, group_id, msg_id, raw_bytes, "protobuf_binary", socket)
              else
                _ -> {:reply, {:error, %{reason: "invalid_envelope"}}, socket}
              end

            payload when not is_nil(payload) ->
              with msg_id when is_binary(msg_id) <- non_empty(env.message_id),
                   recipient_id when is_binary(recipient_id) <- non_empty(env.destination_id) do
                dispatch_and_reply(
                  sender_id,
                  recipient_id,
                  msg_id,
                  raw_bytes,
                  "protobuf_binary",
                  socket
                )
              else
                _ -> {:reply, {:error, %{reason: "invalid_envelope"}}, socket}
              end

            _ ->
              {:reply, {:error, %{reason: "invalid_envelope"}}, socket}
          end
        end

      {:error, _reason} ->
        {:reply, {:error, %{reason: "invalid_protobuf"}}, socket}
    end
  end

  def handle_in("message:send", params, socket) when is_map(params) do
    sender_id = socket.assigns.user_id

    case optional_string(params, ["group_id"]) do
      nil ->
        with {:ok, msg_id} <- extract_string(params, ["id", "message_id"]),
             {:ok, recipient_id} <- extract_string(params, ["to", "recipient_id"]),
             {:ok, payload_bin} <- extract_payload(params) do
          dispatch_and_reply(sender_id, recipient_id, msg_id, payload_bin, "raw", socket)
        else
          {:error, reason} ->
            {:reply, {:error, %{reason: to_string(reason)}}, socket}
        end

      group_id ->
        with {:ok, msg_id} <- extract_string(params, ["id", "message_id"]),
             {:ok, payload_bin} <- extract_payload(params) do
          fan_out_and_reply(sender_id, group_id, msg_id, payload_bin, "raw", socket)
        else
          {:error, reason} ->
            {:reply, {:error, %{reason: to_string(reason)}}, socket}
        end
    end
  end

  def handle_in("receipt:ack", {:binary, raw_bytes}, socket) when is_binary(raw_bytes) do
    sender_id = socket.assigns.user_id

    case Protox.decode(raw_bytes, Envelope) do
      {:ok, %Envelope{payload: {:receipt, %ReceiptMessage{} = receipt}} = env} ->
        handle_proto_receipt(receipt, env.destination_id, sender_id, socket)

      _ ->
        {:reply, {:error, %{reason: "invalid_receipt_protobuf"}}, socket}
    end
  end

  def handle_in("receipt:ack", params, socket) when is_map(params) do
    acknowledger_id = socket.assigns.user_id

    with {:ok, msg_id} <- extract_string(params, ["id", "message_id"]),
         {:ok, event_type} <- extract_receipt_type(params) do
      explicit_to = optional_string(params, ["to", "recipient_id"])
      process_receipt_ack(msg_id, event_type, acknowledger_id, explicit_to, socket)
    else
      {:error, reason} ->
        {:reply, {:error, %{reason: to_string(reason)}}, socket}
    end
  end

  @doc """
  Routes an opaque payload to `recipient_id`: delivers immediately via PubSub if
  the recipient is active in `Chat.Presence`, otherwise persists to `Chat.Messages.Queue`.
  """
  @spec dispatch_message(String.t() | nil, String.t(), String.t(), binary(), String.t()) ::
          {:ok, :dispatched | :queued} | {:error, term()}
  def dispatch_message(sender_id, recipient_id, msg_id, payload_bin, format \\ "raw") do
    Queue.record_route(msg_id, sender_id)

    if Presence.online?(recipient_id) do
      Phoenix.PubSub.broadcast(
        Chat.PubSub,
        "chat:#{recipient_id}",
        {:deliver_message, %{id: msg_id, from: sender_id, payload: payload_bin, format: format}}
      )

      Logger.info("message_dispatched",
        msg_id: msg_id,
        from: sender_id,
        to: recipient_id,
        type: format,
        status: "dispatched"
      )

      {:ok, :dispatched}
    else
      case Queue.enqueue(msg_id, recipient_id, payload_bin,
             sender_id: sender_id,
             payload_format: format
           ) do
        :ok -> {:ok, :queued}
        error -> error
      end
    end
  end

  defp dispatch_and_reply(sender_id, recipient_id, msg_id, payload_bin, format, socket) do
    case dispatch_message(sender_id, recipient_id, msg_id, payload_bin, format) do
      {:ok, _outcome} ->
        {:reply, {:ok, %{status: "ACCEPTED", id: msg_id}}, socket}

      {:error, _reason} ->
        {:reply, {:error, %{reason: "enqueue_failed"}}, socket}
    end
  end

  defp fan_out_and_reply(sender_id, group_id, msg_id, payload_bin, format, socket) do
    case Groups.fan_out_group_message(sender_id, group_id, msg_id, payload_bin, format: format) do
      :ok ->
        {:reply, {:ok, %{status: "ACCEPTED", id: msg_id}}, socket}

      {:error, :unauthorized} ->
        {:reply, {:error, %{reason: "unauthorized"}}, socket}

      {:error, _reason} ->
        {:reply, {:error, %{reason: "fan_out_failed"}}, socket}
    end
  end

  defp handle_proto_receipt(%ReceiptMessage{} = receipt, destination_id, acknowledger_id, socket) do
    event_type = Atom.to_string(receipt.event_type)

    case non_empty(receipt.message_id) do
      msg_id when is_binary(msg_id) and event_type in @valid_receipt_types ->
        explicit_to = non_empty(destination_id)
        process_receipt_ack(msg_id, event_type, acknowledger_id, explicit_to, socket)

      _ ->
        {:reply, {:error, %{reason: "invalid_receipt"}}, socket}
    end
  end

  defp process_receipt_ack(msg_id, event_type, acknowledger_id, explicit_to, socket) do
    if event_type == "DELIVERED" do
      Queue.acknowledge_delivery(msg_id, acknowledger_id)
    end

    target_sender = explicit_to || Queue.lookup_sender(msg_id)

    if is_binary(target_sender) and target_sender != "" do
      receipt_payload = %{id: msg_id, from: acknowledger_id, type: event_type}

      if Presence.online?(target_sender) do
        Phoenix.PubSub.broadcast(
          Chat.PubSub,
          "chat:#{target_sender}",
          {:deliver_receipt, receipt_payload}
        )
      else
        Queue.enqueue(
          "#{msg_id}:#{event_type}:#{acknowledger_id}",
          target_sender,
          Jason.encode!(receipt_payload),
          sender_id: acknowledger_id,
          kind: "receipt",
          payload_format: "raw"
        )
      end
    end

    Logger.info("receipt_forwarded",
      msg_id: msg_id,
      from: acknowledger_id,
      to: target_sender,
      type: event_type,
      status: "acked"
    )

    {:reply, {:ok, %{status: "ACKED", id: msg_id}}, socket}
  end

  defp push_inbound_message(socket, %{format: "protobuf_binary", payload: bin}) do
    push(socket, "message:inbound", {:binary, bin})
  end

  defp push_inbound_message(socket, %{id: id, from: from, payload: payload}) do
    base = if is_binary(from) and from != "", do: %{id: id, from: from}, else: %{id: id}

    outbound =
      if socket.serializer == Phoenix.ChannelTest.NoopSerializer or String.valid?(payload) do
        Map.put(base, :payload, payload)
      else
        Map.put(base, :payload_b64, Base.encode64(payload))
      end

    push(socket, "message:inbound", outbound)
  end

  defp extract_string(params, keys) do
    case optional_string(params, keys) do
      nil -> {:error, :"missing_#{hd(keys)}"}
      val -> {:ok, val}
    end
  end

  defp optional_string(params, keys) do
    Enum.find_value(keys, fn key ->
      non_empty(Map.get(params, key))
    end)
  end

  defp non_empty(val) when is_binary(val) do
    trimmed = String.trim(val)
    if trimmed == "", do: nil, else: trimmed
  end

  defp non_empty(_), do: nil

  defp extract_payload(%{"payload" => payload}) when is_binary(payload), do: {:ok, payload}

  defp extract_payload(%{"payload_b64" => b64}) when is_binary(b64) do
    case Base.decode64(b64) do
      {:ok, bin} -> {:ok, bin}
      :error -> {:error, :invalid_payload_b64}
    end
  end

  defp extract_payload(_), do: {:error, :missing_payload}

  defp extract_receipt_type(params) do
    raw_type = Map.get(params, "type") || Map.get(params, "event_type")

    normalized =
      cond do
        is_binary(raw_type) ->
          String.upcase(String.trim(raw_type))

        is_atom(raw_type) and not is_nil(raw_type) ->
          raw_type |> Atom.to_string() |> String.upcase()

        true ->
          ""
      end

    if normalized in @valid_receipt_types do
      {:ok, normalized}
    else
      {:error, :invalid_receipt_type}
    end
  end
end
