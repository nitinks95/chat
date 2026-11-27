import Config

config :chat,
  ecto_repos: [Chat.Repo]

config :chat, ChatWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Phoenix.Endpoint.Cowboy2Adapter,
  render_errors: [formats: [json: ChatWeb.ErrorJSON], layout: false],
  pubsub_server: Chat.PubSub

config :phoenix, :json_library, Jason

config :mime, :types, %{
  "application/x-protobuf" => ["protobuf"],
  "application/protobuf" => ["protobuf"]
}

config :mime, :extensions, %{
  "protobuf" => "application/x-protobuf"
}

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :user_id, :device_id, :opk_count, :remaining_opk_count]

import_config "#{config_env()}.exs"
