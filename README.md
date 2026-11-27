# End-to-End Encrypted (E2EE) Chat System

[![Backend: Elixir/Phoenix](https://img.shields.io/badge/Backend-Elixir%20%7C%20Phoenix%201.7-4e2a8e.svg)](services/backend)
[![Client: Flutter/Dart](https://img.shields.io/badge/Client-Flutter%20%7C%20Dart-02569B.svg)](clients/mobile)
[![Protocol: Protobuf 3](https://img.shields.io/badge/Wire%20Protocol-Protobuf%203-blue.svg)](contracts/chat_protocol.proto)
[![Crypto: Signal Protocol](https://img.shields.io/badge/Cryptography-X3DH%20%2B%20Double%20Ratchet%20%2B%20Sender%20Keys-success.svg)](clients/mobile/lib/core/crypto)
[![Tests: 100% Passing](https://img.shields.io/badge/Tests-100%25%20Passing-brightgreen.svg)](tests/integration)
[![Port Block: 3100-3199](https://img.shields.io/badge/Port-3100--3199-orange.svg)](services/backend/config)
[![License: All Rights Reserved](https://img.shields.io/badge/License-All%20Rights%20Reserved-red.svg)](LICENSE)

A production-grade, privacy-first messaging architecture engineered from reverse-engineering research on modern secure messengers. It delivers asynchronous 1:1 and group messaging with cryptographic zero-knowledge guarantees: the server is an untrusted router that never possesses decryption keys, never inspects message content, and enforces strict metadata-only operations.

---

## Architecture Overview

```
                      +---------------------------------------+
                      |       Phoenix WebSocket Gateway       |
                      |   (Untrusted Router - Ports 3100-3199) |
                      +-------------------+-------------------+
                                          |
                     +--------------------+--------------------+
                     |                                         |
            [1:1 Double Ratchet]                    [Group Fan-Out & Store]
                     |                                         |
                     v                                         v
       +----------------------------+            +----------------------------+
       |   Prekey Directory (X3DH)  |            |   Store-and-Forward Queue  |
       |  - Ed25519 Identity Keys   |            |  - Offline message holding |
       |  - Atomic One-Time Prekeys |            |  - Per-recipient isolation |
       |  - Signed Prekeys + Sigs   |            |  - Compound receipt ACKs   |
       +----------------------------+            +----------------------------+
                     ^                                         ^
                     |          (Encrypted Wire Envelopes)     |
                     +--------------------+--------------------+
                                          |
                      +-------------------+-------------------+
                      |      Flutter Mobile Client (Cross-Plat)|
                      |  - Drift SQLite Local Persistence      |
                      |  - Signal Engine (X3DH, Double Ratchet)|
                      |  - Signal Sender Keys (Lazy Rotation)  |
                      |  - 60-Digit Safety Numbers (TOFU)      |
                      +---------------------------------------+
```

### Core Cryptographic Primitives
- **1:1 Pairwise Messaging:** Extended Triple Diffie-Hellman (**X3DH**) for asynchronous key agreement with Curve25519/Ed25519 birational mappings, coupled with the **Double Ratchet** algorithm (DH ratchet + symmetric KDF ratchets) providing Forward Secrecy and Post-Compromise Security.
- **Group Messaging:** **Signal Sender Keys** with pairwise 1:1 encrypted Sender Key Distribution Messages (**SKDM**).
- **Lazy Key Rotation:** When a group member is evicted, the admin bumps the group epoch. The sender lazily rotates their Sender Key on their *next outbound message*, distributing new chain keys strictly to the remaining active roster—preventing mobile network $O(N^2)$ broadcast storms.
- **Identity Verification & Safety Numbers:** 60-digit symmetric fingerprints (12 groups of 5 digits) computed via 5,200 iterations of SHA-512 over sorted identity keys, backed by Trust-On-First-Use (**TOFU**) identity pinning and key-change alerts.
- **Strict Transport Encapsulation:** Protobuf schemas reserve wire fields so raw group keys can never travel unencrypted across the wire.

---

## Technical Highlights

| Component | Stack | Key Responsibilities |
| :--- | :--- | :--- |
| **Backend Engine** | **Elixir 1.15+ / Phoenix 1.7 / BEAM** | Untrusted WebSocket gateway, prekey directory with atomic SQLite OPK popping, offline store-and-forward queuing, group roster epoch management, and concurrent async fan-out. |
| **Mobile Client** | **Flutter 3.x / Dart / Drift SQLite** | Reactive local SQLite persistence, pure-Dart cryptographic engine, outbox state machine with backoff retries, delivery and read receipt state transitions. |
| **Wire Contracts** | **Protocol Buffers v3 (`protox` & `protobuf`)** | Schema-driven envelope wire protocol, binary Phoenix v2 framing, end-to-end receipt acknowledgments. |
| **Integration Suite** | **ExUnit / Bash / Dart Test** | Multi-client headless simulation (Alice, Bob, Charlie) exercising offline queuing, receipt cascades (`SENT` $\rightarrow$ `DELIVERED` $\rightarrow$ `READ`), eviction isolation, and `:debug` log leak checks. |

---

## Security & Privacy Model

1. **Untrusted Server Boundary:** The backend never receives, stores, or logs message plaintext or private key material.
2. **Zero-Content Log Audit:** Server logs at `:debug` level are verified via automated integration tests to ensure zero plaintext, ciphertext, or key leakage.
3. **OPK Exhaustion Protection:** Immediate-mode SQLite transactions guarantee atomic single-use one-time prekey consumption under high concurrency.
4. **Replay & Session-Reset Defenses:** The cryptographic engine enforces a bounded FIFO cache of seen handshake ephemeral keys, preventing prekey replay attacks even when one-time prekeys are exhausted.
5. **Port Isolation:** Strictly bound to assigned port block `3100–3199` (`3100` dev, `3102` test).

---

## Project Structure

```
.
├── clients/mobile/             # Flutter cross-platform mobile client
│   ├── lib/
│   │   ├── core/
│   │   │   ├── crypto/         # SignalEngine, X3DH, Double Ratchet, storage adapters
│   │   │   ├── database/       # Drift SQLite database, DAOs, schema tables
│   │   │   ├── network/        # Phoenix WebSocket binary client, protobuf models
│   │   │   └── sync/           # Offline outbox worker, exponential backoff
│   │   └── features/
│   │       ├── chat/           # 1:1 messaging repository, receipt state machine
│   │       ├── contacts/       # Safety numbers, 5200-round SHA-512, TOFU pinning
│   │       └── groups/         # Sender Keys, lazy rotation, GroupRepository
│   └── test/                   # 43 unit and integration tests (100% passing)
├── services/backend/           # Elixir / Phoenix backend
│   ├── config/                 # Dev, test, and runtime port configs (3100-3199)
│   ├── lib/
│   │   ├── chat/               # CryptoKeys prekey store, Messages Queue, Groups roster
│   │   └── chat_web/           # UserSocket, ChatChannel (v2 binary), KeysController
│   └── test/                   # 31 unit, channel, and concurrency tests (100% passing)
├── contracts/                  # chat_protocol.proto wire definitions & compile scripts
├── tests/integration/          # Multi-client headless E2E simulation suite
│   ├── e2e_messaging_test.exs  # 3-client live simulation & log verification
│   └── run_e2e_suite.sh        # Automated full-system verification runner
└── docs/                       # Architectural design doc & reverse-engineering research
```

---

## Getting Started

### Prerequisites
- **Elixir** 1.15+ & Erlang/OTP 26+
- **Flutter** 3.19+ & Dart 3.3+
- **Protobuf Compiler** (`protoc`) 3.x+
- **Python** 3.10+ (for protocol validation scripts)

---

### Backend Setup (`services/backend`)

```bash
cd services/backend

# Fetch dependencies and setup local database
mix setup

# Run test suite (Port 3102)
MIX_ENV=test mix test

# Start server locally (Port 3100)
mix phx.server
```

---

### Mobile Client Setup (`clients/mobile`)

```bash
cd clients/mobile

# Get Flutter dependencies
flutter pub get

# Generate Drift SQLite database code
dart run build_runner build --delete-conflicting-outputs

# Run code analysis
flutter analyze

# Run unit tests
flutter test
```

---

### Running the End-to-End Integration Suite

To execute the full headless multi-client simulation against a live backend instance:

```bash
bash tests/integration/run_e2e_suite.sh
```

**Verification Steps Executed:**
1. Spins up simulated clients (**Alice**, **Bob**, **Charlie**) over live WebSockets.
2. Registers Ed25519 Identity Keys, Signed Prekeys, and One-Time Prekey pools.
3. Sends 1:1 Double Ratchet messages to Bob while offline $\rightarrow$ verifies store-and-forward queue buffering.
4. Reconnects Bob $\rightarrow$ verifies immediate delivery, ratchet decryption, and receipt cascade (`DELIVERED` $\rightarrow$ `READ`).
5. Establishes group $\rightarrow$ distributes Sender Keys $\rightarrow$ verifies concurrent fan-out.
6. Evicts Charlie $\rightarrow$ verifies lazy key rotation on Alice's next send and confirms Charlie cannot decrypt subsequent messages.
7. Scans server logs at `:debug` level to confirm zero plaintext, ciphertext, or key material is leaked.

---

## Research & Documentation

- [Architecture & Cryptographic Specification](docs/superpowers/specs/2026-11-26-e2ee-chat-architecture-design.md)
- [WhatsApp Protocol Reverse-Engineering Analysis](docs/REVERSE_ENG.md)
- [Protocol Buffer Wire Definitions](contracts/chat_protocol.proto)

---

## License

Copyright © 2026 nitinks95. All rights reserved.

This software and associated documentation files are the proprietary property of nitinks95. Unauthorized copying, distribution, modification, reverse engineering, or commercial use is strictly prohibited. See [LICENSE](LICENSE) for details.
