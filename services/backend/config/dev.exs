import Config

config :chat, Chat.Repo,
  database: Path.expand("../priv/repo/chat_dev.db", __DIR__),
  pool_size: 5,
  busy_timeout: 5000,
  journal_mode: :wal,
  default_transaction_mode: :immediate

config :chat, ChatWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 3100],
  secret_key_base:
    "dev_only_non_secret_placeholder_key_base_for_local_e2ee_chat_poc_3100_minimum_64_bytes",
  debug_errors: true,
  code_reloader: false,
  check_origin: false,
  watchers: []
