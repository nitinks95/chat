defmodule ChatWeb.ChatChannelTest do
  use ChatWeb.ChannelCase

  import ExUnit.CaptureLog

  alias Chat.Messages.Queue
  alias Chat.Protocol.V1.{Encrypted1to1Message, Envelope, ReceiptMessage}
  alias ChatWeb.{ChatChannel, UserSocket}

  describe "UserSocket authentication and channel authorization" do
    test "connects with valid user_id and rejects missing user_id" do
      assert {:ok, socket} =
               connect(UserSocket, %{"user_id" => "alice", "device_id" => "dev-a"})

      assert socket.assigns.user_id == "alice"
      assert socket.assigns.device_id == "dev-a"
      assert UserSocket.id(socket) == "user:alice"

      assert :error = connect(UserSocket, %{})
      assert :error = connect(UserSocket, %{"user_id" => "   "})
      assert :error = connect(UserSocket, %{"token" => "invalid-token"})

      token =
        Phoenix.Token.sign(ChatWeb.Endpoint, "user_socket", %{
          user_id: "carol",
          device_id: "dev-c"
        })

      assert {:ok, token_socket} = connect(UserSocket, %{"token" => token})
      assert token_socket.assigns.user_id == "carol"
      assert token_socket.assigns.device_id == "dev-c"
    end

    test "rejects joining another user's channel topic" do
      {:ok, alice_socket} =
        connect(UserSocket, %{"user_id" => "alice", "device_id" => "dev-a"})

      assert {:error, %{reason: "unauthorized"}} =
               subscribe_and_join(alice_socket, ChatChannel, "chat:bob")
    end
  end

  describe "message routing, offline queue buffering, and delivery acknowledgement" do
    test "routes message to online client immediately; queues for offline client and purges on ACK" do
      # Connect Alice socket
      {:ok, _, alice_socket} =
        socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
        |> subscribe_and_join(ChatChannel, "chat:alice")

      # Bob is offline initially: Alice sends to Bob
      msg = %{id: "m-1", to: "bob", payload: <<99, 100>>}
      ref = push(alice_socket, "message:send", msg)
      assert_reply ref, :ok, %{status: "ACCEPTED", id: "m-1"}
      assert Queue.pending_count("bob") == 1

      # Bob connects: automatically receives pending queue
      {:ok, _, bob_socket} =
        socket(UserSocket, "user:bob", %{user_id: "bob", device_id: "dev-b"})
        |> subscribe_and_join(ChatChannel, "chat:bob")

      assert_push "message:inbound", %{id: "m-1", payload: <<99, 100>>}

      # Bob acknowledges delivery
      ack_ref = push(bob_socket, "receipt:ack", %{id: "m-1", type: "DELIVERED"})
      assert_reply ack_ref, :ok, %{status: "ACKED", id: "m-1"}
      assert Queue.pending_count("bob") == 0

      # Alice receives delivery receipt
      assert_push "receipt:inbound", %{id: "m-1", from: "bob", type: "DELIVERED"}

      # Online routing: Alice sends m-2 while Bob is online -> immediate delivery, no queue entry
      msg2 = %{id: "m-2", to: "bob", payload: <<101, 102>>}
      ref2 = push(alice_socket, "message:send", msg2)
      assert_reply ref2, :ok, %{status: "ACCEPTED", id: "m-2"}
      assert Queue.pending_count("bob") == 0
      assert_push "message:inbound", %{id: "m-2", from: "alice", payload: <<101, 102>>}

      # Bob sends DELIVERED and READ receipts while online
      ack2 = push(bob_socket, "receipt:ack", %{id: "m-2", type: "DELIVERED"})
      assert_reply ack2, :ok, %{status: "ACKED", id: "m-2"}
      assert_push "receipt:inbound", %{id: "m-2", from: "bob", type: "DELIVERED"}

      read2 = push(bob_socket, "receipt:ack", %{id: "m-2", type: "READ"})
      assert_reply read2, :ok, %{status: "ACKED", id: "m-2"}
      assert_push "receipt:inbound", %{id: "m-2", from: "bob", type: "READ"}
    end

    test "idempotent offline enqueue and per-recipient queue isolation" do
      payload = <<1, 2, 3, 4>>
      assert :ok = Queue.enqueue("shared-msg-1", "bob", payload)
      assert :ok = Queue.enqueue("shared-msg-1", "bob", payload)
      assert :ok = Queue.enqueue("shared-msg-1", "charlie", payload)

      assert Queue.pending_count("bob") == 1
      assert Queue.pending_count("charlie") == 1

      assert :ok = Queue.acknowledge_delivery("shared-msg-1", "bob")
      assert Queue.pending_count("bob") == 0
      assert Queue.pending_count("charlie") == 1
    end

    test "routes binary Protobuf Envelope stanzas and forwards receipts" do
      {:ok, _, alice_socket} =
        socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
        |> subscribe_and_join(ChatChannel, "chat:alice")

      env_bin =
        %Envelope{
          message_id: "proto-m-1",
          source_device_id: "dev-a",
          destination_id: "bob",
          timestamp_ms: 1_764_160_000_000,
          payload:
            {:encrypted_1to1,
             %Encrypted1to1Message{
               ephemeral_key: :crypto.strong_rand_bytes(32),
               counter: 0,
               previous_counter: 0,
               ciphertext: <<200, 201, 202, 203>>
             }}
        }
        |> Protox.encode!()
        |> IO.iodata_to_binary()

      ref = push(alice_socket, "message:send", {:binary, env_bin})
      assert_reply ref, :ok, %{status: "ACCEPTED", id: "proto-m-1"}
      assert Queue.pending_count("bob") == 1

      {:ok, _, bob_socket} =
        socket(UserSocket, "user:bob", %{user_id: "bob", device_id: "dev-b"})
        |> subscribe_and_join(ChatChannel, "chat:bob")

      assert_push "message:inbound", {:binary, ^env_bin}

      receipt_bin =
        %Envelope{
          message_id: "proto-receipt-1",
          source_device_id: "dev-b",
          destination_id: "alice",
          timestamp_ms: 1_764_160_001_000,
          payload:
            {:receipt,
             %ReceiptMessage{
               message_id: "proto-m-1",
               recipient_device_id: "dev-b",
               event_type: :DELIVERED,
               timestamp_ms: 1_764_160_001_000
             }}
        }
        |> Protox.encode!()
        |> IO.iodata_to_binary()

      ack_ref = push(bob_socket, "receipt:ack", {:binary, receipt_bin})
      assert_reply ack_ref, :ok, %{status: "ACKED", id: "proto-m-1"}
      assert Queue.pending_count("bob") == 0
      assert_push "receipt:inbound", %{id: "proto-m-1", from: "bob", type: "DELIVERED"}
    end

    test "queues delivery receipt if original sender is offline and flushes on reconnect" do
      {:ok, _, alice_socket} =
        socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
        |> subscribe_and_join(ChatChannel, "chat:alice")

      ref = push(alice_socket, "message:send", %{id: "m-offline-r", to: "bob", payload: <<7, 8>>})
      assert_reply ref, :ok, %{status: "ACCEPTED", id: "m-offline-r"}

      # Alice disconnects before Bob comes online
      Process.unlink(alice_socket.channel_pid)
      close(alice_socket)

      {:ok, _, bob_socket} =
        socket(UserSocket, "user:bob", %{user_id: "bob", device_id: "dev-b"})
        |> subscribe_and_join(ChatChannel, "chat:bob")

      assert_push "message:inbound", %{id: "m-offline-r", payload: <<7, 8>>}

      ack_ref = push(bob_socket, "receipt:ack", %{id: "m-offline-r", type: "DELIVERED"})
      assert_reply ack_ref, :ok, %{status: "ACKED", id: "m-offline-r"}
      assert Queue.pending_count("bob") == 0
      # Pending receipt does not inflate message pending_count
      assert Queue.pending_count("alice") == 0

      # Alice reconnects and receives the pending receipt
      {:ok, _, _alice_reconnected} =
        socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
        |> subscribe_and_join(ChatChannel, "chat:alice")

      assert_push "receipt:inbound", %{id: "m-offline-r", from: "bob", type: "DELIVERED"}
    end

    test "multi-member receipts do not collide when sender is offline" do
      {:ok, _, alice_socket} =
        socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
        |> subscribe_and_join(ChatChannel, "chat:alice")

      ref = push(alice_socket, "message:send", %{id: "m-multi-rec", to: "bob", payload: <<1, 2>>})
      assert_reply ref, :ok, %{status: "ACCEPTED", id: "m-multi-rec"}

      # Alice goes offline
      Process.unlink(alice_socket.channel_pid)
      close(alice_socket)

      # Bob acks
      {:ok, _, bob_socket} =
        socket(UserSocket, "user:bob", %{user_id: "bob", device_id: "dev-b"})
        |> subscribe_and_join(ChatChannel, "chat:bob")

      ack_bob = push(bob_socket, "receipt:ack", %{id: "m-multi-rec", type: "DELIVERED", to: "alice"})
      assert_reply ack_bob, :ok, %{status: "ACKED"}

      # Charlie also acks same msg_id with explicit destination
      {:ok, _, charlie_socket} =
        socket(UserSocket, "user:charlie", %{user_id: "charlie", device_id: "dev-c"})
        |> subscribe_and_join(ChatChannel, "chat:charlie")

      ack_charlie = push(charlie_socket, "receipt:ack", %{id: "m-multi-rec", type: "DELIVERED", to: "alice"})
      assert_reply ack_charlie, :ok, %{status: "ACKED"}

      # Alice reconnects and receives both receipts without collision dropping one
      {:ok, _, _alice_reconnected} =
        socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
        |> subscribe_and_join(ChatChannel, "chat:alice")

      assert_push "receipt:inbound", %{id: "m-multi-rec", from: "bob", type: "DELIVERED"}
      assert_push "receipt:inbound", %{id: "m-multi-rec", from: "charlie", type: "DELIVERED"}
    end

    test "never logs message payload or ciphertext bytes even at :debug level" do
      secret_payload = "TOP_SECRET_CIPHERTEXT_MARKER_999"
      secret_b64 = Base.encode64(secret_payload)
      secret_proto_cipher = "SECRET_PROTO_CIPHERTEXT_BYTES_777"
      secret_proto_b64 = Base.encode64(secret_proto_cipher)

      env_bin =
        %Envelope{
          message_id: "m-log-proto-check",
          source_device_id: "dev-a",
          destination_id: "bob",
          timestamp_ms: 1_764_160_000_000,
          payload:
            {:encrypted_1to1,
             %Encrypted1to1Message{
               ephemeral_key: :crypto.strong_rand_bytes(32),
               counter: 1,
               previous_counter: 0,
               ciphertext: secret_proto_cipher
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

          ref =
            push(alice_socket, "message:send", %{
              id: "m-log-check",
              to: "bob",
              payload: secret_payload
            })

          assert_reply ref, :ok, %{status: "ACCEPTED", id: "m-log-check"}

          ref_proto = push(alice_socket, "message:send", {:binary, env_bin})
          assert_reply ref_proto, :ok, %{status: "ACCEPTED", id: "m-log-proto-check"}

          {:ok, _, bob_socket} =
            socket(UserSocket, "user:bob", %{user_id: "bob", device_id: "dev-b"})
            |> subscribe_and_join(ChatChannel, "chat:bob")

          assert_push "message:inbound", %{id: "m-log-check", payload: ^secret_payload}
          assert_push "message:inbound", {:binary, ^env_bin}

          ack_ref = push(bob_socket, "receipt:ack", %{id: "m-log-check", type: "DELIVERED"})
          assert_reply ack_ref, :ok, %{status: "ACKED", id: "m-log-check"}
          assert_push "receipt:inbound", %{id: "m-log-check", from: "bob", type: "DELIVERED"}

          ack_proto =
            push(bob_socket, "receipt:ack", %{id: "m-log-proto-check", type: "DELIVERED"})

          assert_reply ack_proto, :ok, %{status: "ACKED", id: "m-log-proto-check"}

          assert_push "receipt:inbound", %{
            id: "m-log-proto-check",
            from: "bob",
            type: "DELIVERED"
          }
        end)

      refute log =~ secret_payload
      refute log =~ secret_b64
      refute log =~ secret_proto_cipher
      refute log =~ secret_proto_b64
      assert log =~ "m-log-check"
      assert log =~ "m-log-proto-check"
    end

    test "rejects malformed message:send and receipt:ack payloads" do
      {:ok, _, alice_socket} =
        socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
        |> subscribe_and_join(ChatChannel, "chat:alice")

      ref1 = push(alice_socket, "message:send", %{id: "", to: "bob", payload: <<1>>})
      assert_reply ref1, :error, %{reason: "missing_id"}

      ref2 = push(alice_socket, "message:send", %{id: "m-bad", to: "bob"})
      assert_reply ref2, :error, %{reason: "missing_payload"}

      ref3 = push(alice_socket, "message:send", {:binary, <<255, 255, 0, 1>>})
      assert_reply ref3, :error, %{reason: "invalid_protobuf"}

      whitespace_env_bin =
        %Envelope{
          message_id: "   ",
          source_device_id: "dev-a",
          destination_id: "bob",
          timestamp_ms: 1_764_160_000_000,
          payload:
            {:encrypted_1to1,
             %Encrypted1to1Message{
               ephemeral_key: <<1::256>>,
               counter: 0,
               previous_counter: 0,
               ciphertext: <<1, 2, 3>>
             }}
        }
        |> Protox.encode!()
        |> IO.iodata_to_binary()

      ref_ws = push(alice_socket, "message:send", {:binary, whitespace_env_bin})
      assert_reply ref_ws, :error, %{reason: "invalid_envelope"}

      mismatched_device_bin =
        %Envelope{
          message_id: "m-spoofed",
          source_device_id: "dev-spoofed",
          destination_id: "bob",
          timestamp_ms: 1_764_160_000_000,
          payload:
            {:encrypted_1to1,
             %Encrypted1to1Message{
               ephemeral_key: <<1::256>>,
               counter: 0,
               previous_counter: 0,
               ciphertext: <<1, 2, 3>>
             }}
        }
        |> Protox.encode!()
        |> IO.iodata_to_binary()

      ref_spoof = push(alice_socket, "message:send", {:binary, mismatched_device_bin})
      assert_reply ref_spoof, :error, %{reason: "invalid_source_device"}

      ref4 = push(alice_socket, "receipt:ack", %{id: "m-bad", type: "BOGUS"})
      assert_reply ref4, :error, %{reason: "invalid_receipt_type"}
    end
  end
end
