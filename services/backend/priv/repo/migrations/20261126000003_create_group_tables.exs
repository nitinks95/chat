defmodule Chat.Repo.Migrations.CreateGroupTables do
  use Ecto.Migration

  def change do
    create table(:groups, primary_key: false) do
      add :id, :string, primary_key: true
      add :name, :string, null: false
      add :created_by, :string, null: false
      add :epoch, :integer, null: false, default: 1

      timestamps(type: :utc_datetime_usec)
    end

    create table(:group_memberships) do
      add :group_id, references(:groups, type: :string, on_delete: :delete_all), null: false
      add :user_id, :string, null: false
      add :role, :string, null: false, default: "member"
      add :status, :string, null: false, default: "active"
      add :removed_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:group_memberships, [:group_id, :user_id])
    create index(:group_memberships, [:group_id, :status])
    create index(:group_memberships, [:user_id, :status])
  end
end
