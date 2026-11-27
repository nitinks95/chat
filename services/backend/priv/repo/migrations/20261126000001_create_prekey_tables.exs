defmodule Chat.Repo.Migrations.CreatePrekeyTables do
  use Ecto.Migration

  def change do
    create table(:prekey_bundles) do
      add :user_id, :string, null: false
      add :device_id, :string, null: false
      add :identity_key, :binary, null: false
      add :signed_prekey, :binary, null: false
      add :signed_prekey_sig, :binary, null: false

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:prekey_bundles, [:user_id, :device_id])
    create index(:prekey_bundles, [:user_id])

    create table(:one_time_prekeys) do
      add :bundle_id, references(:prekey_bundles, on_delete: :delete_all), null: false
      add :key_id, :integer, null: false
      add :public_key, :binary, null: false

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:one_time_prekeys, [:bundle_id, :key_id])
    create index(:one_time_prekeys, [:bundle_id, :key_id, :id])
  end
end
