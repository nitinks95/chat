defmodule ChatWeb.Plugs.ProtobufParser do
  @moduledoc """
  Plug.Parsers implementation that reads raw binary Protobuf request bodies
  (`application/x-protobuf` or `application/protobuf`) without logging payload bytes.
  """

  @behaviour Plug.Parsers

  @impl true
  def init(opts), do: opts

  @impl true
  def parse(conn, "application", subtype, _headers, opts)
      when subtype in ["x-protobuf", "protobuf"] do
    case Plug.Conn.read_body(conn, opts) do
      {:ok, body, conn} ->
        {:ok, %{"_protobuf" => body}, conn}

      {:more, _partial, conn} ->
        {:error, :too_large, conn}

      {:error, reason} ->
        raise Plug.Parsers.ParseError, exception: reason
    end
  end

  def parse(conn, _type, _subtype, _headers, _opts), do: {:next, conn}
end
