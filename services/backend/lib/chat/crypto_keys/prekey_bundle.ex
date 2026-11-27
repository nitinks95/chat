defmodule Chat.CryptoKeys.PrekeyBundle do
  @moduledoc """
  Ecto schema for a user device's public X3DH prekey bundle.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Chat.CryptoKeys.OneTimePrekey

  schema "prekey_bundles" do
    field :user_id, :string
    field :device_id, :string
    field :identity_key, :binary
    field :signed_prekey, :binary
    field :signed_prekey_sig, :binary

    has_many :one_time_prekeys, OneTimePrekey, foreign_key: :bundle_id

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:user_id, :device_id, :identity_key, :signed_prekey, :signed_prekey_sig]

  def changeset(bundle, attrs) do
    bundle
    |> cast(attrs, @required_fields)
    |> validate_required(@required_fields)
    |> validate_non_empty_string(:user_id)
    |> validate_non_empty_string(:device_id)
    |> validate_non_empty_binary(:identity_key)
    |> validate_non_empty_binary(:signed_prekey)
    |> validate_non_empty_binary(:signed_prekey_sig)
    |> unique_constraint([:user_id, :device_id])
  end

  defp validate_non_empty_string(changeset, field) do
    validate_change(changeset, field, fn ^field, value ->
      if is_binary(value) and String.trim(value) != "" do
        []
      else
        [{field, "must be a non-empty string"}]
      end
    end)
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
