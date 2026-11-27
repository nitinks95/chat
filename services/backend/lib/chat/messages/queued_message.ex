defmodule Chat.Messages.QueuedMessage do
  @moduledoc """
  Ecto schema for opaque store-and-forward envelopes queued for offline recipients.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @valid_kinds ~w(message receipt group_event)
  @valid_formats ~w(raw protobuf_binary)
  @valid_states ~w(pending delivered)

  schema "messages_queue" do
    field :message_id, :string
    field :recipient_id, :string
    field :sender_id, :string
    field :payload, :binary
    field :kind, :string, default: "message"
    field :payload_format, :string, default: "raw"
    field :state, :string, default: "pending"

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(record, attrs) do
    record
    |> cast(attrs, [
      :message_id,
      :recipient_id,
      :sender_id,
      :payload,
      :kind,
      :payload_format,
      :state
    ])
    |> validate_required([:message_id, :recipient_id, :payload, :kind, :payload_format, :state])
    |> validate_non_empty_string(:message_id)
    |> validate_non_empty_string(:recipient_id)
    |> validate_inclusion(:kind, @valid_kinds)
    |> validate_inclusion(:payload_format, @valid_formats)
    |> validate_inclusion(:state, @valid_states)
    |> validate_binary_payload(:payload)
  end

  defp validate_non_empty_string(changeset, field) do
    validate_change(changeset, field, fn _, value ->
      if is_binary(value) and String.trim(value) != "" do
        []
      else
        [{field, "must be a non-empty string"}]
      end
    end)
  end

  defp validate_binary_payload(changeset, field) do
    validate_change(changeset, field, fn _, value ->
      if is_binary(value) do
        []
      else
        [{field, "must be a binary"}]
      end
    end)
  end
end
