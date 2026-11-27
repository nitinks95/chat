defmodule Chat.CryptoKeys.OneTimePrekey do
  @moduledoc """
  Ecto schema for a single-use X3DH one-time prekey (OPK).
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Chat.CryptoKeys.PrekeyBundle

  @max_uint32 4_294_967_295

  schema "one_time_prekeys" do
    field :key_id, :integer
    field :public_key, :binary

    belongs_to :bundle, PrekeyBundle

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(opk, attrs) do
    opk
    |> cast(attrs, [:bundle_id, :key_id, :public_key])
    |> validate_required([:bundle_id, :key_id, :public_key])
    |> validate_number(:key_id, greater_than_or_equal_to: 0, less_than_or_equal_to: @max_uint32)
    |> validate_non_empty_binary(:public_key)
    |> foreign_key_constraint(:bundle_id)
    |> unique_constraint([:bundle_id, :key_id])
  end

  defp validate_non_empty_binary(changeset, field) do
    validate_change(changeset, field, fn ^field, value ->
      if is_binary(value) and byte_size(value) > 0 do
        []
      else
        [{field, "must be a non-empty binary"}]
      end
    end)
  end
end
