import Config

config :chat, Chat.Repo,
  database:
    Path.expand("../priv/repo/chat_test#{System.get_env("MIX_TEST_PARTITION")}.db", __DIR__),
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 1,
  busy_timeout: 5000

config :chat, ChatWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 3102],
  secret_key_base:
    "test_only_non_secret_placeholder_key_base_for_local_e2ee_chat_poc_3102_minimum_64_bytes",
  server: false

config :logger, level: :warning
