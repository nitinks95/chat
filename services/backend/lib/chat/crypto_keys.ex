defmodule Chat.CryptoKeys do
  @moduledoc """
  Public Prekey Directory context for X3DH session establishment.

  Stores only public identity keys, signed prekeys, signatures, and pools of
  single-use one-time prekeys (OPKs). Never handles or stores private keys,
  and never logs key material.
  """

  import Ecto.Query, warn: false
  require Logger

  alias Chat.CryptoKeys.{OneTimePrekey, PrekeyBundle}
  alias Chat.Protocol.V1.PrekeyBundle, as: ProtoPrekeyBundle
  alias Chat.Protocol.V1.PrekeyBundle.OneTimePrekey, as: ProtoOneTimePrekey
  alias Chat.Repo

  @low_opk_threshold 20

  @type opk_entry :: %{key_id: non_neg_integer(), public_key: binary()}
  @type fetched_bundle :: %{
          user_id: String.t(),
          device_id: String.t(),
          identity_key: binary(),
          signed_prekey: binary(),
          signed_prekey_sig: binary(),
          consumed_opk: opk_entry() | nil,
          remaining_opk_count: non_neg_integer()
        }

  @doc """
  Registers or updates a device's public prekey bundle and its one-time prekey pool.

  Accepts either a normalized/string-keyed map or a `%Chat.Protocol.V1.PrekeyBundle{}` struct.
  If the `identity_key` changes for an existing `(user_id, device_id)`, all previously
  registered OPKs for that bundle are purged before inserting the new pool.
  """
  @spec register_prekey_bundle(String.t(), String.t(), map() | ProtoPrekeyBundle.t()) ::
          {:ok, map()} | {:error, term()}
  def register_prekey_bundle(user_id, device_id, bundle_params)
      when is_binary(user_id) and is_binary(device_id) do
    with {:ok, attrs} <- normalize_bundle_params(bundle_params) do
      do_register_prekey_bundle(user_id, device_id, attrs)
    end
  end

  def register_prekey_bundle(_user_id, _device_id, _bundle_params) do
    {:error, :invalid_arguments}
  end

  @doc """
  Convenience alias for `register_prekey_bundle/3`.
  """
  defdelegate register_bundle(user_id, device_id, bundle_params),
    to: __MODULE__,
    as: :register_prekey_bundle

  @doc """
  Fetches a user's active prekey bundle and atomically consumes one OPK if available.

  Returns `{:ok, bundle_with_single_opk}` (with `consumed_opk: nil` when the OPK pool is
  depleted) or `{:error, :not_found}` if the user has no registered bundle.
  """
  @spec fetch_prekey_bundle(String.t()) :: {:ok, fetched_bundle()} | {:error, :not_found}
  def fetch_prekey_bundle(user_id) when is_binary(user_id) do
    do_fetch_prekey_bundle(user_id, nil)
  end

  def fetch_prekey_bundle(_), do: {:error, :not_found}

  @doc """
  Fetches a specific device's prekey bundle and atomically consumes one OPK if available.
  """
  @spec fetch_prekey_bundle(String.t(), String.t()) ::
          {:ok, fetched_bundle()} | {:error, :not_found}
  def fetch_prekey_bundle(user_id, device_id)
      when is_binary(user_id) and is_binary(device_id) do
    do_fetch_prekey_bundle(user_id, device_id)
  end

  def fetch_prekey_bundle(_, _), do: {:error, :not_found}

  @doc """
  Convenience aliases for `fetch_prekey_bundle/1` and `fetch_prekey_bundle/2`.
  """
  defdelegate fetch_bundle(user_id), to: __MODULE__, as: :fetch_prekey_bundle
  defdelegate fetch_bundle(user_id, device_id), to: __MODULE__, as: :fetch_prekey_bundle

  @doc """
  Converts a fetched bundle map into a `%Chat.Protocol.V1.PrekeyBundle{}` Protobuf struct.
  """
  @spec to_proto_bundle(fetched_bundle()) :: ProtoPrekeyBundle.t()
  def to_proto_bundle(%{
        identity_key: identity_key,
        signed_prekey: signed_prekey,
        signed_prekey_sig: signed_prekey_sig,
        consumed_opk: consumed_opk
      }) do
    opks =
      case consumed_opk do
        nil ->
          []

        %{key_id: key_id, public_key: public_key} ->
          [%ProtoOneTimePrekey{key_id: key_id, public_key: public_key}]
      end

    %ProtoPrekeyBundle{
      identity_key: identity_key,
      signed_prekey: signed_prekey,
      signed_prekey_sig: signed_prekey_sig,
      one_time_prekeys: opks
    }
  end

  @doc """
  Converts a `%Chat.Protocol.V1.PrekeyBundle{}` Protobuf struct into a bundle params map.
  """
  @spec from_proto_bundle(ProtoPrekeyBundle.t()) :: map()
  def from_proto_bundle(%ProtoPrekeyBundle{} = proto) do
    %{
      identity_key: proto.identity_key,
      signed_prekey: proto.signed_prekey,
      signed_prekey_sig: proto.signed_prekey_sig,
      one_time_prekeys:
        Enum.map(proto.one_time_prekeys || [], fn %ProtoOneTimePrekey{} = opk ->
          %{key_id: opk.key_id, public_key: opk.public_key}
        end)
    }
  end

  defp do_register_prekey_bundle(user_id, device_id, attrs) do
    result =
      Repo.transaction(
        fn ->
          existing = Repo.get_by(PrekeyBundle, [user_id: user_id, device_id: device_id], log: false)

          bundle_attrs = %{
            user_id: user_id,
            device_id: device_id,
            identity_key: attrs.identity_key,
            signed_prekey: attrs.signed_prekey,
            signed_prekey_sig: attrs.signed_prekey_sig
          }

          bundle =
            case existing do
              nil ->
                %PrekeyBundle{}
                |> PrekeyBundle.changeset(bundle_attrs)
                |> Repo.insert(log: false)
                |> unwrap_or_rollback!()

              %PrekeyBundle{} = current ->
                if current.identity_key != attrs.identity_key do
                  Repo.delete_all(from(o in OneTimePrekey, where: o.bundle_id == ^current.id), log: false)
                end

                current
                |> PrekeyBundle.changeset(bundle_attrs)
                |> Repo.update(log: false)
                |> unwrap_or_rollback!()
            end

          upsert_one_time_prekeys!(bundle.id, attrs.one_time_prekeys)

          opk_count =
            Repo.aggregate(
              from(o in OneTimePrekey, where: o.bundle_id == ^bundle.id),
              :count,
              :id,
              log: false
            )

          %{
            id: bundle.id,
            user_id: bundle.user_id,
            device_id: bundle.device_id,
            identity_key: bundle.identity_key,
            signed_prekey: bundle.signed_prekey,
            signed_prekey_sig: bundle.signed_prekey_sig,
            opk_count: opk_count
          }
        end,
        mode: :immediate,
        log: false
      )

    case result do
      {:ok, bundle} ->
        Logger.info("prekey_bundle_registered",
          user_id: bundle.user_id,
          device_id: bundle.device_id,
          opk_count: bundle.opk_count
        )

        {:ok, bundle}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_fetch_prekey_bundle(user_id, device_id) do
    result =
      Repo.transaction(
        fn ->
          bundle = lookup_bundle(user_id, device_id)

          if is_nil(bundle) do
            Repo.rollback(:not_found)
          end

          consumed_opk = pop_single_opk(bundle.id)

          remaining_opk_count =
            Repo.aggregate(
              from(o in OneTimePrekey, where: o.bundle_id == ^bundle.id),
              :count,
              :id,
              log: false
            )

          %{
            user_id: bundle.user_id,
            device_id: bundle.device_id,
            identity_key: bundle.identity_key,
            signed_prekey: bundle.signed_prekey,
            signed_prekey_sig: bundle.signed_prekey_sig,
            consumed_opk: consumed_opk,
            remaining_opk_count: remaining_opk_count
          }
        end,
        mode: :immediate,
        log: false
      )

    case result do
      {:ok, fetched} ->
        if fetched.remaining_opk_count < @low_opk_threshold do
          Logger.warning("opk_pool_low",
            user_id: fetched.user_id,
            device_id: fetched.device_id,
            remaining_opk_count: fetched.remaining_opk_count
          )
        end

        {:ok, fetched}

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp lookup_bundle(user_id, nil) do
    from(b in PrekeyBundle,
      where: b.user_id == ^user_id,
      order_by: [desc: b.updated_at, desc: b.id],
      limit: 1
    )
    |> Repo.one(log: false)
  end

  defp lookup_bundle(user_id, device_id) do
    Repo.get_by(PrekeyBundle, [user_id: user_id, device_id: device_id], log: false)
  end

  defp pop_single_opk(bundle_id) do
    next_opk_id_query =
      from(o in OneTimePrekey,
        where: o.bundle_id == ^bundle_id,
        order_by: [asc: o.key_id, asc: o.id],
        limit: 1,
        select: o.id
      )

    pop_query =
      from(o in OneTimePrekey,
        where: o.id in subquery(next_opk_id_query),
        select: %{key_id: o.key_id, public_key: o.public_key}
      )

    case Repo.delete_all(pop_query, log: false) do
      {1, [opk]} -> opk
      {0, []} -> nil
    end
  end

  defp upsert_one_time_prekeys!(_bundle_id, []), do: :ok

  defp upsert_one_time_prekeys!(bundle_id, opks) do
    now = DateTime.utc_now()

    rows =
      Enum.map(opks, fn opk ->
        changeset =
          OneTimePrekey.changeset(%OneTimePrekey{}, %{
            bundle_id: bundle_id,
            key_id: fetch_key(opk, :key_id),
            public_key: fetch_key(opk, :public_key)
          })

        unless changeset.valid? do
          Repo.rollback(changeset)
        end

        %{
          bundle_id: bundle_id,
          key_id: Ecto.Changeset.get_field(changeset, :key_id),
          public_key: Ecto.Changeset.get_field(changeset, :public_key),
          inserted_at: now,
          updated_at: now
        }
      end)

    # Deduplicate within the same batch, keeping the latest entry for any duplicate key_id
    deduped_rows =
      rows
      |> Enum.reduce(%{}, fn row, acc -> Map.put(acc, row.key_id, row) end)
      |> Map.values()

    Repo.insert_all(
      OneTimePrekey,
      deduped_rows,
      on_conflict: {:replace, [:public_key, :updated_at]},
      conflict_target: [:bundle_id, :key_id],
      log: false
    )

    :ok
  end

  defp normalize_bundle_params(%ProtoPrekeyBundle{} = proto) do
    {:ok, from_proto_bundle(proto)}
  end

  defp normalize_bundle_params(params) when is_map(params) do
    opks = fetch_key(params, :one_time_prekeys)

    cond do
      not is_nil(opks) and not is_list(opks) ->
        {:error, :invalid_one_time_prekeys}

      true ->
        {:ok,
         %{
           identity_key: fetch_key(params, :identity_key),
           signed_prekey: fetch_key(params, :signed_prekey),
           signed_prekey_sig: fetch_key(params, :signed_prekey_sig),
           one_time_prekeys: opks || []
         }}
    end
  end

  defp normalize_bundle_params(_), do: {:error, :invalid_bundle_params}

  defp fetch_key(map, key) when is_map(map) do
    case Map.fetch(map, key) do
      {:ok, val} -> val
      :error -> Map.get(map, Atom.to_string(key))
    end
  end

  defp fetch_key(_non_map, _key), do: nil

  defp unwrap_or_rollback!({:ok, record}), do: record
  defp unwrap_or_rollback!({:error, changeset}), do: Repo.rollback(changeset)
end
