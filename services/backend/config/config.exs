import Config

config :chat,
  ecto_repos: [Chat.Repo]

config :chat, ChatWeb.Endpoint,
  url: [host: "localhost"],
  http: [ip: {127, 0, 0, 1}, port: 3100],
  adapter: Phoenix.Endpoint.Cowboy2Adapter,
  render_errors: [formats: [json: ChatWeb.ErrorJSON], layout: false],
  pubsub_server: Chat.PubSub

config :phoenix, :json_library, Jason

config :phoenix, :filter_parameters, [
  "identity_key",
  "signed_prekey",
  "signed_prekey_sig",
  "one_time_prekeys",
  "public_key",
  "ciphertext",
  "_protobuf",
  "payload",
  "payload_b64",
  "token"
]

config :mime, :types, %{
  "application/x-protobuf" => ["protobuf"],
  "application/protobuf" => ["protobuf"]
}

config :mime, :extensions, %{
  "protobuf" => "application/x-protobuf"
}

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [
    :request_id,
    :user_id,
    :device_id,
    :opk_count,
    :remaining_opk_count,
    :msg_id,
    :from,
    :to,
    :type,
    :status,
    :group_id,
    :epoch,
    :sender_id,
    :recipient_count
  ]

import_config "#{config_env()}.exs"
