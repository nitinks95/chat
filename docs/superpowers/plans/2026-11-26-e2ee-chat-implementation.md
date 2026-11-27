# E2EE Chat Reference Prototype Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a fully functional, verifiable cross-platform (Android & iOS) secure messaging application with a decoupled Elixir backend, featuring 1:1 Double Ratchet messaging, Signal Sender Key group messaging, 4-stage delivery/read receipts, and contact fingerprint verification.

**Architecture:** Client-server architecture with an untrusted, blind Elixir (Phoenix / BEAM) backend acting as a store-and-forward router on port `3100`, paired with a cross-platform Flutter (Dart) mobile client utilizing `libsignal-client` FFI for cryptographic operations and local SQLite for offline-durable outbox and session state.

**Tech Stack:** 
- Mobile Client: Flutter (Dart 3.x), `libsignal-client` (Rust FFI / Dart bindings), `drift` (encrypted SQLite / SQLCipher), `web_socket_channel`, `protobuf`.
- Backend Server: Elixir (1.16+), Phoenix 1.7+ (Channels / WebSockets), Cowboy, Ecto + PostgreSQL (or SQLite for dev), OTP GenServers.

**Spec:** [docs/superpowers/specs/2026-11-26-e2ee-chat-architecture-design.md](file:///Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/docs/superpowers/specs/2026-11-26-e2ee-chat-architecture-design.md)

## Global Constraints

- **Port Block:** Backend server must bind strictly within `3100–3199` (default: port `3100`).
- **Logging Rule:** Message content (plaintext or ciphertext) must NEVER appear in server logs or traces (only routing envelopes: `sender_id`, `recipient_id`, `msg_id`, stanza type, timestamp).
- **Untrusted Server:** Server never generates, handles, or stores private encryption keys or ratchet session states.
- **Single Active Device (Phase 1):** One active mobile client per user identity, with protocol schemas maintaining `device_id` for forward compatibility.
- **Offline Durability:** Mobile client outbox must persist pending messages to local SQLite before network transmission.
- **Lazy Sender Key Rotation:** Group keys rotate lazily upon the next message transmission after member eviction.

## Review Focus

1. **Abrupt Socket Disconnection Mid-Transit:** Sender transmits envelope, socket drops before server ACK. The sender outbox must remain in `Pending` and retry upon reconnect without causing duplicate delivery or ratchet desynchronization.
2. **Offline Recipient Queue Isolation:** In a group of $N$ members, when member Bob acknowledges delivery, offline member Charlie's queued message must remain intact in `messages_queue` until Charlie connects and acknowledges.
3. **Out-of-Order Message Arrival:** Recipient receives message $M_3$ before $M_1$ and $M_2$. Double Ratchet skipped-message-keys mechanism must cache skipped keys and decrypt $M_3$ without breaking the ratchet chain.
4. **Group Eviction Forward Secrecy:** Removed member Charlie attempts to inject or decrypt messages after removal. Charlie must be rejected by the backend roster check on send, and cannot decrypt messages encrypted with newly rotated Sender Keys.
5. **Prekey Pool Exhaustion:** Rapid inbound 1:1 sessions deplete recipient's one-time prekeys ($OPK$). Server and client must trigger automatic replenishment before the pool reaches zero.

---

### Task 1: Protocol Contracts & Wire Schema Definition

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/shared/contracts/chat_protocol.proto`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/shared/contracts/compile_proto.sh`
- Test: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/shared/tests/protocol_test.py`

**Interfaces:**
- Produces: Compiled Protobuf definitions for Elixir (`Protox`) and Dart (`protoc_plugin`):
  - `Envelope`: wrapper for all WebSocket frames (`msg_id`, `source_device_id`, `destination_id`, `timestamp`, `payload`)
  - `PrekeyBundle`: `identity_key`, `signed_prekey`, `signed_prekey_sig`, `one_time_prekeys[]`
  - `Encrypted1to1Message`: `ephemeral_key`, `one_time_prekey_id`, `counter`, `previous_counter`, `ciphertext`
  - `SenderKeyDistributionMessage`: `group_id`, `iteration`, `chain_key`, `signing_key`
  - `EncryptedGroupMessage`: `group_id`, `iteration`, `ciphertext`, `signature`
  - `ReceiptMessage`: `message_id`, `recipient_device_id`, `event_type` (`SENT`, `DELIVERED`, `READ`), `timestamp`

- [ ] **Step 1: Write test validating Protobuf serialization and field constraints**
```python
def test_envelope_roundtrip():
    envelope = Envelope(
        message_id="msg-123",
        source_device_id="dev-alice",
        destination_id="dev-bob",
        timestamp_ms=1764160000000,
        receipt=ReceiptMessage(message_id="msg-123", event_type=ReceiptType.DELIVERED)
    )
    serialized = envelope.SerializeToString()
    deserialized = Envelope.FromString(serialized)
    assert deserialized.message_id == "msg-123"
    assert deserialized.receipt.event_type == ReceiptType.DELIVERED
```
- [ ] **Step 2: Run test to verify it fails**
Run: `python3 /Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/shared/tests/protocol_test.py`
Expected: FAIL (missing `.proto` files / compiled modules).
- [ ] **Step 3: Define `chat_protocol.proto` and build script**
Implement complete Protobuf schema supporting Envelopes, 1:1 X3DH, Double Ratchet stanzas, Sender Keys, and Receipts.
- [ ] **Step 4: Run test to verify it passes**
Run: `python3 /Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/shared/tests/protocol_test.py`
Expected: PASS.
- [ ] **Step 5: Commit contract artifacts**

---

### Task 2: Backend Scaffolding & Public Prekey Directory (Elixir / BEAM)

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/mix.exs`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/lib/chat/application.ex`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/lib/chat/crypto_keys.ex`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/lib/chat_web/endpoint.ex`
- Test: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/test/crypto_keys_test.exs`

**Interfaces:**
- Consumes: Protobuf prekey messages from Task 1.
- Produces:
  - `Chat.CryptoKeys.register_prekey_bundle(user_id, device_id, bundle_params) :: {:ok, bundle} | {:error, term()}`
  - `Chat.CryptoKeys.fetch_prekey_bundle(user_id) :: {:ok, bundle_with_single_opk} | {:error, :not_found}`
  - `POST /api/v1/keys/register` (HTTP endpoint)
  - `GET /api/v1/keys/:user_id` (HTTP endpoint popping one OPK atomically)

- [ ] **Step 1: Write failing ExUnit test for prekey bundle registration and single-use OPK consumption**
```elixir
test "registers prekey bundle and consumes OPK atomically" do
  bundle = %{
    identity_key: <<1::256>>,
    signed_prekey: <<2::256>>,
    signed_prekey_sig: <<3::512>>,
    one_time_prekeys: [%{key_id: 1, public_key: <<4::256>>}, %{key_id: 2, public_key: <<5::256>>}]
  }
  assert {:ok, _} = CryptoKeys.register_bundle("alice", "dev-1", bundle)
  assert {:ok, fetched1} = CryptoKeys.fetch_bundle("alice")
  assert fetched1.consumed_opk.key_id == 1
  assert {:ok, fetched2} = CryptoKeys.fetch_bundle("alice")
  assert fetched2.consumed_opk.key_id == 2
  # When OPK pool is depleted, returns bundle with nil OPK
  assert {:ok, fetched3} = CryptoKeys.fetch_bundle("alice")
  assert fetched3.consumed_opk == nil
end
```
- [ ] **Step 2: Run ExUnit test to verify failure**
Run: `cd /Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend && mix test test/crypto_keys_test.exs`
Expected: FAIL (module not defined).
- [ ] **Step 3: Implement `Chat.CryptoKeys` context, Ecto migrations, and controllers**
Ensure OPK pop uses atomic database transaction (`SELECT ... FOR UPDATE` or atomic delete) to prevent race conditions during concurrent session establishment.
- [ ] **Step 4: Run ExUnit test to verify it passes**
Run: `mix test test/crypto_keys_test.exs`
Expected: PASS.
- [ ] **Step 5: Commit**

---

### Task 3: Backend WebSocket Gateway & Store-and-Forward Queue

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/lib/chat_web/channels/user_socket.ex`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/lib/chat_web/channels/chat_channel.ex`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/lib/chat/messages/queue.ex`
- Test: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/test/chat_channel_test.exs`

**Interfaces:**
- Consumes: `Chat.CryptoKeys` (Task 2), Protobuf envelopes (Task 1).
- Produces:
  - WebSocket connection at `ws://localhost:3100/socket`
  - Ephemeral queuing: `Queue.enqueue(message_id, recipient_id, payload) :: :ok`
  - Queue ACK & purge: `Queue.acknowledge_delivery(message_id, recipient_id) :: :ok`
  - Live routing: Instant dispatch if recipient process active in `Phoenix.Presence`; otherwise write to queue table.

- [ ] **Step 1: Write test for message routing, offline queue buffering, and delivery acknowledgement**
```elixir
test "routes message to online client immediately; queues for offline client and purges on ACK" do
  # Connect Alice socket
  {:ok, _, alice_socket} = socket(UserSocket, "user:alice", %{user_id: "alice", device_id: "dev-a"})
    |> subscribe_and_join(ChatChannel, "chat:alice")

  # Bob is offline initially: Alice sends to Bob
  msg = %{id: "m-1", to: "bob", payload: <<99, 100>>}
  ref = push(alice_socket, "message:send", msg)
  assert_reply ref, :ok, %{status: "ACCEPTED", id: "m-1"}
  assert Queue.pending_count("bob") == 1

  # Bob connects: automatically receives pending queue
  {:ok, _, bob_socket} = socket(UserSocket, "user:bob", %{user_id: "bob", device_id: "dev-b"})
    |> subscribe_and_join(ChatChannel, "chat:bob")
  assert_push "message:inbound", %{id: "m-1", payload: <<99, 100>>}

  # Bob acknowledges delivery
  push(bob_socket, "receipt:ack", %{id: "m-1", type: "DELIVERED"})
  assert Queue.pending_count("bob") == 0
  # Alice receives delivery receipt
  assert_push "receipt:inbound", %{id: "m-1", from: "bob", type: "DELIVERED"}
end
```
- [ ] **Step 2: Run ExUnit test to verify failure**
Run: `mix test test/chat_channel_test.exs`
Expected: FAIL.
- [ ] **Step 3: Implement `ChatChannel`, `UserSocket`, and `Chat.Messages.Queue`**
Enforce port 3100 in `endpoint.ex`. Log ONLY metadata (`from`, `to`, `msg_id`, status), never payload bytes.
- [ ] **Step 4: Run ExUnit test to verify it passes**
Run: `mix test test/chat_channel_test.exs`
Expected: PASS.
- [ ] **Step 5: Commit**

---

### Task 4: Backend Group Roster Management & Ciphertext Fan-Out

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/lib/chat/groups.ex`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/lib/chat/groups/group.ex`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/lib/chat/groups/membership.ex`
- Test: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/services/backend/test/groups_test.exs`

**Interfaces:**
- Consumes: `Chat.Messages.Queue` and `ChatWeb.ChatChannel` (Task 3).
- Produces:
  - `Groups.create_group(admin_user_id, name, member_ids) :: {:ok, group}`
  - `Groups.remove_member(admin_user_id, group_id, target_user_id) :: {:ok, updated_group}`
  - `Groups.fan_out_group_message(sender_user_id, group_id, message_id, payload) :: :ok | {:error, :unauthorized}`

- [ ] **Step 1: Write test for group creation, membership authorization, and multi-recipient fan-out**
```elixir
test "authorizes sender and fans out group ciphertext to all active members" do
  {:ok, group} = Groups.create_group("alice", "Engineering", ["bob", "charlie"])
  assert group.epoch == 1

  # Valid member sends
  assert :ok = Groups.fan_out_group_message("alice", group.id, "gm-1", <<1, 2, 3>>)
  assert Queue.pending_count("bob") == 1
  assert Queue.pending_count("charlie") == 1

  # Non-member rejected
  assert {:error, :unauthorized} = Groups.fan_out_group_message("mallory", group.id, "gm-2", <<1, 2, 3>>)

  # Admin evicts charlie -> epoch increments
  assert {:ok, updated} = Groups.remove_member("alice", group.id, "charlie")
  assert updated.epoch == 2
  assert :ok = Groups.fan_out_group_message("alice", group.id, "gm-3", <<4, 5, 6>>)
  # Bob receives, charlie does not
  assert Queue.pending_count("charlie") == 1 # unchanged from gm-1
end
```
- [ ] **Step 2: Run ExUnit test to verify failure**
Run: `mix test test/groups_test.exs`
Expected: FAIL.
- [ ] **Step 3: Implement `Chat.Groups` context, membership tables, and concurrent fan-out worker**
Ensure member eviction triggers a group system event broadcast so clients know the roster epoch advanced.
- [ ] **Step 4: Run ExUnit test to verify it passes**
Run: `mix test test/groups_test.exs`
Expected: PASS.
- [ ] **Step 5: Commit**

---

### Task 5: Mobile Client Scaffolding & Local SQLite Persistence (Flutter)

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/pubspec.yaml`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/core/database/app_database.dart`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/core/database/tables.dart`
- Test: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/test/database/database_test.dart`

**Interfaces:**
- Produces:
  - `AppDatabase`: SQLite client implementing opaque record stores (`SessionStore`, `SenderKeyStore`, `PreKeyStore`)
  - `MessageDao`: `insertMessage`, `updateStatus(id, Status)`, `watchMessagesForChat(chatId)`
  - `OutboxDao`: `getPendingMessages()`, `markSent(id)`, `markFailed(id)`
  - `ReceiptDao`: `recordReceipt(messageId, memberId, type, timestamp)`

- [ ] **Step 1: Write failing Dart test for message persistence and status transition**
```dart
test('inserts pending message and transitions through sent -> delivered -> read', () async {
  final db = AppDatabase.forTesting();
  final msg = MessageEntry(
    id: 'm-1',
    chatId: 'bob',
    senderId: 'alice',
    content: 'hello',
    status: MessageStatus.pending,
    timestamp: DateTime.now(),
    isGroup: false,
  );
  await db.messageDao.insertMessage(msg);
  expect((await db.outboxDao.getPendingMessages()).length, 1);

  await db.messageDao.updateStatus('m-1', MessageStatus.sent);
  expect((await db.outboxDao.getPendingMessages()).length, 0);

  await db.messageDao.updateStatus('m-1', MessageStatus.delivered);
  final fetched = await db.messageDao.getMessageById('m-1');
  expect(fetched.status, MessageStatus.delivered);
});
```
- [ ] **Step 2: Run flutter test to verify failure**
Run: `cd /Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile && flutter test test/database/database_test.dart`
Expected: FAIL.
- [ ] **Step 3: Implement Drift SQLite schema, DAOs, and migrations**
Configure tables for messages, contacts, group_receipts, and raw binary blob tables for Libsignal records.
- [ ] **Step 4: Run flutter test to verify it passes**
Run: `flutter test test/database/database_test.dart`
Expected: PASS.
- [ ] **Step 5: Commit**

---

### Task 6: Mobile Client Cryptographic Engine (Signal Protocol FFI)

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/core/crypto/signal_engine.dart`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/core/crypto/crypto_storage_adapter.dart`
- Test: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/test/crypto/signal_engine_test.dart`

**Interfaces:**
- Consumes: `AppDatabase` stores from Task 5.
- Produces:
  - `SignalEngine.generatePrekeyBundle() -> PrekeyBundle`
  - `SignalEngine.initiateSession(recipientId, PrekeyBundle) -> Future<void>`
  - `SignalEngine.encrypt1to1(recipientId, Uint8List plaintext) -> Future<Encrypted1to1Message>`
  - `SignalEngine.decrypt1to1(senderId, Encrypted1to1Message) -> Future<Uint8List>`
  - `SignalEngine.calculateSafetyNumber(ownId, otherId) -> String`

- [ ] **Step 1: Write unit test validating X3DH handshake, Double Ratchet encryption/decryption, and out-of-order message handling**
```dart
test('Alice and Bob establish X3DH session and exchange ratcheted messages out of order', () async {
  final aliceEngine = await SignalEngine.createForTest('alice');
  final bobEngine = await SignalEngine.createForTest('bob');

  final bobBundle = await bobEngine.generatePrekeyBundle();
  await aliceEngine.initiateSession('bob', bobBundle);

  // Alice sends M1, M2, M3
  final m1 = await aliceEngine.encrypt1to1('bob', utf8.encode('Message 1'));
  final m2 = await aliceEngine.encrypt1to1('bob', utf8.encode('Message 2'));
  final m3 = await aliceEngine.encrypt1to1('bob', utf8.encode('Message 3'));

  // Bob receives out of order: M2, M3, then M1
  expect(utf8.decode(await bobEngine.decrypt1to1('alice', m2)), 'Message 2');
  expect(utf8.decode(await bobEngine.decrypt1to1('alice', m3)), 'Message 3');
  expect(utf8.decode(await bobEngine.decrypt1to1('alice', m1)), 'Message 1');
});
```
- [ ] **Step 2: Run test to verify failure**
Run: `flutter test test/crypto/signal_engine_test.dart`
Expected: FAIL.
- [ ] **Step 3: Implement `SignalEngine` using `libsignal-client` and connect to SQLite store adapters**
Store session and prekey states securely, handle ratcheting and skipped-keys buffer.
- [ ] **Step 4: Run test to verify it passes**
Run: `flutter test test/crypto/signal_engine_test.dart`
Expected: PASS.
- [ ] **Step 5: Commit**

---

### Task 7: Mobile Client 1:1 Messaging & Outbox State Machine

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/core/sync/outbox_worker.dart`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/core/network/chat_socket_client.dart`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/features/chat/chat_repository.dart`
- Test: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/test/sync/outbox_worker_test.dart`

**Interfaces:**
- Consumes: `AppDatabase` (Task 5), `SignalEngine` (Task 6), Protobuf (Task 1).
- Produces:
  - `ChatRepository.sendMessage(recipientId, text) -> Future<String>`
  - `ChatRepository.sendReadReceipt(messageId, senderId) -> Future<void>`
  - `OutboxWorker.startSync()` / `OutboxWorker.retryFailed()`

- [ ] **Step 1: Write test for offline outbox retry, duplicate suppression, and receipt dispatch**
```dart
test('queues offline message, sends upon socket connect, transitions to sent on ACK', () async {
  final mockSocket = MockChatSocketClient();
  final repo = ChatRepository(db: db, crypto: crypto, socket: mockSocket);

  // Send while offline
  mockSocket.setConnected(false);
  final msgId = await repo.sendMessage('bob', 'offline test');
  expect((await db.messageDao.getMessageById(msgId)).status, MessageStatus.pending);

  // Connect socket -> outbox flushes
  mockSocket.setConnected(true);
  await repo.outboxWorker.flush();
  expect(mockSocket.sentMessages.length, 1);

  // Server replies ACCEPTED
  mockSocket.simulateServerAck(msgId);
  expect((await db.messageDao.getMessageById(msgId)).status, MessageStatus.sent);
});
```
- [ ] **Step 2: Run test to verify failure**
Run: `flutter test test/sync/outbox_worker_test.dart`
Expected: FAIL.
- [ ] **Step 3: Implement `OutboxWorker`, `ChatSocketClient`, and `ChatRepository`**
Implement exponential backoff retry loop and ensure messages are persisted to SQLite prior to socket emit.
- [ ] **Step 4: Run test to verify it passes**
Run: `flutter test test/sync/outbox_worker_test.dart`
Expected: PASS.
- [ ] **Step 5: Commit**

---

### Task 8: Mobile Client Group Messaging & Lazy Sender Key Rotation

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/features/groups/group_crypto_service.dart`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/features/groups/group_repository.dart`
- Test: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/test/groups/group_crypto_test.dart`

**Interfaces:**
- Consumes: `SignalEngine` (Task 6), `ChatRepository` (Task 7).
- Produces:
  - `GroupCryptoService.sendGroupMessage(groupId, plaintext) -> Future<void>`
  - `GroupCryptoService.processGroupMessage(groupId, senderId, ciphertext) -> Future<String>`
  - `GroupCryptoService.invalidateSenderKey(groupId) -> Future<void>` (called on member eviction event)

- [ ] **Step 1: Write test for group Sender Key creation, SKDM distribution, and lazy rotation on member removal**
```dart
test('group members exchange messages via Sender Keys; key rotates lazily after member removal', () async {
  final alice = await TestPeer.create('alice');
  final bob = await TestPeer.create('bob');
  final charlie = await TestPeer.create('charlie');

  // Alice creates group and sends first message (generates & distributes SKDM via 1:1)
  await alice.groupService.createGroup('g-1', ['bob', 'charlie']);
  await alice.groupService.sendGroupMessage('g-1', 'Welcome');

  expect(await bob.groupService.receiveLatest('g-1'), 'Welcome');
  expect(await charlie.groupService.receiveLatest('g-1'), 'Welcome');

  // Charlie is evicted
  await alice.groupService.onMemberEvicted('g-1', 'charlie');
  expect(await alice.groupService.isSenderKeyStale('g-1'), true);

  // Alice sends next message -> lazily rotates Sender Key and sends SKDM strictly to Bob
  await alice.groupService.sendGroupMessage('g-1', 'Secret update');
  expect(await bob.groupService.receiveLatest('g-1'), 'Secret update');
  // Charlie cannot decrypt with old key
  expect(() => charlie.groupService.receiveLatest('g-1'), throwsA(isA<DecryptionException>()));
});
```
- [ ] **Step 2: Run test to verify failure**
Run: `flutter test test/groups/group_crypto_test.dart`
Expected: FAIL.
- [ ] **Step 3: Implement `GroupCryptoService` with Sender Key distribution and lazy rotation logic**
- [ ] **Step 4: Run test to verify it passes**
Run: `flutter test test/groups/group_crypto_test.dart`
Expected: PASS.
- [ ] **Step 5: Commit**

---

### Task 9: Contact Management & Safety Number Verification

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/features/contacts/contact_repository.dart`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/lib/features/contacts/safety_number_helper.dart`
- Test: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/clients/mobile/test/contacts/contact_repository_test.dart`

**Interfaces:**
- Consumes: `AppDatabase` (Task 5), `SignalEngine` (Task 6).
- Produces:
  - `ContactRepository.addContact(userId, displayName) -> Future<Contact>`
  - `ContactRepository.verifyIdentityKey(userId, remoteIdentityKey) -> Future<VerificationStatus>`
  - `SafetyNumberHelper.formatFingerprint(Uint8List fingerprint) -> String` (human-readable 12-group 60-digit or QR format)

- [ ] **Step 1: Write test for contact addition, fingerprint generation, and alert on identity key change**
```dart
test('formats safety number and detects key change', () async {
  final repo = ContactRepository(db: db);
  final ik1 = Uint8List.fromList(List.filled(32, 1));
  await repo.saveContactKey('bob', ik1);
  final num1 = SafetyNumberHelper.compute(ownKey: aliceKey, peerKey: ik1);
  expect(num1.length, 60);

  // Bob's key changes (device reinstall)
  final ik2 = Uint8List.fromList(List.filled(32, 2));
  final status = await repo.verifyIdentityKey('bob', ik2);
  expect(status, VerificationStatus.keyChangedAlert);
});
```
- [ ] **Step 2: Run test to verify failure**
Run: `flutter test test/contacts/contact_repository_test.dart`
Expected: FAIL.
- [ ] **Step 3: Implement `ContactRepository` and `SafetyNumberHelper`**
- [ ] **Step 4: Run test to verify it passes**
Run: `flutter test test/contacts/contact_repository_test.dart`
Expected: PASS.
- [ ] **Step 5: Commit**

---

### Task 10: End-to-End System Integration & Verification

**Files:**
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/tests/integration/e2e_messaging_test.exs`
- Create: `/Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/tests/integration/run_e2e_suite.sh`

**Interfaces:**
- Exercises: Tasks 1 through 9 against a live Elixir backend on port `3100`.

- [ ] **Step 1: Write automated end-to-end multi-client simulation test**
Simulate 3 clients (Alice, Bob, Charlie) connecting over WebSockets to port 3100:
1. Register identity & prekey bundles via SSO mock tokens.
2. Alice sends 1:1 message to Bob while Bob is offline.
3. Bob connects: receives pending message, decrypts via Double Ratchet, emits `DELIVERED`, opens chat to emit `READ`.
4. Alice receives both receipts; verifies state matches `read`.
5. Alice creates group with Bob and Charlie; sends group message via Sender Keys.
6. Admin removes Charlie; Alice sends second group message; verify Charlie receives nothing and cannot decrypt.
- [ ] **Step 2: Run E2E suite against test server**
Run: `bash /Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/tests/integration/run_e2e_suite.sh`
Expected: ALL PASS.
- [ ] **Step 3: Verify server log capture contains zero plaintext or ciphertext payloads**
Inspect log output from test run to confirm compliance with `AGENTS.md`.
- [ ] **Step 4: Commit**
