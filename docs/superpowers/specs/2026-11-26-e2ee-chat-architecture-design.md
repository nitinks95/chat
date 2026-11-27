# Architecture & System Design: Production-Grade E2EE Chat Reference Prototype

**Date:** 2026-11-26  
**Status:** DRAFT (Under Review)  
**Authors:** Senior Architect & CTO  
**Target Repositories:**  
- Client: `chat-client` (Flutter — Android & iOS)  
- Backend: `chat-server` (Elixir / BEAM — Separate Repo)  

---

## 1. Intent & The "Why"

Build an audit-grade, verifiable, cross-platform reference implementation of a modern secure messaging system modeled after the WhatsApp/Signal architectural lineage documented in [docs/REVERSE_ENG.md](file:///Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/docs/REVERSE_ENG.md). 

The primary goal is not visual polish or commercial user acquisition, but **protocol correctness, cryptographic rigor, deterministic delivery lifecycle tracking, and clean separation of concerns**. 

The system demonstrates:
- End-to-end encryption with forward secrecy and post-compromise security for 1:1 chats.
- Scalable group messaging via Signal Sender Keys.
- Unambiguous 4-stage message delivery state tracking (`Pending` → `Sent` → `Delivered` → `Read`).
- An untrusted "blind" backend router that cannot read message payloads, does not log content, and operates purely as a store-and-forward relay.
- Extensibility for upcoming modules: WebRTC calling signaling, out-of-band encrypted media/document storage, zero-knowledge secrets management, and calendar coordination.

---

## 2. Goals, Non-Goals, and Anti-Goals

### Goals
- **True End-to-End Encryption:** All chat message bodies and attachments are encrypted and decrypted strictly on mobile endpoints using modern Signal Protocol primitives (X3DH, Double Ratchet, Sender Keys).
- **Cross-Platform Parity:** A single client codebase (Flutter/Dart) targeting Android and iOS with 100% identical cryptographic state transitions, local outbox logic, and network protocol behavior.
- **Single Active Device Scope (Phase 1):** One active mobile device per user account for the reference prototype, while maintaining a device-aware schema (`user_id` + `device_id`) to support multi-device companion sync in Phase 2.
- **SSO + Cryptographic Identity Binding:** Users authenticate via standard SSO/OIDC (Google, Apple, or OIDC provider). The client device generates private cryptographic keys locally in hardware keystores and signs a public key attestation to bind its Identity Key to the verified SSO account.
- **Untrusted Routing Layer:** The backend server handles connection persistence, ephemeral queuing, and metadata routing, but has zero access to encryption keys or plaintext.
- **State Machine Reliability:** Deterministic offline outbox with durable SQLite persistence on mobile devices, ensuring messages eventually send and reconcile across network dropouts.
- **Group Management:** Full administrative capabilities (create group, add/remove members, promote/demote admins, group metadata updates) paired with cryptographic Sender Key distribution.
- **Contact Management:** User identity verification via public key fingerprints / safety numbers, address book discovery, and contact roster management.
- **Compliance with AGENTS.md:** Backend binds strictly to port range `3100–3199`; zero message content in server logs or traces.

### Non-Goals
- Complex visual styling, animations, or social feed features (UI will be minimalist and functional).
- Direct SMS / PSTN cellular bridge integration.
- Server-side search or indexing of message content.

### Anti-Goals
- **No Key Escrow or Backdoors:** The server must never hold private keys or backup keys that would allow it to decrypt user messages.
- **No In-Band Blob Streaming:** Large media files must never pass directly through the WebSocket chat message loop.
- **No Logging of Ciphertext or Plaintext:** Server logs must capture only routing envelopes (source device ID, target device ID, message ID, timestamp, stanza type) and never payload content.

---

## 3. Constraints & Operating Boundaries

- **Port Block:** Backend server listens on port `3100` (within user-specified `3100–3199` range).
- **Logging Rule:** `Keep message content out of logs and traces` per workspace [AGENTS.md](file:///Users/nitin.kanchi/Documents/personal/trunk_call/poc_rea/chat/AGENTS.md).
- **Mobile Background Execution:** Both iOS (APNs silent notifications) and Android (FCM / WorkManager) must be accommodated for waking the app to deliver receipts or sync pending envelopes.
- **Decoupled Repositories:** Backend is maintained in an independent repository from the client code.

---

## 4. Architectural Approaches & Selection

During system evaluation, three primary stack combinations were evaluated:

1. **Option 1: Elixir (BEAM / Phoenix) Backend + Flutter (Dart + Libsignal FFI) Client**
   - *Strengths:* Erlang BEAM provides the exact architectural model proven by WhatsApp (lightweight process per device, soft real-time supervision trees, zero-broker in-memory group fan-out, native presence tracking). Flutter guarantees identical ARM-compiled crypto and outbox logic across iOS and Android without maintaining dual codebases.
   - *Trade-offs:* Requires Elixir/OTP tooling on backend.
   - *Verdict:* **Selected**.

2. **Option 2: Go Backend + Flutter Client**
   - *Strengths:* Single static binary, low memory footprint, large ecosystem.
   - *Trade-offs:* Lacks BEAM's built-in process isolation and native pubsub fan-out; requires external broker (Redis/NATS) for multi-node distribution and manual mutex locks for stateful connection tables.
   - *Verdict:* Viable alternative, but rejected in favor of BEAM's superior actor-model alignment with telecom/messaging.

3. **Option 3: Node.js/TypeScript Backend + React Native Client**
   - *Strengths:* Familiar unified language (JavaScript/TypeScript).
   - *Trade-offs:* Node's single-threaded event loop becomes a bottleneck under high-frequency receipt floods and group fan-out. React Native's JS-to-Native bridge introduces performance latency and race conditions during intensive Double Ratchet key derivations and background wakeups.
   - *Verdict:* Rejected.

---

## 5. System Architecture

```mermaid
flowchart TD
    subgraph Mobile Devices ["Mobile Clients (Flutter: Android & iOS)"]
        A["Sender Device (Alice)"]
        B["Recipient Device (Bob)"]
        C["Group Member (Charlie)"]
    end

    subgraph Backend ["Untrusted Backend (Elixir / BEAM: Port 3100)"]
        WS["WebSocket Gateway (Phoenix Channels / Cowboy)"]
        Registry["Device Connection Registry (OTP Registry)"]
        Queue["Store-and-Forward Outbox (PostgreSQL / Mnesia)"]
        Keys["Public Prekey Directory"]
        Roster["Group Roster & Permissions Manager"]
    end

    subgraph External ["External Auxiliary Storage"]
        S3["Blob Storage (MinIO / S3 for Encrypted Files)"]
    end

    A <-->|TLS + Protobuf over WebSocket| WS
    B <-->|TLS + Protobuf over WebSocket| WS
    C <-->|TLS + Protobuf over WebSocket| WS

    WS <--> Registry
    WS <--> Queue
    WS <--> Keys
    WS <--> Roster

    A -.->|Direct Encrypted Upload| S3
    B -.->|Direct Encrypted Download| S3
```

---

## 6. Detailed Component Design

### 6.1 Backend Architecture (`chat-server` — Elixir)

The backend is structured using **Phoenix / OTP Contexts**:

```
chat_server/
├── lib/
│   ├── chat/
│   │   ├── accounts/          # User registration, authentication, auth tokens
│   │   ├── crypto_keys/       # Public identity keys, signed prekeys, one-time prekeys
│   │   ├── chat/              # Blind message routing, ephemeral outbox queue, receipts
│   │   ├── groups/            # Group metadata, membership rosters, admin roles, permissions
│   │   └── presence/          # Device online/offline status, socket tracking
│   ├── chat_web/
│   │   ├── channels/          # Real-time WebSocket connection handling
│   │   │   ├── user_socket.ex
│   │   │   └── chat_channel.ex
│   │   ├── controllers/       # HTTP REST endpoints for prekey registration/fetch
│   │   └── endpoint.ex        # HTTP/WebSocket listener on Port 3100
```

#### Key Backend Processes & OTP Supervision
1. **`ChatChannel` (`GenServer` per device connection):**
   - Authenticates device JWT on socket handshake.
   - Registers device in `Chat.Presence`.
   - Flushes undelivered queued messages to the device immediately upon connect.
   - Receives encrypted inbound stanzas and handles dispatch:
     - If destination device process is active in `Registry`, delivers instantly.
     - If destination device is offline, saves a record to durable `messages_queue` table (keyed by `message_id`, `recipient_id`, `state`) and triggers push notification wake-up.
2. **`Public Prekey Directory`:**
   - Stores public identity keys ($IK$), signed prekeys ($SPK$), and pools of one-time prekeys ($OPK$).
   - Alerts clients when their available one-time prekey pool drops below threshold (< 20).
3. **`Group Router & Fan-Out`:**
   - Validates that the sender is an authorized active member of the target group (server-enforced group roster authority).
   - Reads recipient device list for all group members.
   - Performs concurrent in-memory fan-out of the single group ciphertext to each recipient device mailbox.
   - Enqueues separate per-recipient queue records for any members currently offline.
4. **`Receipt Dispatcher`:**
   - Forwards delivery and read acknowledgements back to the original message sender.
   - Automatically drops a message record from `messages_queue` strictly when that specific recipient device's delivery acknowledgement (`DELIVERED`) is confirmed, ensuring other offline members do not lose their copies.

---

### 6.2 Mobile Client Architecture (`chat-client` — Flutter)

The client uses a modular, testable Clean Architecture:

```
lib/
├── core/
│   ├── crypto/              # FFI bindings to Libsignal (X3DH, Double Ratchet, Sender Key)
│   ├── database/            # Local encrypted SQLite (drift/sqflite)
│   ├── network/             # WebSocket client, reconnection manager, TLS pinning
│   └── sync/                # Outbox synchronization service, backoff scheduler
├── features/
│   ├── auth/                # Phone/ID registration, key generation, prekey publishing
│   ├── contacts/            # Contact discovery, safety number verification
│   ├── chat/                # 1:1 messaging, outbox state machine, read receipts
│   └── groups/              # Group creation, member administration, sender key rotation
└── presentation/
    ├── screens/             # Minimal functional screens (ChatList, ChatRoom, Contacts, GroupInfo)
    └── widgets/             # Reusable UI components
```

#### Local SQLite Database Schema
The client endpoint maintains local state using SQLite, matching standard `libsignal-client` storage models:
*   `signal_sessions`: Opaque serialized `SessionRecord` byte blobs indexed by `(address, device_id)` implementing `SessionStore`.
*   `signal_prekeys` & `signal_signed_prekeys`: Opaque serialized prekey records implementing `PreKeyStore` and `SignedPreKeyStore`.
*   `signal_sender_keys`: Opaque serialized sender key records implementing `SenderKeyStore` indexed by `(group_id, sender_address)`.
*   `contacts`: User ID, display name, public identity key fingerprint, verification status (`verified`, `unverified`, `changed`).
*   `groups`: Group ID, name, admin list, membership epoch.
*   `messages`:
    - `id` (UUID generated by client)
    - `chat_id` (Recipient user ID or Group ID)
    - `sender_id`
    - `content` (Plaintext string or metadata descriptor)
    - `status` (`pending`, `sent`, `delivered`, `read`, `failed`)
    - `timestamp`
    - `is_group` (Boolean)
*   `group_message_receipts`: Auxiliary table for tracking granular group fan-in:
    - `message_id`
    - `member_id`
    - `status` (`delivered`, `read`)
    - `updated_at`

---

## 7. Cryptographic Protocol Specifications

### 7.1 Key Initialization, Registration & SSO Binding
1. **User Authentication via SSO (OAuth2 / OIDC):**
   - The user authenticates using an existing identity provider (e.g. Google, Apple, or OIDC).
   - The client receives a signed ID token (JWT) from the SSO provider and submits it to the Elixir backend via `POST /api/v1/auth/sso`.
   - The Elixir backend validates the token signature against the provider's JWKS and extracts the canonical `user_id` and email.
2. **Local Key Generation:**
   - Once authenticated, the mobile client creates:
     - Identity Key Pair: $IK_{user}$ (Curve25519 / Ed25519)
     - Signed Prekey Pair: $SPK_{user}$ with cryptographic signature: $Sig_{IK}(SPK)$
     - One-Time Prekey Pool: $OPK_1, OPK_2, ... OPK_{100}$
   - All private keys are stored securely in local hardware keystores (iOS Keychain / Android Keystore) and never leave the device.
3. **Cryptographic Identity Binding:**
   - The client signs a registration attestation nonce generated by the server: $Sig_{IK}(user\_id || device\_id || nonce)$.
   - Client uploads public material to `POST /api/v1/keys/register`:
     - $IK_{pub}$, $SPK_{pub}$, $Sig_{IK}(SPK)$, and the pool of $OPK_{pub}$ keys.
   - The Elixir backend binds this public prekey bundle to the authenticated SSO `user_id` in `Chat.CryptoKeys`.
   - Subsequent WebSocket connections authenticate using a short-lived bearer token signed by the server after the client solves an Ed25519 signature challenge on connect.
4. **Device Migration & Safety Numbers:**
   - If a user signs into a new device via SSO, a fresh $IK_{user}$ is generated.
   - Contacts are notified via a safety number update ("Alice's safety number has changed") to protect against unauthorized device swaps.

### 7.2 1:1 Session Establishment (X3DH) & Double Ratchet
```mermaid
sequenceDiagram
    participant Alice as Alice (Client)
    participant Server as Elixir Server
    participant Bob as Bob (Client)

    Note over Alice, Bob: Session Initialization (X3DH)
    Alice->>Server: Request Bob's Prekey Bundle
    Server-->>Alice: Bob's (IK_bob, SPK_bob, Sig_bob, OPK_bob_1)
    Alice->>Alice: Verify Sig_bob using IK_bob
    Alice->>Alice: Generate ephemeral key EK_alice
    Alice->>Alice: Compute DH1=DH(IK_a, SPK_b), DH2=DH(EK_a, IK_b), DH3=DH(EK_a, SPK_b), DH4=DH(EK_a, OPK_b)
    Alice->>Alice: SK = KDF(DH1 || DH2 || DH3 || DH4)
    Alice->>Alice: Initialize Double Ratchet session

    Note over Alice, Bob: Initial Message Transmission
    Alice->>Alice: Encrypt message payload with derived message key
    Alice->>Server: Send Stanza: {to: Bob, IK_a, EK_a, OPK_b_id, ciphertext}
    Server-->>Bob: Forward Stanza (or queue if Bob offline)
    Bob->>Bob: Fetch local OPK_b_1 private key
    Bob->>Bob: Reconstruct DH1..DH4, derive SK, initialize matching Double Ratchet
    Bob->>Bob: Decrypt ciphertext & delete OPK_b_1 private key
    Bob->>Server: ACK: Stanza received
```

Subsequent messages between Alice and Bob use symmetric ratcheting with periodic Diffie-Hellman ratcheting steps whenever turns exchange, providing continuous forward secrecy and break-in recovery.

### 7.3 Group Messaging (Signal Sender Keys)
To avoid $O(N)$ message encryptions on mobile devices:
1. **Group Setup / Key Distribution:**
   - Alice creates a 32-byte random Chain Key ($CK_A$) and an Ed25519 Signing Key Pair ($SK_A$).
   - Alice wraps $\{CK_A, SK_{A,pub}\}$ into a *Sender Key Distribution Message* (SKDM).
   - Alice encrypts this SKDM individually to each group member (Bob, Charlie) using their existing 1:1 pairwise E2EE sessions.
2. **Sending a Group Message:**
   - Alice advances her symmetric chain: $MK = HMAC(CK_A, "MessageKey")$, $CK_A = HMAC(CK_A, "NextChain")$.
   - Alice encrypts the group message plaintext once using $MK$ (AES-256-GCM) and signs the ciphertext with $SK_{A,priv}$.
   - Alice transmits **one single ciphertext stanza** to the Elixir backend with the target `group_id`.
3. **Server Fan-Out:**
   - Elixir backend verifies Alice's membership in `group_id`.
   - Backend duplicates the envelope and forwards it over active sockets (or outboxes) to all current member devices.
4. **Recipient Decryption:**
   - Bob and Charlie receive the ciphertext, verify Alice's signature using $SK_{A,pub}$, advance their stored copy of Alice's sender chain, and decrypt the payload.
5. **Membership Changes & Lazy Ratchet Rotation:**
   - When a member is removed from a group or the membership epoch advances, remaining members do not immediately storm the network with simultaneous re-key messages.
   - Instead, active members mark their local Sender Key state for that group as **stale (invalidated)**.
   - **Lazy Rotation:** When an active member next composes and transmits a message to the group, the client detects the stale key, generates a brand new Sender Key ($CK_A, SK_A$), distributes the new SKDM strictly to the current active roster via 1:1 sessions, and then transmits the encrypted group message.
   - This prevents $O(N^2)$ network re-key floods on mobile connections while maintaining rigorous forward secrecy against removed members.

---

## 8. Message Delivery & Receipt State Machine

Every message transitions through 4 deterministic states:

```mermaid
stateDiagram-v2
    [*] --> Pending: Composed & stored in local outbox
    Pending --> Sent: Server transmits ACCEPTED ack (single tick)
    Sent --> Delivered: Recipient device transmits DELIVERED ack (double grey tick)
    Delivered --> Read: Recipient opens chat / views message (double blue tick)
```

1. **`Pending`:** Message written to local SQLite database. Background sync worker continuously attempts transmission to WebSocket.
2. **`Sent`:** Server receives stanza, validates authentication, persists to delivery queue, and returns `{status: "ACCEPTED", msg_id: "..."}` to sender.
3. **`Delivered`:** Recipient device downloads ciphertext, successfully authenticates/persists envelope in local SQLite, and sends `{type: "RECEIPT", event: "DELIVERED", msg_id: "..."}` to server. Server routes this receipt to sender and deletes queued copy.
4. **`Read`:** When recipient UI enters foreground and chat view renders message, client emits `{type: "RECEIPT", event: "READ", msg_id: "..."}` to server. Server routes to sender. Sender updates SQLite message state to `read`.

---

## 9. Future Add-On Modular Interfaces

The system is explicitly structured to support future capabilities without breaking the core chat engine:

1. **WebRTC Calling (Audio/Video):**
   - Handled directly within the existing `ChatChannel` WebSocket connection as a distinct stanza type (`CALL_SIGNALING`).
   - Carries SDP offers, answers, and ICE candidates.
   - Dedicated `Chat.Calls.CallSession` `GenServer` tracks call state (`ringing`, `in_progress`, `ended`).
2. **Encrypted Document / Media Storage:**
   - Chat message contains only metadata: `{type: "media", url: "https://...", key: "...", iv: "...", sha256: "..."}`.
   - S3/MinIO service operates out-of-band via pre-signed upload/download URLs issued by `ChatWeb.MediaController`.
3. **Zero-Knowledge Secrets Manager:**
   - Client derives encryption keys locally via Argon2id from a master secret.
   - Separate Phoenix context (`Chat.Vault`) stores encrypted ciphertext blobs with zero server-side access to plaintext.
4. **Calendar Organizer:**
   - Structured JSON event payloads (`EVENT_INVITE`, `EVENT_UPDATE`) routed over chat or managed via standard REST endpoints in `Chat.Calendar`.

---

## 10. Verification & Test Plan

1. **Cryptographic Vectors:** Unit tests in Dart verifying X3DH derivation and Double Ratchet out-of-order skipped-key handling against known Signal test vectors.
2. **Network Resilience & Outbox Retries:** Simulation of abrupt socket termination during transit; verify messages remain `Pending` and retransmit automatically on reconnect without generating duplicates.
3. **Group Fan-Out & Rotation:** Test group creation, 3-device messaging, removing 1 member, and confirming cryptographic forward secrecy (removed member cannot decrypt subsequent group messages).
4. **Receipt Progression:** End-to-end verification that `Pending` → `Sent` → `Delivered` → `Read` events propagate correctly across 2 separate physical mobile devices.
5. **Server Load & Port Enforcement:** Automated load test on Elixir server running on port `3100`, verifying zero plaintext payloads in server log captures.

---

## 11. Left to the Builder

- Concrete Protobuf definitions (`.proto`) for binary socket stanzas.
- Specific database migration files and SQL indexes for Elixir/Ecto and Flutter/Drift.
- Dockerfile and container deployment scripts for Elixir releases.
- Screen layout and navigation wiring for the minimal Flutter UI screens.
