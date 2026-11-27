# WhatsApp Messaging and Group Management — Reverse-Engineering Report

**Investigation date:** 2026-11-26  
**Target artifact:** `/Applications/WhatsApp.localized/WhatsApp.app`  
**Target version:** `26.46.72` (`CFBundleVersion` `1120483277`)  
**Bundle identifier:** `net.whatsapp.WhatsApp`

## 1. Scope and evidence standard

This report reconstructs how ordinary personal WhatsApp messages and group messages are sent, received, encrypted, synchronized, and administratively managed.

Claims are classified as:

- **Observed — shipped artifact:** recovered by REA from the installed WhatsApp application.
- **Observed — vendor documentation:** explicitly documented by WhatsApp, Meta, Signal, or current WhatsApp Help Center material.
- **Derived:** a direct consequence of multiple observations.
- **Inferred:** a likely implementation required by the observed behavior, but not proven by the available artifact or runtime evidence.
- **Unknown:** not established by the available evidence.

This investigation did **not** access personal chats, contact databases, encryption keys, credentials, or message contents. It did not send messages, modify groups, attach a debugger, intercept live traffic, or execute an untrusted application build.

## 2. REA evidence inventory

### E1 — Installed application plist

- **Evidence ID:** `ev_6a30c1e594bf0dc0b1a444800d3e4a647202f8f59bb05d2f66cb2b4ca216d31f`
- **Authority:** shipped artifact
- **Source SHA-256:** `4e021abf65d81bf00203b18b7ede18aef0a4653ed40c979bca1cc00fe805e212`
- **Provider:** `native-macos`
- **Operation:** `inspect_plist`

Observed declarations include:

- background processing identifiers for background fetch, iCloud backup, database maintenance, storage management, canonical-user management, scam-group-message processing, large-model download, and bot-session cleanup;
- background modes for audio, fetch, location, processing, remote notification, and VoIP;
- user activities for sending, reading, and searching messages and starting audio/video calls;
- document types for images, audio, and video;
- local-network, camera, microphone, contacts, notification, photo, and location capabilities;
- application URL schemes including `whatsapp` and `whatsapp-consumer`.

These declarations prove capability and OS integration, not the implementation of the underlying network protocol.

### E2 — Release exposure audit

- **Evidence ID:** `ev_ccd5d3ce7712e60d2dc8acfddf82a06228152873e735541bc94b70c69fb92bbb`
- **Authority:** shipped artifact
- **Artifact identity SHA-256:** `6126e4818ce6981e79b4b940f3404226534ee6d9d66352576e7fa92e0b364883`
- **Provider:** `rea-release-exposure`
- **Operation:** `audit_release_exposure`

REA scanned 427 text members, skipped 717 members under its bounded allowances, and observed no exposed credential-marker hits in the assessed sample. Twelve checks remained unknown and three were not assessed. The report explicitly does not establish that the application is secure.

The installed application is a native universal Mach-O bundle. No Hopper, Ghidra, IDA, JADX, or Kuna provider was available, so native function-level decompilation was outside this pass.

## 3. System model

```mermaid
flowchart LR
    A[Sender device] -->|persistent encrypted channel| R[WhatsApp routing service]
    R -->|push or queued ciphertext| B[Recipient device]
    B -->|delivery/read/play receipts| R
    R -->|receipt events| A

    A -->|encrypted media blob| O[Blob storage / delivery edge]
    A -->|E2EE media descriptor| R
    B -->|ciphertext download| O

    K[Public-key directory and prekeys] --> A
    K --> B
```

The architecture separates:

1. **Control and routing:** user/device addressing, group membership, message identifiers, delivery state, and push/queue behavior.
2. **End-to-end content protection:** performed on participating devices.
3. **Large-object delivery:** encrypted attachment bytes move independently from the small chat envelope.
4. **Local state:** decrypted history, indexes, pending operations, and ratchet/session state live on endpoints.
5. **Multi-device synchronization:** encrypted history and application state are copied between a user's authorized devices.

## 4. One-to-one session establishment

WhatsApp states that personal messages use the Signal Protocol. Signal's asynchronous model allows the first encrypted message to be created while the recipient is offline.

```mermaid
sequenceDiagram
    participant B as Recipient device
    participant S as WhatsApp services
    participant A as Sender device

    B->>S: Publish identity key, signed prekey, one-time prekeys
    A->>S: Request recipient-device prekey bundle
    S-->>A: Identity key + signed prekey + optional one-time prekey
    A->>A: Verify signature and derive shared secret
    A->>A: Create ratcheted encryption session
    A->>S: Initial encrypted message + session header
    S-->>B: Queue/push ciphertext
    B->>B: Derive matching session and decrypt locally
```

**Observed — vendor documentation:** X3DH-style prekeys establish an asynchronous shared secret; Double Ratchet derives fresh message keys and advances sending/receiving chains. [Signal X3DH](https://signal.org/docs/specifications/x3dh/), [Signal Double Ratchet](https://signal.org/docs/specifications/doubleratchet/)

**Observed — vendor documentation:** WhatsApp uses the Signal Protocol as its E2EE foundation and uses an additional Noise-protected client/server connection. Current interoperability documentation describes compact protobuf message structures carried in optimized XML stanzas. [Meta messaging architecture](https://engineering.fb.com/2024/03/06/security/whatsapp-messenger-messaging-interoperability-eu/)

**Derived:** transport encryption and E2EE serve different purposes. Noise/TLS-like protection protects the device-to-service hop; Signal keys protect message content from the service itself.

## 5. Sending a message

```mermaid
sequenceDiagram
    participant UI as Sender UI
    participant C as Sender client
    participant S as WhatsApp routing
    participant R as Recipient client

    UI->>C: Compose and press Send
    C->>C: Allocate stable message ID and local pending record
    C->>C: Serialize content and metadata
    C->>C: Derive one-time message key and encrypt
    C->>S: Encrypted stanza over persistent channel
    S-->>C: Server acceptance acknowledgement
    S-->>R: Push immediately or queue ciphertext
    R->>R: Authenticate, decrypt, validate, persist
    R-->>S: Delivery acknowledgement
    S-->>C: Delivered receipt
    R-->>S: Read/play receipt when policy and action permit
    S-->>C: Read/play state
```

### Established behavior

- The sender encrypts before server routing.
- A fresh derived message key protects each message.
- The routing service can deliver immediately or retain undelivered ciphertext temporarily.
- Distinct local/server/delivery/read/play states are presented to users.
- Delivered personal messages are not ordinarily retained indefinitely by the routing service.
- Recipients decrypt and persist locally.
- Lost and out-of-order messages can be handled using ratchet message counters and bounded skipped-key storage.

### Required but not proven implementation details

The user-visible behavior strongly implies:

- stable client-generated message identifiers;
- a durable local outbox;
- idempotent server acceptance or duplicate suppression;
- retry with backoff across reconnects;
- per-chat ordering logic that tolerates network reordering;
- acknowledgement reconciliation after application restart.

These are **inferences**. Exact identifiers, retry timers, queue schemas, ordering windows, and acknowledgement frames were not recovered.

## 6. Receiving a message

The recipient does not need to be online when the sender transmits.

1. The server associates ciphertext with recipient account/device routing records.
2. If a device has a live persistent connection, the service pushes the ciphertext.
3. Otherwise, ciphertext remains in a temporary delivery queue and a platform push notification may wake the client.
4. The client authenticates the envelope, selects or establishes the matching device session, derives the message key, and decrypts locally.
5. Successful processing updates the local database and emits a delivery acknowledgement.
6. UI visibility or playback may emit a later read/play receipt, subject to privacy settings and chat type.
7. The sender reconciles those receipt events with the locally pending message.

The installed Mac bundle's remote-notification, fetch, processing, and database-maintenance declarations in E1 are consistent with this lifecycle, but do not prove individual protocol frames.

## 7. Multi-device messaging

**Observed — vendor documentation:** each device has its own identity and pairwise encrypted sessions. Sending a one-to-one message uses client fan-out: the sender encrypts and transmits a copy for each recipient device and the sender's other devices. [Meta multi-device architecture](https://engineering.fb.com/2021/07/14/security/whatsapp-multi-device/)

```mermaid
flowchart LR
    S[Sender device A] -->|pairwise ciphertext 1| R1[Recipient phone]
    S -->|pairwise ciphertext 2| R2[Recipient desktop]
    S -->|pairwise ciphertext 3| S2[Sender companion device]
```

When a companion is linked, the primary device creates an encrypted recent-history bundle and sends its key through an E2EE channel. The companion decrypts, stores the history locally, and deletes the transfer key. Subsequent application-state changes are synchronized using changing keys known only to the user's devices.

Device-list changes therefore affect encryption fan-out. A server that supplied a stale or malicious device list would be security-sensitive; WhatsApp's device verification and key-transparency mechanisms reduce this risk.

## 8. Media and document messages

Large media is not embedded in the ordinary chat stanza.

```mermaid
sequenceDiagram
    participant A as Sender device
    participant O as Blob storage / edge
    participant S as Message router
    participant B as Recipient device

    A->>A: Encode/compress media
    A->>A: Generate attachment keys and encrypt bytes
    A->>O: Upload encrypted blob
    O-->>A: Blob pointer
    A->>S: E2EE descriptor: pointer, keys, hash/MAC metadata
    S-->>B: Deliver small encrypted descriptor
    B->>O: Download ciphertext independently
    B->>B: Verify integrity and decrypt locally
```

**Observed — vendor documentation:** the sender encrypts attachments locally, uploads ciphertext, and sends the recipient a normal E2EE message containing the blob pointer and integrity/key material. The recipient downloads, verifies, and decrypts locally. [WhatsApp Encryption Overview](https://www.whatsapp.com/security/WhatsApp-Security-Whitepaper.pdf)

**Derived consequences:**

- chat delivery can complete before a large download;
- the sender need not remain online while the recipient downloads;
- storage and CDN systems can replicate opaque ciphertext;
- auto-download policy can differ by network type;
- encryption overhead is small compared with the compressed media payload;
- conventional plaintext deduplication and server-side content processing are constrained.

Exact current chunk sizes, resume protocol, CDN vendors, retry timers, transcoding profiles, cache TTLs, and garbage-collection rules remain unknown.

## 9. Group cryptography and distribution

Pairwise client fan-out would require encrypting the full content separately for every member device. WhatsApp instead documents the scalable Signal Sender Key scheme for groups.

### Group session setup

1. Each sending participant creates a random chain key and a signing-key pair.
2. The sender packages the chain key and signing public key as a Sender Key distribution message.
3. That distribution message is individually encrypted to member devices using existing pairwise sessions.
4. Each recipient stores the sender-specific group state.

### Sending a group message

```mermaid
sequenceDiagram
    participant A as Group sender
    participant S as WhatsApp server
    participant B as Member device B
    participant C as Member device C

    A->>A: Advance sender chain and derive message key
    A->>A: Encrypt once and sign ciphertext
    A->>S: One group ciphertext + routing metadata
    S-->>B: Server-side fan-out
    S-->>C: Server-side fan-out
    B->>B: Verify signature and decrypt with sender state
    C->>C: Verify signature and decrypt with sender state
```

**Observed — vendor documentation:** WhatsApp continues to use Sender Keys for group messaging under multi-device operation. [Meta multi-device architecture](https://engineering.fb.com/2021/07/14/security/whatsapp-multi-device/)

**Derived:** the server must know the group routing membership and recipient devices to perform fan-out, while the content remains encrypted. WhatsApp explicitly states that it knows which phone numbers belong to a group and may know group name, description, and image, although it cannot read ordinary personal group-message content. [WhatsApp privacy questions](https://www.whatsapp.com/privacyquestions)

### Membership changes and keys

Group membership and cryptographic group state are related but distinct:

- adding a participant changes the server-side membership roster;
- the new participant needs Sender Key state for future messages;
- removing a participant requires remaining senders to stop using group state available to that participant;
- companion-device additions/removals similarly change device fan-out;
- history explicitly shared with a newly added member is a separate encrypted history-transfer operation, not proof that the new member possessed prior live Sender Keys.

The exact current WhatsApp Sender Key rotation trigger, epoch identifier, retransmission behavior, and recovery rules were not recovered in this pass.

## 10. Group administration model

Current WhatsApp behavior exposes a server-enforced authorization model around a group roster.

### Core entities

```mermaid
erDiagram
    USER ||--o{ DEVICE : owns
    GROUP ||--o{ MEMBERSHIP : contains
    USER ||--o{ MEMBERSHIP : participates
    GROUP ||--o{ INVITE : issues
    USER ||--o{ JOIN_REQUEST : submits
    GROUP ||--o{ MESSAGE : routes

    GROUP {
      string group_id
      string name
      string description
      string image_ref
      json permissions
      string membership_epoch
    }
    MEMBERSHIP {
      string group_id
      string user_id
      string role
      string state
      datetime joined_at
    }
    INVITE {
      string token
      string state
      datetime expires_at
    }
```

The fields illustrate a reconstruction model, not WhatsApp's recovered database schema.

### Documented permissions

Admins can control whether members may:

- edit the group name, image, and description;
- send new messages;
- add other members;
- create or share invite links;
- send recent message history when adding someone;
- approve join requests;
- promote or remove administrators.

If the only administrator leaves, WhatsApp documents that another member is selected as the replacement administrator. [WhatsApp group permissions](https://faq.whatsapp.com/526742385997912/)

### Reconstructed membership state machine

```mermaid
stateDiagram-v2
    [*] --> Invited
    [*] --> Requested: join link with approval enabled
    Invited --> Active: accepted / directly added
    Requested --> Active: admin approves
    Requested --> Rejected: admin rejects
    Active --> Admin: promoted
    Admin --> Active: demoted
    Active --> Left: member leaves
    Active --> Removed: admin removes
    Admin --> Left: admin leaves
    Admin --> Removed: eligible admin removes
    Left --> [*]
    Removed --> [*]
    Rejected --> [*]
```

### Likely server transaction for a membership change

1. Authenticate the actor and device.
2. Load the group and current membership version.
3. Authorize the action using group permissions and actor role.
4. Apply the roster mutation atomically and advance a membership version/epoch.
5. Invalidate or update invite/join-request state as required.
6. Emit a group system event to active member devices.
7. Trigger device-list and group-key reconciliation.
8. Retry delivery to offline devices and converge state through versioned sync.

Steps 1–8 are an **architectural inference**, not a recovered WhatsApp server implementation. Atomic authorization, versioning, and replay protection are necessary to avoid conflicting promotions, stale removals, reused invites, and inconsistent encryption membership.

## 11. Low-bandwidth and intermittent-network behavior

The main bandwidth savings come from architecture rather than cryptography:

- compact control payloads;
- one persistent connection instead of a fresh connection per message;
- asynchronous store-and-forward delivery;
- separate small descriptors and large media blobs;
- local outboxes and delayed retry;
- Sender Keys, which encrypt group content once rather than once per member;
- media encoding/compression and user-controlled download quality;
- independent acknowledgements, allowing only missing work to be retried.

Encryption adds a key header, authentication material, and padding, but text messages remain tiny. A large media file still consumes roughly its encoded ciphertext size and may not be practical on 2G.

## 12. Trust boundaries and privacy limitations

### Protected from WhatsApp under ordinary personal E2EE

- personal one-to-one message content;
- personal group-message content;
- attachment plaintext and attachment keys carried inside E2EE envelopes;
- multi-device synchronized application state described as E2EE.

### Necessarily visible or inferable to the service

- accounts and registered devices;
- connection IP and timing;
- message routing source/destination;
- group membership phone numbers;
- some group metadata such as name, description, and image;
- ciphertext size and delivery status;
- abuse signals and content voluntarily submitted through user reports.

Business messaging, Meta AI, Channels, interoperability boundaries, reports, and backup configurations can have different trust models and are outside the ordinary personal-chat conclusion.

## 13. Finding ledger

| ID | Conclusion | Evidence | Confidence | Status |
| --- | --- | --- | --- | --- |
| F1 | Installed target is WhatsApp `26.46.72` and declares messaging, VoIP, media, background fetch, notification, database-maintenance, and group-scam-processing capabilities | E1 | Observed | Answered |
| F2 | Personal message content is encrypted on endpoints using Signal-derived sessions | Signal and Meta documentation | Observed | Answered |
| F3 | Initial messages can be sent while a recipient is offline using prekeys | X3DH | Observed | Answered |
| F4 | Message keys advance through ratchets and tolerate bounded out-of-order delivery | Double Ratchet | Observed | Answered |
| F5 | Server routing and temporary queues are separate from endpoint decryption | Meta/WhatsApp documentation | Observed/derived | Answered |
| F6 | Multi-device one-to-one delivery uses per-device client fan-out | Meta multi-device architecture | Observed | Answered |
| F7 | Group content uses Sender Keys and server fan-out | Meta multi-device architecture | Observed | Answered |
| F8 | WhatsApp knows group routing membership and selected group metadata | WhatsApp privacy documentation | Observed | Answered |
| F9 | Group permissions cover metadata edits, sending, adding, invites, approval, history sharing, and administrator roles | WhatsApp Help Center | Observed | Answered |
| F10 | Large media uses a separately uploaded encrypted blob plus a small E2EE descriptor | WhatsApp encryption overview | Observed | Answered |
| F11 | Exact retry timers, wire frames, queue schema, CDN protocol, and group epoch implementation | No native/runtime evidence | Unknown | Unresolved |
| F12 | Exact current native call graph implementing send, receive, group mutation, and key rotation | Native provider unavailable | Unknown | Unresolved |

## 14. What is required for a deeper pass

To move the unresolved items from inference to evidence:

1. Configure a supported native provider for the installed macOS build, then analyze exact send/receive and group-action entry points.
2. Supply a legally obtained Android APK and configure JADX for class/method/reference inspection.
3. Capture a sanitized test-account session with no real contacts or personal content, recording only declared actions and allowed origins.
4. Compare controlled scenarios: offline send, reconnect, duplicate retry, group add/remove, admin promotion, invite revocation, media interruption, and companion-device addition.
5. Record exact artifact hashes, app versions, Evidence IDs, packet/capture completeness, and every excluded origin.

Until those steps occur, this report must not be described as complete source-code or live-protocol recovery.

## 15. Primary references

- [WhatsApp Encryption Overview](https://www.whatsapp.com/security/WhatsApp-Security-Whitepaper.pdf)
- [Meta: WhatsApp multi-device architecture](https://engineering.fb.com/2021/07/14/security/whatsapp-multi-device/)
- [Meta: WhatsApp interoperability and transport architecture](https://engineering.fb.com/2024/03/06/security/whatsapp-messenger-messaging-interoperability-eu/)
- [Meta: WhatsApp key transparency](https://engineering.fb.com/2023/04/13/security/whatsapp-key-transparency/)
- [WhatsApp privacy questions](https://www.whatsapp.com/privacyquestions)
- [WhatsApp group permissions](https://faq.whatsapp.com/526742385997912/)
- [Signal X3DH specification](https://signal.org/docs/specifications/x3dh/)
- [Signal Double Ratchet specification](https://signal.org/docs/specifications/doubleratchet/)
