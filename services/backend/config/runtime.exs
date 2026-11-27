import Config

if port_env = System.get_env("PORT") do
  port = String.to_integer(port_env)

  if port < 3100 or port > 3199 do
    raise ArgumentError, "PORT must be within chat domain block 3100..3199, got: #{port}"
  end

  config :chat, ChatWeb.Endpoint, http: [ip: {0, 0, 0, 0}, port: port]
end

if db_path = System.get_env("DATABASE_PATH") do
  config :chat, Chat.Repo, database: db_path
end

if config_env() == :prod do
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  config :chat, ChatWeb.Endpoint,
    secret_key_base: secret_key_base,
    server: true
end
