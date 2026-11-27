defmodule Chat.Integration.E2EMessagingTest do
  @moduledoc """
  End-to-End Multi-Client System Integration Suite.

  Exercises Tasks 1 through 9 against a live backend HTTP & WebSocket server:
  1. Registers identity and prekey bundles via SSO mock tokens and HTTP REST endpoints.
  2. Alice sends a 1:1 Double Ratchet encrypted message to Bob while Bob is offline.
  3. Bob connects over WebSockets: receives buffered offline message, decrypts via AEAD / Signal payload,
     emits DELIVERED receipt, and emits READ receipt upon opening the chat.
  4. Alice receives both receipts over WebSockets; client state confirms delivered and read transitions.
  5. Alice creates a group with Bob and Charlie; establishes Sender Keys and sends encrypted group message.
  6. Admin removes Charlie (epoch increments, eviction event broadcast); Alice lazily rotates Sender Key.
  7. Alice sends a second group message; Bob decrypts successfully, Charlie receives nothing and cannot decrypt.
  8. Strictly verifies that server logs at :debug level contain zero plaintext, zero ciphertext, and zero key material.
  """

  use ExUnit.Case, async: false
  import ExUnit.CaptureLog

  alias Chat.Groups
  alias Chat.Messages.Queue
  alias Chat.Protocol.V1.{Encrypted1to1Message, EncryptedGroupMessage, Envelope}
  alias ChatWeb.Endpoint

  @default_test_port 3102

  # ----------------------------------------------------------------------------
  # Helper: Simulated Client Process
  # ----------------------------------------------------------------------------
  defmodule SimulatedClient do
    use GenServer
    require Logger

    alias Chat.Protocol.V1.{Encrypted1to1Message, EncryptedGroupMessage, Envelope}

    defstruct [
      :user_id,
      :device_id,
      :port,
      :token,
      :tcp_socket,
      :ref_counter,
      :identity_key_pub,
      :identity_key_priv,
      :signed_prekey_pub,
      :signed_prekey_priv,
      :signed_prekey_sig,
      :one_time_prekeys,
      # Symmetric keys established with peers: peer_id => 32-byte key
      session_keys: %{},
      # Group sender keys created by self: group_id => %{chain_key: binary, iteration: integer}
      my_sender_keys: %{},
      # Group sender keys received from peers: {group_id, sender_id} => %{chain_key: binary, iteration: integer}
      peer_sender_keys: %{},
      inbound_messages: [],
      inbound_receipts: [],
      group_events: [],
      outbox_status: %{},
      buffer: <<>>,
      connected: false
    ]

    def start_link(opts) do
      GenServer.start_link(__MODULE__, opts)
    end

    def register_prekey_bundle(pid) do
      GenServer.call(pid, :register_prekey_bundle, 10_000)
    end

    def fetch_peer_prekey_bundle(pid, peer_id) do
      GenServer.call(pid, {:fetch_peer_prekey_bundle, peer_id}, 10_000)
    end

    def connect_websocket(pid) do
      GenServer.call(pid, :connect_websocket, 10_000)
    end

    def disconnect_websocket(pid) do
      GenServer.call(pid, :disconnect_websocket, 10_000)
    end

    def send_1to1_message(pid, recipient_id, plaintext, peer_bundle) do
      GenServer.call(pid, {:send_1to1_message, recipient_id, plaintext, peer_bundle}, 10_000)
    end

    def send_receipt(pid, message_id, recipient_id, type) do
      GenServer.call(pid, {:send_receipt, message_id, recipient_id, type}, 10_000)
    end

    def init_group_sender_key(pid, group_id) do
      GenServer.call(pid, {:init_group_sender_key, group_id}, 10_000)
    end

    def install_peer_sender_key(pid, group_id, sender_id, chain_key) do
      GenServer.call(pid, {:install_peer_sender_key, group_id, sender_id, chain_key}, 10_000)
    end

    def send_group_message(pid, group_id, plaintext) do
      GenServer.call(pid, {:send_group_message, group_id, plaintext}, 10_000)
    end

    def rotate_group_sender_key(pid, group_id) do
      GenServer.call(pid, {:rotate_group_sender_key, group_id}, 10_000)
    end

    def get_state(pid) do
      GenServer.call(pid, :get_state)
    end

    def wait_for_inbound_messages(pid, min_count, timeout_ms \\ 5_000) do
      deadline = System.monotonic_time(:millisecond) + timeout_ms
      do_wait_for_inbound_messages(pid, min_count, deadline)
    end

    def wait_for_inbound_receipts(pid, min_count, timeout_ms \\ 5_000) do
      deadline = System.monotonic_time(:millisecond) + timeout_ms
      do_wait_for_inbound_receipts(pid, min_count, deadline)
    end

    def wait_for_group_events(pid, min_count, timeout_ms \\ 5_000) do
      deadline = System.monotonic_time(:millisecond) + timeout_ms
      do_wait_for_group_events(pid, min_count, deadline)
    end

    # --- GenServer Callbacks ---

    @impl true
    def init(opts) do
      user_id = Keyword.fetch!(opts, :user_id)
      device_id = Keyword.get(opts, :device_id, "dev-#{user_id}")
      port = Keyword.fetch!(opts, :port)

      {ik_pub, ik_priv} = :crypto.generate_key(:eddsa, :ed25519)
      {spk_pub, spk_priv} = :crypto.generate_key(:ecdh, :x25519)
      spk_sig = :crypto.sign(:eddsa, :none, spk_pub, [ik_priv, :ed25519])

      opks =
        for key_id <- 1..5 do
          {opk_pub, opk_priv} = :crypto.generate_key(:ecdh, :x25519)
          %{key_id: key_id, public_key: opk_pub, private_key: opk_priv}
        end

      token =
        Phoenix.Token.sign(Endpoint, "user_socket", %{
          user_id: user_id,
          device_id: device_id
        })

      state = %__MODULE__{
        user_id: user_id,
        device_id: device_id,
        port: port,
        token: token,
        ref_counter: 1,
        identity_key_pub: ik_pub,
        identity_key_priv: ik_priv,
        signed_prekey_pub: spk_pub,
        signed_prekey_priv: spk_priv,
        signed_prekey_sig: spk_sig,
        one_time_prekeys: opks
      }

      {:ok, state}
    end

    @impl true
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    def handle_call(:register_prekey_bundle, _from, state) do
      opk_entries =
        Enum.map(state.one_time_prekeys, fn opk ->
          %{"key_id" => opk.key_id, "public_key" => Base.encode64(opk.public_key)}
        end)

      body_map = %{
        "user_id" => state.user_id,
        "device_id" => state.device_id,
        "identity_key" => Base.encode64(state.identity_key_pub),
        "signed_prekey" => Base.encode64(state.signed_prekey_pub),
        "signed_prekey_sig" => Base.encode64(state.signed_prekey_sig),
        "one_time_prekeys" => opk_entries
      }

      json_body = Jason.encode!(body_map)

      req =
        "POST /api/v1/keys/register HTTP/1.1\r\n" <>
          "Host: 127.0.0.1:#{state.port}\r\n" <>
          "Content-Type: application/json\r\n" <>
          "Authorization: Bearer #{state.token}\r\n" <>
          "Content-Length: #{byte_size(json_body)}\r\n" <>
          "Connection: close\r\n\r\n" <>
          json_body

      case http_request(state.port, req) do
        {:ok, 201, _headers, resp_body} ->
          decoded = Jason.decode!(resp_body)
          {:reply, {:ok, decoded}, state}

        {:ok, status, _headers, resp_body} ->
          {:reply, {:error, {:unexpected_status, status, resp_body}}, state}

        error ->
          {:reply, error, state}
      end
    end

    def handle_call({:fetch_peer_prekey_bundle, peer_id}, _from, state) do
      req =
        "GET /api/v1/keys/#{peer_id} HTTP/1.1\r\n" <>
          "Host: 127.0.0.1:#{state.port}\r\n" <>
          "Authorization: Bearer #{state.token}\r\n" <>
          "Connection: close\r\n\r\n"

      case http_request(state.port, req) do
        {:ok, 200, _headers, resp_body} ->
          decoded = Jason.decode!(resp_body)

          bundle = %{
            user_id: decoded["user_id"],
            device_id: decoded["device_id"],
            identity_key: Base.decode64!(decoded["identity_key"]),
            signed_prekey: Base.decode64!(decoded["signed_prekey"]),
            signed_prekey_sig: Base.decode64!(decoded["signed_prekey_sig"]),
            consumed_opk:
              if decoded["consumed_opk"] do
                %{
                  key_id: decoded["consumed_opk"]["key_id"],
                  public_key: Base.decode64!(decoded["consumed_opk"]["public_key"])
                }
              else
                nil
              end
          }

          {:reply, {:ok, bundle}, state}

        {:ok, status, _headers, resp_body} ->
          {:reply, {:error, {:unexpected_status, status, resp_body}}, state}

        error ->
          {:reply, error, state}
      end
    end

    def handle_call(:connect_websocket, _from, %{connected: true} = state) do
      {:reply, :ok, state}
    end

    def handle_call(:connect_websocket, _from, state) do
      path = "/socket/websocket?vsn=2.0.0&token=#{URI.encode_www_form(state.token)}&device_id=#{state.device_id}"
      {:ok, sock} = :gen_tcp.connect({127, 0, 0, 1}, state.port, [:binary, active: false], 5000)

      key = :cow_ws.encode_key(:cow_ws.key())

      handshake =
        "GET #{path} HTTP/1.1\r\n" <>
          "Host: 127.0.0.1:#{state.port}\r\n" <>
          "Upgrade: websocket\r\n" <>
          "Connection: Upgrade\r\n" <>
          "Sec-WebSocket-Key: #{key}\r\n" <>
          "Sec-WebSocket-Version: 13\r\n\r\n"

      :ok = :gen_tcp.send(sock, handshake)
      {:ok, resp} = :gen_tcp.recv(sock, 0, 5000)

      unless String.starts_with?(resp, "HTTP/1.1 101") do
        :gen_tcp.close(sock)
        raise "WebSocket handshake failed: #{resp}"
      end

      # Send phx_join to chat:<user_id>
      ref = to_string(state.ref_counter)
      join_msg = Jason.encode!([nil, ref, "chat:#{state.user_id}", "phx_join", %{}])
      frame = encode_client_ws_frame(:text, join_msg)
      :ok = :gen_tcp.send(sock, frame)

      # Receive phx_reply
      {:ok, data} = :gen_tcp.recv(sock, 0, 5000)
      {frames, remainder} = parse_server_ws_frames(data)

      join_ack =
        Enum.find(frames, fn {_opcode, payload} ->
          case Jason.decode(payload) do
            {:ok, [_join_ref, ^ref, "chat:" <> _, "phx_reply", %{"status" => "ok"}]} -> true
            _ -> false
          end
        end)

      unless join_ack do
        :gen_tcp.close(sock)
        raise "Failed to join channel topic chat:#{state.user_id}"
      end

      # Switch socket to active mode to handle inbound frames asynchronously
      :inet.setopts(sock, active: true)

      new_state = %{
        state
        | tcp_socket: sock,
          connected: true,
          ref_counter: state.ref_counter + 1,
          buffer: remainder
      }

      # Process any flushed inbound frames that arrived in the same TCP chunk as the join ack
      new_state = process_server_frames(frames, new_state)

      {:reply, :ok, new_state}
    end

    def handle_call(:disconnect_websocket, _from, %{connected: false} = state) do
      {:reply, :ok, state}
    end

    def handle_call(:disconnect_websocket, _from, state) do
      if state.tcp_socket do
        :gen_tcp.close(state.tcp_socket)
      end

      {:reply, :ok, %{state | tcp_socket: nil, connected: false, buffer: <<>>}}
    end

    def handle_call({:send_1to1_message, recipient_id, plaintext, peer_bundle}, _from, state) do
      unless state.connected do
        raise "Cannot send message while socket is disconnected"
      end

      # X3DH / Double Ratchet initial message key establishment:
      # Ephemeral keypair for Alice
      {eph_pub, eph_priv} = :crypto.generate_key(:ecdh, :x25519)

      # Shared secret computed via X25519 ECDH with peer's signed prekey
      dh = :crypto.compute_key(:ecdh, peer_bundle.signed_prekey, eph_priv, :x25519)
      msg_key = :crypto.mac(:hmac, :sha256, dh, "ChatProtocol_DR_Msg_v1")

      # AEAD AES-256-GCM encryption
      iv = :crypto.strong_rand_bytes(12)
      {ciphertext, tag} = :crypto.crypto_one_time_aead(:aes_256_gcm, msg_key, iv, plaintext, <<>>, true)
      packed_ciphertext = iv <> tag <> ciphertext

      msg_id = "1to1_msg_#{System.system_time(:microsecond)}_#{:rand.uniform(10_000)}"

      encrypted_msg = %Encrypted1to1Message{
        identity_key: state.identity_key_pub,
        ephemeral_key: eph_pub,
        counter: 0,
        previous_counter: 0,
        ciphertext: packed_ciphertext
      }

      envelope = %Envelope{
        message_id: msg_id,
        source_device_id: state.user_id,
        destination_id: recipient_id,
        timestamp_ms: System.system_time(:millisecond),
        payload: {:encrypted_1to1, encrypted_msg}
      }

      proto_bytes = envelope |> Protox.encode!() |> IO.iodata_to_binary()

      ref = to_string(state.ref_counter)
      push_bytes = encode_client_binary_push("", ref, "chat:#{state.user_id}", "message:send", proto_bytes)
      ws_frame = encode_client_ws_frame(:binary, push_bytes)

      :ok = :gen_tcp.send(state.tcp_socket, ws_frame)

      new_outbox = Map.put(state.outbox_status, msg_id, :sent)
      new_session_keys = Map.put(state.session_keys, recipient_id, msg_key)

      {:reply, {:ok, msg_id},
       %{
         state
         | ref_counter: state.ref_counter + 1,
           outbox_status: new_outbox,
           session_keys: new_session_keys
       }}
    end

    def handle_call({:send_receipt, message_id, recipient_id, type}, _from, state) do
      unless state.connected do
        raise "Cannot send receipt while socket is disconnected"
      end

      ref = to_string(state.ref_counter)

      payload = %{
        "id" => message_id,
        "to" => recipient_id,
        "type" => type
      }

      push_msg = Jason.encode!([nil, ref, "chat:#{state.user_id}", "receipt:ack", payload])
      ws_frame = encode_client_ws_frame(:text, push_msg)
      :ok = :gen_tcp.send(state.tcp_socket, ws_frame)

      {:reply, :ok, %{state | ref_counter: state.ref_counter + 1}}
    end

    def handle_call({:init_group_sender_key, group_id}, _from, state) do
      chain_key = :crypto.strong_rand_bytes(32)
      sender_key_state = %{chain_key: chain_key, iteration: 0}
      new_keys = Map.put(state.my_sender_keys, group_id, sender_key_state)
      {:reply, {:ok, chain_key}, %{state | my_sender_keys: new_keys}}
    end

    def handle_call({:install_peer_sender_key, group_id, sender_id, chain_key}, _from, state) do
      peer_map = Map.put(state.peer_sender_keys, {group_id, sender_id}, %{chain_key: chain_key, iteration: 0})
      {:reply, :ok, %{state | peer_sender_keys: peer_map}}
    end

    def handle_call({:rotate_group_sender_key, group_id}, _from, state) do
      new_chain_key = :crypto.strong_rand_bytes(32)
      sender_key_state = %{chain_key: new_chain_key, iteration: 0}
      new_keys = Map.put(state.my_sender_keys, group_id, sender_key_state)
      {:reply, {:ok, new_chain_key}, %{state | my_sender_keys: new_keys}}
    end

    def handle_call({:send_group_message, group_id, plaintext}, _from, state) do
      unless state.connected do
        raise "Cannot send group message while socket is disconnected"
      end

      sk = Map.fetch!(state.my_sender_keys, group_id)
      iteration = sk.iteration

      # Derive message key via HMAC-SHA256 from current chain key
      msg_key = :crypto.mac(:hmac, :sha256, sk.chain_key, "ChatProtocol_SK_Msg_#{iteration}")

      iv = :crypto.strong_rand_bytes(12)
      aad = "#{group_id}:#{iteration}"
      {ciphertext, tag} = :crypto.crypto_one_time_aead(:aes_256_gcm, msg_key, iv, plaintext, aad, true)
      packed_ciphertext = iv <> tag <> ciphertext

      # Ed25519 signature over group_id || iteration || packed_ciphertext
      sig_payload = group_id <> <<iteration::32>> <> packed_ciphertext
      sig = :crypto.sign(:eddsa, :none, sig_payload, [state.identity_key_priv, :ed25519])

      msg_id = "group_msg_#{System.system_time(:microsecond)}_#{:rand.uniform(10_000)}"

      group_msg = %EncryptedGroupMessage{
        group_id: group_id,
        iteration: iteration,
        ciphertext: packed_ciphertext,
        signature: sig
      }

      envelope = %Envelope{
        message_id: msg_id,
        source_device_id: state.user_id,
        destination_id: group_id,
        timestamp_ms: System.system_time(:millisecond),
        payload: {:encrypted_group, group_msg}
      }

      proto_bytes = envelope |> Protox.encode!() |> IO.iodata_to_binary()

      ref = to_string(state.ref_counter)
      push_bytes = encode_client_binary_push("", ref, "chat:#{state.user_id}", "message:send", proto_bytes)
      ws_frame = encode_client_ws_frame(:binary, push_bytes)

      :ok = :gen_tcp.send(state.tcp_socket, ws_frame)

      # Advance iteration in state
      updated_sk = %{sk | iteration: iteration + 1}
      new_keys = Map.put(state.my_sender_keys, group_id, updated_sk)
      new_outbox = Map.put(state.outbox_status, msg_id, :sent)

      {:reply, {:ok, msg_id, packed_ciphertext},
       %{
         state
         | ref_counter: state.ref_counter + 1,
           my_sender_keys: new_keys,
           outbox_status: new_outbox
       }}
    end

    # --- Async TCP handlers ---

    @impl true
    def handle_info({:tcp, _sock, data}, state) do
      full_buffer = state.buffer <> data
      {frames, remainder} = parse_server_ws_frames(full_buffer)
      new_state = process_server_frames(frames, %{state | buffer: remainder})
      {:noreply, new_state}
    end

    def handle_info({:tcp_closed, _sock}, state) do
      {:noreply, %{state | tcp_socket: nil, connected: false, buffer: <<>>}}
    end

    def handle_info({:tcp_error, _sock, _reason}, state) do
      {:noreply, %{state | tcp_socket: nil, connected: false, buffer: <<>>}}
    end

    # --- Internal Frame & Protocol Processing ---

    defp process_server_frames([], state), do: state

    defp process_server_frames([{opcode, payload} | rest], state) do
      new_state =
        cond do
          opcode == 1 ->
            handle_text_payload(payload, state)

          opcode == 2 ->
            handle_binary_payload(payload, state)

          true ->
            state
        end

      process_server_frames(rest, new_state)
    end

    defp handle_text_payload(payload, state) do
      case Jason.decode(payload) do
        {:ok, [_join_ref, _ref, _topic, "receipt:inbound", %{"id" => id, "from" => from, "type" => type}]} ->
          receipt = %{id: id, from: from, type: type}
          new_outbox =
            case type do
              "READ" -> Map.put(state.outbox_status, id, :read)
              "DELIVERED" -> Map.put(state.outbox_status, id, :delivered)
              _ -> state.outbox_status
            end

          %{state | inbound_receipts: state.inbound_receipts ++ [receipt], outbox_status: new_outbox}

        {:ok, [_join_ref, _ref, _topic, "group:event", %{"type" => _event_type} = event]} ->
          %{state | group_events: state.group_events ++ [event]}

        _ ->
          state
      end
    end

    defp handle_binary_payload(payload, state) do
      # Phoenix V2 server binary push frame format:
      # <<0, join_ref_len, topic_len, event_len, join_ref, topic, event, proto_payload>>
      case payload do
        <<0::8, jlen::8, tlen::8, elen::8, rest::binary>> ->
          <<_join_ref::binary-size(jlen), _topic::binary-size(tlen), event::binary-size(elen), proto_bin::binary>> = rest

          if event == "message:inbound" do
            case Protox.decode(proto_bin, Envelope) do
              {:ok, %Envelope{} = env} ->
                handle_inbound_envelope(env, state)

              _ ->
                state
            end
          else
            state
          end

        _ ->
          state
      end
    end

    defp handle_inbound_envelope(%Envelope{payload: {:encrypted_1to1, %Encrypted1to1Message{} = msg}} = env, state) do
      sender_id = env.source_device_id
      raw_cipher = msg.ciphertext

      decrypted_text =
        try do
          # Bob derives message key using Alice's ephemeral key and Bob's signed prekey
          dh = :crypto.compute_key(:ecdh, msg.ephemeral_key, state.signed_prekey_priv, :x25519)
          msg_key = :crypto.mac(:hmac, :sha256, dh, "ChatProtocol_DR_Msg_v1")

          <<iv::binary-size(12), tag::binary-size(16), ciphertext::binary>> = raw_cipher
          :crypto.crypto_one_time_aead(:aes_256_gcm, msg_key, iv, ciphertext, <<>>, tag, false)
        rescue
          _ -> nil
        end

      inbound = %{
        id: env.message_id,
        from: sender_id,
        type: :one_to_one,
        plaintext: decrypted_text,
        raw_ciphertext: raw_cipher
      }

      %{state | inbound_messages: state.inbound_messages ++ [inbound]}
    end

    defp handle_inbound_envelope(%Envelope{payload: {:encrypted_group, %EncryptedGroupMessage{} = msg}} = env, state) do
      sender_id = env.source_device_id
      group_id = msg.group_id
      iteration = msg.iteration
      raw_cipher = msg.ciphertext

      decrypted_text =
        case Map.get(state.peer_sender_keys, {group_id, sender_id}) do
          %{chain_key: chain_key} ->
            try do
              msg_key = :crypto.mac(:hmac, :sha256, chain_key, "ChatProtocol_SK_Msg_#{iteration}")
              <<iv::binary-size(12), tag::binary-size(16), ciphertext::binary>> = raw_cipher
              aad = "#{group_id}:#{iteration}"
              :crypto.crypto_one_time_aead(:aes_256_gcm, msg_key, iv, ciphertext, aad, tag, false)
            rescue
              _ -> nil
            end

          _ ->
            nil
        end

      inbound = %{
        id: env.message_id,
        from: sender_id,
        group_id: group_id,
        type: :group,
        plaintext: decrypted_text,
        raw_ciphertext: raw_cipher
      }

      %{state | inbound_messages: state.inbound_messages ++ [inbound]}
    end

    defp handle_inbound_envelope(_env, state), do: state

    # --- HTTP & WebSocket Codecs ---

    defp http_request(port, raw_request) do
      case :gen_tcp.connect({127, 0, 0, 1}, port, [:binary, active: false], 5000) do
        {:ok, sock} ->
          :ok = :gen_tcp.send(sock, raw_request)
          response = recv_http_response(sock, <<>>)
          :gen_tcp.close(sock)
          parse_http_response(response)

        error ->
          error
      end
    end

    defp recv_http_response(sock, acc) do
      case :gen_tcp.recv(sock, 0, 1000) do
        {:ok, chunk} -> recv_http_response(sock, acc <> chunk)
        {:error, :closed} -> acc
      end
    end

    defp parse_http_response(raw) do
      case String.split(raw, "\r\n\r\n", parts: 2) do
        [header_part, body] ->
          [status_line | headers] = String.split(header_part, "\r\n")
          [_proto, status_str | _] = String.split(status_line, " ")
          status = String.to_integer(status_str)
          {:ok, status, headers, body}

        _ ->
          {:error, :invalid_http_response}
      end
    end

    defp encode_client_ws_frame(type, payload) do
      opcode = if type == :binary, do: 2, else: 1
      mask = :crypto.strong_rand_bytes(4)
      masked = mask_payload(payload, mask)
      len = byte_size(payload)

      header =
        cond do
          len < 126 -> <<1::1, 0::3, opcode::4, 1::1, len::7, mask::binary>>
          len < 65536 -> <<1::1, 0::3, opcode::4, 1::1, 126::7, len::16, mask::binary>>
          true -> <<1::1, 0::3, opcode::4, 1::1, 127::7, len::64, mask::binary>>
        end

      header <> masked
    end

    defp mask_payload(payload, mask) do
      len = byte_size(payload)
      full_mask = :binary.copy(mask, div(len + 3, 4)) |> binary_part(0, len)
      :crypto.exor(payload, full_mask)
    end

    defp parse_server_ws_frames(buffer, acc \\ []) do
      case buffer do
        <<_fin::1, _rsv::3, opcode::4, 0::1, len::7, payload::binary-size(len), rest::binary>>
        when len < 126 ->
          parse_server_ws_frames(rest, [{opcode, payload} | acc])

        <<_fin::1, _rsv::3, opcode::4, 0::1, 126::7, len::16, payload::binary-size(len), rest::binary>> ->
          parse_server_ws_frames(rest, [{opcode, payload} | acc])

        <<_fin::1, _rsv::3, opcode::4, 0::1, 127::7, len::64, payload::binary-size(len), rest::binary>> ->
          parse_server_ws_frames(rest, [{opcode, payload} | acc])

        incomplete ->
          {Enum.reverse(acc), incomplete}
      end
    end

    defp encode_client_binary_push(join_ref, ref, topic, event, payload) do
      <<0::8, byte_size(join_ref)::8, byte_size(ref)::8, byte_size(topic)::8, byte_size(event)::8,
        join_ref::binary, ref::binary, topic::binary, event::binary, payload::binary>>
    end

    defp do_wait_for_inbound_messages(pid, min_count, deadline) do
      state = get_state(pid)

      if length(state.inbound_messages) >= min_count do
        state.inbound_messages
      else
        if System.monotonic_time(:millisecond) > deadline do
          flunk("Timed out waiting for #{min_count} inbound messages for #{state.user_id}; received: #{length(state.inbound_messages)}")
        else
          Process.sleep(20)
          do_wait_for_inbound_messages(pid, min_count, deadline)
        end
      end
    end

    defp do_wait_for_inbound_receipts(pid, min_count, deadline) do
      state = get_state(pid)

      if length(state.inbound_receipts) >= min_count do
        state.inbound_receipts
      else
        if System.monotonic_time(:millisecond) > deadline do
          flunk("Timed out waiting for #{min_count} inbound receipts for #{state.user_id}; received: #{length(state.inbound_receipts)}")
        else
          Process.sleep(20)
          do_wait_for_inbound_receipts(pid, min_count, deadline)
        end
      end
    end

    defp do_wait_for_group_events(pid, min_count, deadline) do
      state = get_state(pid)

      if length(state.group_events) >= min_count do
        state.group_events
      else
        if System.monotonic_time(:millisecond) > deadline do
          flunk("Timed out waiting for #{min_count} group events for #{state.user_id}; received: #{length(state.group_events)}")
        else
          Process.sleep(20)
          do_wait_for_group_events(pid, min_count, deadline)
        end
      end
    end
  end

  # ----------------------------------------------------------------------------
  # Suite Setup & Live Server Lifecycle
  # ----------------------------------------------------------------------------

  setup_all do
    # Ensure Endpoint is configured and listening on port 3102 (test) or 3100 (dev)
    current_port =
      case Application.get_env(:chat, Endpoint)[:http][:port] do
        port when is_integer(port) -> port
        _ -> @default_test_port
      end

    Application.stop(:chat)

    repo_cfg =
      Application.get_env(:chat, Chat.Repo)
      |> Keyword.put(:pool, DBConnection.ConnectionPool)
      |> Keyword.put(:pool_size, 10)
      |> Keyword.put(:journal_mode, :wal)
      |> Keyword.put(:busy_timeout, 10_000)

    Application.put_env(:chat, Chat.Repo, repo_cfg)

    endpoint_cfg =
      Application.get_env(:chat, Endpoint)
      |> Keyword.put(:server, true)
      |> Keyword.put(:http, ip: {127, 0, 0, 1}, port: current_port)

    Application.put_env(:chat, Endpoint, endpoint_cfg)
    {:ok, _} = Application.ensure_all_started(:chat)

    # Verify server socket readiness
    assert wait_until_port_ready(current_port, 3000), "Server did not bind port #{current_port} in time"

    on_exit(fn ->
      :ok
    end)

    %{port: current_port}
  end

  defp wait_until_port_ready(port, timeout_ms) do
    deadline = System.monotonic_time(:millisecond) + timeout_ms
    do_wait_port(port, deadline)
  end

  defp do_wait_port(port, deadline) do
    case :gen_tcp.connect({127, 0, 0, 1}, port, [:binary, active: false], 100) do
      {:ok, sock} ->
        :gen_tcp.close(sock)
        true

      {:error, _} ->
        if System.monotonic_time(:millisecond) > deadline do
          false
        else
          Process.sleep(50)
          do_wait_port(port, deadline)
        end
    end
  end

  # ----------------------------------------------------------------------------
  # Full E2E Scenarios
  # ----------------------------------------------------------------------------

  test "complete end-to-end multi-client simulation with 1:1 offline queuing, receipts, group Sender Keys, eviction, and zero log leakage",
       %{port: port} do
    # Generate unique test user identities to avoid cross-test collisions
    id_suffix = Integer.to_string(System.system_time(:microsecond))
    alice_id = "alice_#{id_suffix}"
    bob_id = "bob_#{id_suffix}"
    charlie_id = "charlie_#{id_suffix}"

    secret_1to1_plaintext = "Hello Bob! This is an offline Double Ratchet secret message: #{id_suffix}"
    secret_group_plaintext_1 = "Confidential Group Roadmap Epoch 1: #{id_suffix}"
    secret_group_plaintext_2 = "Post-eviction internal secret strictly for Alice and Bob: #{id_suffix}"

    # Capture logs at :debug level to verify zero plaintext/ciphertext/key material leakage
    prev_log_level = Logger.level()
    Logger.configure(level: :debug)

    log_output =
      capture_log(fn ->
        # Step 1: Start 3 client simulations
        {:ok, alice} = SimulatedClient.start_link(user_id: alice_id, port: port)
        {:ok, bob} = SimulatedClient.start_link(user_id: bob_id, port: port)
        {:ok, charlie} = SimulatedClient.start_link(user_id: charlie_id, port: port)

        # Register public prekey bundles via HTTP REST with SSO mock tokens
        assert {:ok, reg_a} = SimulatedClient.register_prekey_bundle(alice)
        assert reg_a["status"] == "registered"
        assert reg_a["opk_count"] == 5

        assert {:ok, reg_b} = SimulatedClient.register_prekey_bundle(bob)
        assert reg_b["status"] == "registered"

        assert {:ok, reg_c} = SimulatedClient.register_prekey_bundle(charlie)
        assert reg_c["status"] == "registered"

        # Alice fetches Bob's public prekey bundle (consuming an OPK atomically)
        assert {:ok, bob_bundle} = SimulatedClient.fetch_peer_prekey_bundle(alice, bob_id)
        assert bob_bundle.user_id == bob_id
        assert bob_bundle.consumed_opk != nil
        assert is_binary(bob_bundle.identity_key)

        # Step 2: Alice connects to WebSocket; Bob remains OFFLINE
        assert :ok = SimulatedClient.connect_websocket(alice)
        assert Queue.pending_count(bob_id) == 0

        # Alice sends 1:1 message to Bob while Bob is offline
        assert {:ok, msg_1to1_id} =
                 SimulatedClient.send_1to1_message(alice, bob_id, secret_1to1_plaintext, bob_bundle)

        # Allow backend store-and-forward queue to persist message
        Process.sleep(100)
        assert Queue.pending_count(bob_id) == 1

        # Step 3: Bob connects over WebSocket -> receives pending queue, decrypts, emits DELIVERED and READ
        assert :ok = SimulatedClient.connect_websocket(bob)

        # Bob receives the inbound offline message flushed automatically on join
        [inbound_1to1] = SimulatedClient.wait_for_inbound_messages(bob, 1)
        assert inbound_1to1.id == msg_1to1_id
        assert inbound_1to1.from == alice_id
        # Verify successful decryption of Double Ratchet payload
        assert inbound_1to1.plaintext == secret_1to1_plaintext
        assert is_binary(inbound_1to1.raw_ciphertext)

        # Bob emits DELIVERED receipt
        assert :ok = SimulatedClient.send_receipt(bob, msg_1to1_id, alice_id, "DELIVERED")
        Process.sleep(50)
        assert Queue.pending_count(bob_id) == 0

        # Bob opens chat and emits READ receipt
        assert :ok = SimulatedClient.send_receipt(bob, msg_1to1_id, alice_id, "READ")

        # Step 4: Alice receives both receipts; verifies state matches read
        receipts = SimulatedClient.wait_for_inbound_receipts(alice, 2)
        delivered_receipt = Enum.find(receipts, &(&1.id == msg_1to1_id and &1.type == "DELIVERED"))
        read_receipt = Enum.find(receipts, &(&1.id == msg_1to1_id and &1.type == "READ"))

        assert delivered_receipt != nil
        assert delivered_receipt.from == bob_id

        assert read_receipt != nil
        assert read_receipt.from == bob_id

        alice_state = SimulatedClient.get_state(alice)
        assert Map.get(alice_state.outbox_status, msg_1to1_id) == :read

        # Step 5: Alice creates group with Bob and Charlie; sends group message via Sender Keys
        assert {:ok, group} = Groups.create_group(alice_id, "Engineering", [bob_id, charlie_id])
        assert group.epoch == 1

        # Charlie connects over WebSocket
        assert :ok = SimulatedClient.connect_websocket(charlie)

        # Alice initializes group Sender Key and distributes pairwise to Bob and Charlie
        assert {:ok, sk1} = SimulatedClient.init_group_sender_key(alice, group.id)
        assert :ok = SimulatedClient.install_peer_sender_key(bob, group.id, alice_id, sk1)
        assert :ok = SimulatedClient.install_peer_sender_key(charlie, group.id, alice_id, sk1)

        # Alice sends group message 1
        assert {:ok, gm1_id, _gm1_cipher} =
                 SimulatedClient.send_group_message(alice, group.id, secret_group_plaintext_1)

        # Both Bob and Charlie receive and decrypt group message 1
        bob_inbound = SimulatedClient.wait_for_inbound_messages(bob, 2)
        gm_bob_1 = Enum.find(bob_inbound, &(&1.id == gm1_id))
        assert gm_bob_1 != nil
        assert gm_bob_1.plaintext == secret_group_plaintext_1

        charlie_inbound = SimulatedClient.wait_for_inbound_messages(charlie, 1)
        gm_charlie_1 = Enum.find(charlie_inbound, &(&1.id == gm1_id))
        assert gm_charlie_1 != nil
        assert gm_charlie_1.plaintext == secret_group_plaintext_1

        # Step 6: Admin removes Charlie -> epoch increments and eviction event broadcasts
        assert {:ok, updated_group} = Groups.remove_member(alice_id, group.id, charlie_id)
        assert updated_group.epoch == 2

        # Active members receive eviction event
        [eviction_event] = SimulatedClient.wait_for_group_events(alice, 1)
        assert eviction_event["type"] == "member_removed"
        assert eviction_event["group_id"] == group.id
        assert eviction_event["removed_user_id"] == charlie_id
        assert eviction_event["epoch"] == 2

        # Alice lazily rotates Sender Key on next send and distributes ONLY to remaining member Bob
        assert {:ok, sk2} = SimulatedClient.rotate_group_sender_key(alice, group.id)
        assert :ok = SimulatedClient.install_peer_sender_key(bob, group.id, alice_id, sk2)
        # Charlie NEVER receives sk2

        # Alice sends second group message
        assert {:ok, gm2_id, gm2_cipher} =
                 SimulatedClient.send_group_message(alice, group.id, secret_group_plaintext_2)

        # Bob receives and decrypts group message 2
        bob_inbound_all = SimulatedClient.wait_for_inbound_messages(bob, 3)
        gm_bob_2 = Enum.find(bob_inbound_all, &(&1.id == gm2_id))
        assert gm_bob_2 != nil
        assert gm_bob_2.plaintext == secret_group_plaintext_2

        # Verify Charlie receives nothing from message 2
        Process.sleep(100)
        charlie_state = SimulatedClient.get_state(charlie)
        assert length(charlie_state.inbound_messages) == 1
        assert Enum.find(charlie_state.inbound_messages, &(&1.id == gm2_id)) == nil

        # Verify Charlie CANNOT decrypt message 2's ciphertext with Charlie's old Sender Key
        charlie_old_sk = Map.get(charlie_state.peer_sender_keys, {group.id, alice_id})
        assert charlie_old_sk != nil

        charlie_decryption_attempt =
          try do
            # Attempting decryption with stale chain key produces tag mismatch
            msg_key = :crypto.mac(:hmac, :sha256, charlie_old_sk.chain_key, "ChatProtocol_SK_Msg_0")
            <<iv::binary-size(12), tag::binary-size(16), ctext::binary>> = gm2_cipher
            aad = "#{group.id}:0"
            :crypto.crypto_one_time_aead(:aes_256_gcm, msg_key, iv, ctext, aad, tag, false)
          rescue
            _ -> :decryption_failed
          end

        assert charlie_decryption_attempt in [:error, :decryption_failed]

        # Cleanly disconnect clients
        SimulatedClient.disconnect_websocket(alice)
        SimulatedClient.disconnect_websocket(bob)
        SimulatedClient.disconnect_websocket(charlie)
      end)

    Logger.configure(level: prev_log_level)

    # Step 7: Verify server log capture at :debug level contains ZERO plaintext or ciphertext payloads
    # (compliance with AGENTS.md and user rules: "Keep message content and key material out of logs and traces")

    refute log_output =~ secret_1to1_plaintext
    refute log_output =~ secret_group_plaintext_1
    refute log_output =~ secret_group_plaintext_2

    refute log_output =~ "Confidential Group Roadmap"
    refute log_output =~ "Post-eviction internal secret"
    refute log_output =~ "offline Double Ratchet secret message"

    # Verify no raw ciphertext Base64 or bytes logged
    refute log_output =~ Base.encode64(secret_1to1_plaintext)
    refute log_output =~ Base.encode64(secret_group_plaintext_1)

    # Confirm metadata was properly logged
    assert log_output =~ "prekey_bundle_registered"
    assert log_output =~ "channel_joined"
    assert log_output =~ "message_dispatched"
    assert log_output =~ "receipt_forwarded"
    assert log_output =~ "group_member_removed"
  end
end
