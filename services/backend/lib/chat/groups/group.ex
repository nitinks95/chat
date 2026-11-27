defmodule Chat.Groups.Group do
  @moduledoc """
  Ecto schema for E2EE group metadata and roster epoch tracking.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :string, autogenerate: false}
  @foreign_key_type :string

  schema "groups" do
    field :name, :string
    field :created_by, :string
    field :epoch, :integer, default: 1

    has_many :memberships, Chat.Groups.Membership, foreign_key: :group_id

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(group, attrs) do
    group
    |> cast(attrs, [:id, :name, :created_by, :epoch])
    |> validate_required([:id, :name, :created_by, :epoch])
    |> validate_non_empty(:id)
    |> validate_non_empty(:name)
    |> validate_non_empty(:created_by)
    |> validate_number(:epoch, greater_than_or_equal_to: 1)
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
