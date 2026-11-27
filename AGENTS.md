# Chat Domain Instructions

- Port block: `3100–3199` (`3100` backend HTTP/WebSocket in dev, `3102` in test).
- Scope: asynchronous messaging, delivery state, groups, presence, attachments, offline queues, and end-to-end encryption experiments.
- Keep message content and key material out of logs and traces.
- Define protocol contracts and threat boundaries before implementation.
- Backend stack: Elixir 1.15+ / Phoenix 1.7 / Cowboy / Ecto SQLite3 / Protox (consuming `shared/contracts/chat_protocol.proto`).

## Backend Commands (`chat/services/backend`)

- Setup & migrate: `mix setup` (or `mix deps.get && mix ecto.create && mix ecto.migrate`)
- Build / compile: `mix compile`
- Run dev server (port `3100`): `mix phx.server`
- Run tests: `mix test`
- Teardown / reset local DB: `mix ecto.drop`

## Mobile Client Commands (`chat/clients/mobile`)

- Fetch dependencies: `flutter pub get`
- Generate Drift code: `dart run build_runner build --delete-conflicting-outputs`
- Analyze: `flutter analyze`
- Run tests: `flutter test`
