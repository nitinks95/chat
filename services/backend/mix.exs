defmodule Chat.MixProject do
  use Mix.Project

  def project do
    [
      app: :chat,
      version: "0.1.0",
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps()
    ]
  end

  def application do
    [
      mod: {Chat.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:phoenix, "~> 1.7.14"},
      {:phoenix_template, "~> 1.0.4", override: true},
      {:ecto_sql, "~> 3.11"},
      {:ecto_sqlite3, "~> 0.17.0"},
      {:exqlite, "~> 0.27.0", override: true},
      {:jason, "~> 1.4"},
      {:plug_cowboy, "~> 2.7"},
      {:cowboy, "~> 2.12.0", override: true},
      {:cowlib, "~> 2.13.0", override: true},
      {:ranch, "~> 2.1.0", override: true},
      {:protox, "~> 1.7"}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
    ]
  end
end
