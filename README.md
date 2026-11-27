# Chat Domain

End-to-end encrypted messaging, group communications, presence, outbox sync, and offline store-and-forward queuing.

## Architecture

- **Backend (`services/backend`):** Elixir 1.15+ / Phoenix 1.7 WebSocket gateway and store-and-forward queue on port block `3100–3199` (`3100` dev, `3102` test).
- **Mobile (`clients/mobile`):** Flutter 3.x / Dart cross-platform client with Drift SQLite persistence, pure-Dart Signal Protocol cryptographic engine, and outbox state machine.
- **Protocol Contracts (`../../shared/contracts/`):** Protobuf v3 binary definitions (`chat_protocol.proto`) consumed via `protox` (Elixir) and `protobuf` (Dart).

## Documentation

- [System Architecture & Cryptographic Design Specification](docs/superpowers/specs/2026-11-26-e2ee-chat-architecture-design.md)
- [WhatsApp Protocol Reverse-Engineering Analysis](docs/REVERSE_ENG.md)
- [Implementation Plan](docs/superpowers/plans/2026-11-26-e2ee-chat-implementation.md)

## Commands

### Backend Service
```bash
cd services/backend
mix setup
MIX_ENV=test mix test
mix phx.server
```

### Mobile Client
```bash
cd clients/mobile
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

### End-to-End Simulation
```bash
bash tests/integration/run_e2e_suite.sh
```
