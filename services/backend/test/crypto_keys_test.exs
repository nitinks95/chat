defmodule Chat.CryptoKeysTest do
  use Chat.DataCase, async: false

  import ExUnit.CaptureLog

  alias Chat.CryptoKeys
  alias Chat.Protocol.V1.PrekeyBundle, as: ProtoPrekeyBundle
  alias Chat.Protocol.V1.PrekeyBundle.OneTimePrekey, as: ProtoOneTimePrekey

  test "registers prekey bundle and consumes OPK atomically" do
    bundle = %{
      identity_key: <<1::256>>,
      signed_prekey: <<2::256>>,
      signed_prekey_sig: <<3::512>>,
      one_time_prekeys: [
        %{key_id: 1, public_key: <<4::256>>},
        %{key_id: 2, public_key: <<5::256>>}
      ]
    }

    assert {:ok, _} = CryptoKeys.register_bundle("alice", "dev-1", bundle)
    assert {:ok, fetched1} = CryptoKeys.fetch_bundle("alice")
    assert fetched1.consumed_opk.key_id == 1
    assert fetched1.consumed_opk.public_key == <<4::256>>
    assert fetched1.remaining_opk_count == 1

    assert {:ok, fetched2} = CryptoKeys.fetch_bundle("alice")
    assert fetched2.consumed_opk.key_id == 2
    assert fetched2.consumed_opk.public_key == <<5::256>>
    assert fetched2.remaining_opk_count == 0

    # When OPK pool is depleted, returns bundle with nil OPK
    assert {:ok, fetched3} = CryptoKeys.fetch_bundle("alice")
    assert fetched3.consumed_opk == nil
    assert fetched3.remaining_opk_count == 0
  end

  test "returns {:error, :not_found} when user has no registered bundle" do
    assert {:error, :not_found} = CryptoKeys.fetch_prekey_bundle("unknown-user")
    assert {:error, :not_found} = CryptoKeys.fetch_prekey_bundle("unknown-user", "dev-9")
  end

  test "accepts Protobuf PrekeyBundle struct and converts fetched bundle back to Protobuf" do
    proto_bundle = %ProtoPrekeyBundle{
      identity_key: <<10::256>>,
      signed_prekey: <<11::256>>,
      signed_prekey_sig: <<12::512>>,
      one_time_prekeys: [
        %ProtoOneTimePrekey{key_id: 42, public_key: <<42::256>>}
      ]
    }

    assert {:ok, registered} = CryptoKeys.register_prekey_bundle("bob", "dev-1", proto_bundle)
    assert registered.opk_count == 1

    assert {:ok, fetched} = CryptoKeys.fetch_prekey_bundle("bob")
    assert fetched.consumed_opk == %{key_id: 42, public_key: <<42::256>>}

    out_proto = CryptoKeys.to_proto_bundle(fetched)
    encoded = out_proto |> Protox.encode!() |> IO.iodata_to_binary()
    {:ok, decoded} = Protox.decode(encoded, ProtoPrekeyBundle)

    assert decoded.identity_key == <<10::256>>
    assert decoded.signed_prekey == <<11::256>>
    assert decoded.signed_prekey_sig == <<12::512>>
    assert [%ProtoOneTimePrekey{key_id: 42, public_key: <<42::256>>}] = decoded.one_time_prekeys
  end

  test "concurrent fetches never consume the same OPK twice" do
    opks =
      for i <- 1..10 do
        %{key_id: i, public_key: <<i::256>>}
      end

    bundle = %{
      identity_key: <<20::256>>,
      signed_prekey: <<21::256>>,
      signed_prekey_sig: <<22::512>>,
      one_time_prekeys: opks
    }

    assert {:ok, _} = CryptoKeys.register_prekey_bundle("carol", "dev-1", bundle)

    results =
      1..12
      |> Enum.map(fn _ ->
        Task.async(fn -> CryptoKeys.fetch_prekey_bundle("carol") end)
      end)
      |> Task.await_many(5_000)

    consumed_ids =
      results
      |> Enum.map(fn {:ok, fetched} -> fetched.consumed_opk && fetched.consumed_opk.key_id end)

    non_nil_ids = Enum.reject(consumed_ids, &is_nil/1)

    assert length(non_nil_ids) == 10
    assert Enum.sort(non_nil_ids) == Enum.to_list(1..10)
    assert Enum.count(consumed_ids, &is_nil/1) == 2
  end

  test "re-registration purges stale OPKs when identity_key changes, but preserves pool when identity_key is unchanged" do
    assert {:ok, _} =
             CryptoKeys.register_prekey_bundle("dave", "dev-1", %{
               identity_key: <<30::256>>,
               signed_prekey: <<31::256>>,
               signed_prekey_sig: <<32::512>>,
               one_time_prekeys: [%{key_id: 1, public_key: <<101::256>>}]
             })

    # Same identity_key: replenish with key_id 2, keeping key_id 1
    assert {:ok, reg2} =
             CryptoKeys.register_prekey_bundle("dave", "dev-1", %{
               identity_key: <<30::256>>,
               signed_prekey: <<33::256>>,
               signed_prekey_sig: <<34::512>>,
               one_time_prekeys: [%{key_id: 2, public_key: <<102::256>>}]
             })

    assert reg2.opk_count == 2

    # Changed identity_key: old OPKs (1, 2) must be purged
    assert {:ok, reg3} =
             CryptoKeys.register_prekey_bundle("dave", "dev-1", %{
               identity_key: <<99::256>>,
               signed_prekey: <<35::256>>,
               signed_prekey_sig: <<36::512>>,
               one_time_prekeys: [%{key_id: 10, public_key: <<110::256>>}]
             })

    assert reg3.opk_count == 1
    assert {:ok, fetched} = CryptoKeys.fetch_prekey_bundle("dave")
    assert fetched.identity_key == <<99::256>>
    assert fetched.consumed_opk.key_id == 10
    assert {:ok, depleted} = CryptoKeys.fetch_prekey_bundle("dave")
    assert depleted.consumed_opk == nil
  end

  test "validates bundle fields and rejects empty or invalid inputs" do
    assert {:error, %Ecto.Changeset{}} =
             CryptoKeys.register_prekey_bundle("", "dev-1", %{
               identity_key: <<1::256>>,
               signed_prekey: <<2::256>>,
               signed_prekey_sig: <<3::512>>
             })

    assert {:error, %Ecto.Changeset{}} =
             CryptoKeys.register_prekey_bundle("eve", "dev-1", %{
               identity_key: <<>>,
               signed_prekey: <<2::256>>,
               signed_prekey_sig: <<3::512>>
             })

    assert {:error, %Ecto.Changeset{}} =
             CryptoKeys.register_prekey_bundle("eve", "dev-1", %{
               identity_key: <<1::256>>,
               signed_prekey: <<2::256>>,
               signed_prekey_sig: <<3::512>>,
               one_time_prekeys: [%{key_id: -1, public_key: <<4::256>>}]
             })
  end

  test "never logs key bytes or base64 key material" do
    ik = :crypto.strong_rand_bytes(32)
    spk = :crypto.strong_rand_bytes(32)
    sig = :crypto.strong_rand_bytes(64)
    opk = :crypto.strong_rand_bytes(32)

    previous_level = Logger.level()
    Logger.configure(level: :info)

    on_exit(fn ->
      Logger.configure(level: previous_level)
    end)

    log =
      capture_log(fn ->
        assert {:ok, _} =
                 CryptoKeys.register_prekey_bundle("frank", "dev-1", %{
                   identity_key: ik,
                   signed_prekey: spk,
                   signed_prekey_sig: sig,
                   one_time_prekeys: [%{key_id: 1, public_key: opk}]
                 })

        assert {:ok, _} = CryptoKeys.fetch_prekey_bundle("frank")
      end)

    assert log =~ "prekey_bundle_registered"
    assert log =~ "opk_pool_low"
    refute log =~ Base.encode64(ik)
    refute log =~ Base.encode64(spk)
    refute log =~ Base.encode64(sig)
    refute log =~ Base.encode64(opk)
  end
end
