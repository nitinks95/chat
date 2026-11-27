defmodule ChatWeb.Router do
  use ChatWeb, :router

  pipeline :api do
    plug :accepts, ["json", "protobuf"]
  end

  get "/health", ChatWeb.HealthController, :index

  scope "/api/v1", ChatWeb do
    pipe_through :api

    post "/keys/register", KeysController, :register
    get "/keys/:user_id", KeysController, :show
  end
end
