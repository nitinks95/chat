defmodule Chat.Repo.Migrations.CreateMessagesQueue do
  use Ecto.Migration

  def change do
    create table(:messages_queue) do
      add :message_id, :string, null: false
      add :recipient_id, :string, null: false
      add :sender_id, :string
      add :payload, :binary, null: false
      add :kind, :string, null: false, default: "message"
      add :payload_format, :string, null: false, default: "raw"
      add :state, :string, null: false, default: "pending"

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:messages_queue, [:message_id, :recipient_id, :kind])
    create index(:messages_queue, [:recipient_id, :kind, :inserted_at, :id])
    create index(:messages_queue, [:message_id])
  end
end
