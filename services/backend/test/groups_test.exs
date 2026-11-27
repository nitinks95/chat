defmodule Chat.GroupsTest do
  use ChatWeb.ChannelCase

  import ExUnit.CaptureLog

  alias Chat.Groups
  alias Chat.Messages.Queue
  alias Chat.Protocol.V1.{EncryptedGroupMessage, Envelope}
  alias ChatWeb.{ChatChannel, UserSocket}

  describe "create_group/3" do
    test "creates group with unique id, epoch 1, admin, and deduplicated active members" do
      assert {:ok, g1} =
               Groups.create_group("alice", "Engineering", ["bob", "charlie", "bob", "alice"])

      assert {:ok, g2} = Groups.create_group("alice", "Design", ["bob"])

      assert is_binary(g1.id) and g1.id != ""
      assert is_binary(g2.id) and g2.id != ""
      assert g1.id != g2.id
      assert g1.name == "Engineering"
      assert g1.created_by == "alice"
      assert g1.epoch == 1

      assert Enum.sort(Groups.active_member_ids(g1.id)) == ["alice", "bob", "charlie"]
      assert Groups.active_member?(g1.id, "alice")
      assert Groups.active_member?(g1.id, "bob")
      assert Groups.active_member?(g1.id, "charlie")
      refute Groups.active_member?(g1.id, "mallory")
    end

    test "rejects invalid group creation arguments" do
      assert {:error, :invalid_arguments} = Groups.create_group("", "Engineering", ["bob"])
      assert {:error, :invalid_arguments} = Groups.create_group("alice", "   ", ["bob"])
      assert {:error, :invalid_arguments} = Groups.create_group("alice", "Engineering", "bob")
      assert {:error, :invalid_arguments} = Groups.create_group("alice", "Engineering", [""])
    end
  end

  describe "group authorization, member eviction, and ciphertext fan-out" do
    test "authorizes sender and fans out group ciphertext to all active members" do
      {:ok, group} = Groups.create_group("alice", "Engineering", ["bob", "charlie"])
      assert group.epoch == 1

      # Valid member sends
      assert :ok = Groups.fan_out_group_message("alice", group.id, "gm-1", <<1, 2, 3>>)
      assert Queue.pending_count("bob") == 1
      assert Queue.pending_count("charlie") == 1
      assert Queue.pending_count("alice") == 0

      # Regular active member can also send
      assert :ok = Groups.fan_out_group_message("bob", group.id, "gm-1b", <<9, 8, 7>>)
      assert Queue.pending_count("alice") == 1
      assert Queue.pending_count("charlie") == 2
      assert Queue.pending_count("bob") == 1

      # Non-member rejected
      assert {:error, :unauthorized} =
               Groups.fan_out_group_message("mallory", group.id, "gm-2", <<1, 2, 3>>)

      # Admin evicts charlie -> epoch increments
      assert {:ok, updated} = Groups.remove_member("alice", group.id, "charlie")
      assert updated.epoch == 2

      # Evicted member can no longer send
      assert {:error, :unauthorized} =
               Groups.fan_out_group_message("charlie", group.id, "gm-evicted", <<7, 7>>)

      assert :ok = Groups.fan_out_group_message("alice", group.id, "gm-3", <<4, 5, 6>>)
      # Bob receives, charlie does not
      assert Queue.pending_count("bob") == 2
      assert Queue.pending_count("charlie") == 2
    end

    test "preserves offline member queue isolation when another group member ACKs delivery" do
      {:ok, group} = Groups.create_group("alice", "QueueIsolation", ["bob", "charlie"])

      {:ok, _, _alice_socket} =
        socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
        |> subscribe_and_join(ChatChannel, "chat:alice")

      assert :ok = Groups.fan_out_group_message("alice", group.id, "gm-iso-1", <<5, 6, 7>>)
      assert Queue.pending_count("bob") == 1
      assert Queue.pending_count("charlie") == 1

      # Bob connects and acknowledges delivery; Charlie stays offline
      {:ok, _, bob_socket} =
        socket(UserSocket, "user:bob", %{user_id: "bob", device_id: "dev-b"})
        |> subscribe_and_join(ChatChannel, "chat:bob")

      assert_push "message:inbound", %{id: "gm-iso-1", from: "alice", payload: <<5, 6, 7>>}

      ack_ref = push(bob_socket, "receipt:ack", %{id: "gm-iso-1", type: "DELIVERED"})
      assert_reply ack_ref, :ok, %{status: "ACKED", id: "gm-iso-1"}
      assert_push "receipt:inbound", %{id: "gm-iso-1", from: "bob", type: "DELIVERED"}

      assert Queue.pending_count("bob") == 0
      assert Queue.pending_count("charlie") == 1
    end

    test "enforces admin role on remove_member and broadcasts epoch eviction event to remaining active members" do
      {:ok, group} = Groups.create_group("alice", "Security", ["bob", "charlie", "dave"])

      Phoenix.PubSub.subscribe(Chat.PubSub, "group:#{group.id}")

      # Online remaining member Bob connects; Charlie connects; Dave stays offline
      {:ok, _, _bob_socket} =
        socket(UserSocket, "user:bob", %{user_id: "bob", device_id: "dev-b"})
        |> subscribe_and_join(ChatChannel, "chat:bob")

      {:ok, _, _charlie_socket} =
        socket(UserSocket, "user:charlie", %{user_id: "charlie", device_id: "dev-c"})
        |> subscribe_and_join(ChatChannel, "chat:charlie")

      # Non-admin member cannot evict
      assert {:error, :unauthorized} = Groups.remove_member("bob", group.id, "charlie")
      assert {:error, :unauthorized} = Groups.remove_member("mallory", group.id, "charlie")
      assert {:error, :not_found} = Groups.remove_member("alice", "missing-group", "charlie")

      # Admin removes charlie
      assert {:ok, updated} = Groups.remove_member("alice", group.id, "charlie")
      assert updated.epoch == 2

      # Group PubSub receives epoch advance event
      assert_receive {:group_event,
                      %{
                        type: "member_removed",
                        group_id: group_id,
                        epoch: 2,
                        removed_user_id: "charlie",
                        actor_user_id: "alice"
                      }}

      assert group_id == group.id

      # Online remaining member Bob receives group:event push, Charlie does not
      assert_push "group:event", %{
        type: "member_removed",
        group_id: ^group_id,
        epoch: 2,
        removed_user_id: "charlie"
      }

      refute_push "group:event", %{removed_user_id: "charlie"}

      # Removing already-removed member returns error
      assert {:error, :member_not_found} = Groups.remove_member("alice", group.id, "charlie")

      # Last active admin removing themselves is rejected
      assert {:error, :last_admin_cannot_be_removed} = Groups.remove_member("alice", group.id, "alice")

      # Offline member Dave did not inflate message pending_count, but gets group:event on connect
      assert Queue.pending_count("dave") == 0

      {:ok, _, _dave_socket} =
        socket(UserSocket, "user:dave", %{user_id: "dave", device_id: "dev-d"})
        |> subscribe_and_join(ChatChannel, "chat:dave")

      assert_push "group:event", %{
        type: "member_removed",
        group_id: ^group_id,
        epoch: 2,
        removed_user_id: "charlie"
      }

      # Fan-out delivers immediately to remaining online members (Bob and Dave) only
      assert :ok = Groups.fan_out_group_message("alice", group.id, "gm-live", <<42, 43>>)
      assert_push "message:inbound", %{id: "gm-live", from: "alice", payload: <<42, 43>>}
      assert_push "message:inbound", %{id: "gm-live", from: "alice", payload: <<42, 43>>}
      refute_push "message:inbound", %{id: "gm-live"}
    end

    test "routes EncryptedGroupMessage protobuf and map stanzas through ChatChannel with roster enforcement" do
      {:ok, group} = Groups.create_group("alice", "ProtoGroup", ["bob"])

      {:ok, _, alice_socket} =
        socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
        |> subscribe_and_join(ChatChannel, "chat:alice")

      {:ok, _, mallory_socket} =
        socket(UserSocket, "user:mallory", %{user_id: "mallory", device_id: "dev-m"})
        |> subscribe_and_join(ChatChannel, "chat:mallory")

      {:ok, _, _bob_socket} =
        socket(UserSocket, "user:bob", %{user_id: "bob", device_id: "dev-b"})
        |> subscribe_and_join(ChatChannel, "chat:bob")

      env_bin =
        %Envelope{
          message_id: "gm-proto-1",
          source_device_id: "dev-a",
          destination_id: group.id,
          timestamp_ms: 1_764_160_000_000,
          payload:
            {:encrypted_group,
             %EncryptedGroupMessage{
               group_id: group.id,
               iteration: 1,
               ciphertext: <<10, 20, 30, 40>>,
               signature: :crypto.strong_rand_bytes(64)
             }}
        }
        |> Protox.encode!()
        |> IO.iodata_to_binary()

      ref = push(alice_socket, "message:send", {:binary, env_bin})
      assert_reply ref, :ok, %{status: "ACCEPTED", id: "gm-proto-1"}
      assert_push "message:inbound", {:binary, ^env_bin}

      map_ref =
        push(alice_socket, "message:send", %{
          id: "gm-map-1",
          group_id: group.id,
          payload: <<77, 88>>
        })

      assert_reply map_ref, :ok, %{status: "ACCEPTED", id: "gm-map-1"}
      assert_push "message:inbound", %{id: "gm-map-1", from: "alice", payload: <<77, 88>>}

      mallory_env =
        %Envelope{
          message_id: "gm-proto-bad",
          source_device_id: "dev-m",
          destination_id: group.id,
          timestamp_ms: 1_764_160_000_001,
          payload:
            {:encrypted_group,
             %EncryptedGroupMessage{
               group_id: group.id,
               iteration: 1,
               ciphertext: <<99, 98, 97>>,
               signature: :crypto.strong_rand_bytes(64)
             }}
        }
        |> Protox.encode!()
        |> IO.iodata_to_binary()

      bad_ref = push(mallory_socket, "message:send", {:binary, mallory_env})
      assert_reply bad_ref, :error, %{reason: "unauthorized"}
    end

    test "fans out concurrently across larger active rosters" do
      members = Enum.map(1..25, &"member-#{&1}")
      {:ok, group} = Groups.create_group("alice", "LargeGroup", members)

      assert :ok = Groups.fan_out_group_message("alice", group.id, "gm-bulk-1", <<1, 2, 3, 4>>)
      assert Queue.pending_count("alice") == 0

      for member <- members do
        assert Queue.pending_count(member) == 1
      end
    end

    test "logs only metadata and never logs group ciphertext bytes even at :debug level" do
      {:ok, group} = Groups.create_group("alice", "SecretOps", ["bob", "charlie"])
      secret_ciphertext = "GROUP_SECRET_CIPHERTEXT_DO_NOT_LOG_42"
      secret_b64 = Base.encode64(secret_ciphertext)
      proto_secret = "PROTO_GROUP_CIPHERTEXT_NEVER_LOG_99"
      proto_secret_b64 = Base.encode64(proto_secret)

      env_bin =
        %Envelope{
          message_id: "gm-log-proto",
          source_device_id: "dev-a",
          destination_id: group.id,
          timestamp_ms: 1_764_160_000_000,
          payload:
            {:encrypted_group,
             %EncryptedGroupMessage{
               group_id: group.id,
               iteration: 1,
               ciphertext: proto_secret,
               signature: :crypto.strong_rand_bytes(64)
             }}
        }
        |> Protox.encode!()
        |> IO.iodata_to_binary()

      previous_level = Logger.level()
      Logger.configure(level: :debug)
      on_exit(fn -> Logger.configure(level: previous_level) end)

      log =
        capture_log(fn ->
          {:ok, _, alice_socket} =
            socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
            |> subscribe_and_join(ChatChannel, "chat:alice")

          assert :ok =
                   Groups.fan_out_group_message("alice", group.id, "gm-log-1", secret_ciphertext)

          ref = push(alice_socket, "message:send", {:binary, env_bin})
          assert_reply ref, :ok, %{status: "ACCEPTED", id: "gm-log-proto"}

          assert {:ok, _} = Groups.remove_member("alice", group.id, "charlie")
        end)

      refute log =~ secret_ciphertext
      refute log =~ secret_b64
      refute log =~ proto_secret
      refute log =~ proto_secret_b64
      assert log =~ "group_id=#{group.id}"
      assert log =~ "epoch=1"
      assert log =~ "epoch=2"
      assert log =~ "sender_id=alice"
      assert log =~ "recipient_count=2"
      assert log =~ "msg_id=gm-log-1"
      assert log =~ "msg_id=gm-log-proto"
    end
  end
end
