defmodule Chat.Groups.Membership do
  @moduledoc """
  Ecto schema for per-group member roles and active/removed lifecycle state.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @valid_roles ~w(admin member)
  @valid_statuses ~w(active removed)

  schema "group_memberships" do
    field :user_id, :string
    field :role, :string, default: "member"
    field :status, :string, default: "active"
    field :removed_at, :utc_datetime_usec

    belongs_to :group, Chat.Groups.Group, type: :string

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(membership, attrs) do
    membership
    |> cast(attrs, [:group_id, :user_id, :role, :status, :removed_at])
    |> validate_required([:group_id, :user_id, :role, :status])
    |> validate_non_empty(:group_id)
    |> validate_non_empty(:user_id)
    |> validate_inclusion(:role, @valid_roles)
    |> validate_inclusion(:status, @valid_statuses)
  end

  defp validate_non_empty(changeset, field) do
    validate_change(changeset, field, fn _, value ->
      if is_binary(value) and String.trim(value) != "" do
        []
      else
        [{field, "must be a non-empty string"}]
      end
    end)
  end
end
