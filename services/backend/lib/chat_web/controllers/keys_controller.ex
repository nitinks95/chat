defmodule ChatWeb.KeysController do
  @moduledoc """
  HTTP REST endpoints for public prekey bundle registration and atomic OPK retrieval.
  Supports both JSON (base64-encoded keys) and binary Protobuf (`application/x-protobuf`).
  """

  use ChatWeb, :controller

  alias Chat.CryptoKeys
  alias Chat.Protocol.V1.Envelope
  alias Chat.Protocol.V1.PrekeyBundle, as: ProtoPrekeyBundle

  @doc """
  POST /api/v1/keys/register
  """
  def register(conn, %{"_protobuf" => binary_body} = params) when is_binary(binary_body) do
    with {:ok, user_id, device_id, proto_bundle} <-
           decode_proto_register(conn, params, binary_body),
         {:ok, bundle} <- CryptoKeys.register_prekey_bundle(user_id, device_id, proto_bundle) do
      conn
      |> put_status(:created)
      |> json(%{
        status: "registered",
        user_id: bundle.user_id,
        device_id: bundle.device_id,
        opk_count: bundle.opk_count
      })
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "validation_failed", details: format_changeset_errors(changeset)})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: to_string(reason)})
    end
  end

  def register(conn, params) do
    with {:ok, user_id, device_id, bundle_params} <- decode_json_register(params),
         {:ok, bundle} <- CryptoKeys.register_prekey_bundle(user_id, device_id, bundle_params) do
      conn
      |> put_status(:created)
      |> json(%{
        status: "registered",
        user_id: bundle.user_id,
        device_id: bundle.device_id,
        opk_count: bundle.opk_count
      })
    else
      {:error, {:invalid_base64, field}} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "invalid_base64", field: to_string(field)})

      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "validation_failed", details: format_changeset_errors(changeset)})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: to_string(reason)})
    end
  end

  @doc """
  GET /api/v1/keys/:user_id
  """
  def show(conn, %{"user_id" => user_id} = params) do
    result =
      case Map.get(params, "device_id") do
        device_id when is_binary(device_id) and device_id != "" ->
          CryptoKeys.fetch_prekey_bundle(user_id, device_id)

        _ ->
          CryptoKeys.fetch_prekey_bundle(user_id)
      end

    case result do
      {:ok, bundle} ->
        if protobuf_response?(conn, params) do
          encoded =
            bundle
            |> CryptoKeys.to_proto_bundle()
            |> Protox.encode!()
            |> IO.iodata_to_binary()

          conn
          |> put_resp_content_type("application/x-protobuf", nil)
          |> put_resp_header("x-user-id", bundle.user_id)
          |> put_resp_header("x-device-id", bundle.device_id)
          |> put_resp_header(
            "x-remaining-opk-count",
            Integer.to_string(bundle.remaining_opk_count)
          )
          |> send_resp(:ok, encoded)
        else
          json(conn, %{
            user_id: bundle.user_id,
            device_id: bundle.device_id,
            identity_key: Base.encode64(bundle.identity_key),
            signed_prekey: Base.encode64(bundle.signed_prekey),
            signed_prekey_sig: Base.encode64(bundle.signed_prekey_sig),
            consumed_opk: encode_opk(bundle.consumed_opk),
            remaining_opk_count: bundle.remaining_opk_count
          })
        end

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "prekey_bundle_not_found"})
    end
  end

  defp protobuf_response?(conn, params) do
    Map.get(params, "format") == "protobuf" or get_format(conn) == "protobuf"
  end

  defp decode_proto_register(conn, params, binary_body) do
    header_user = List.first(get_req_header(conn, "x-user-id")) || Map.get(params, "user_id")

    header_device =
      List.first(get_req_header(conn, "x-device-id")) || Map.get(params, "device_id")

    case Protox.decode(binary_body, Envelope) do
      {:ok, %Envelope{payload: {:prekey_bundle, %ProtoPrekeyBundle{} = bundle}} = env} ->
        user_id = non_empty(header_user) || non_empty(env.destination_id)
        device_id = non_empty(header_device) || non_empty(env.source_device_id)
        require_user_and_device(user_id, device_id, bundle)

      {:ok, %Envelope{payload: {other, _}}} when other != :prekey_bundle ->
        {:error, :invalid_prekey_bundle}

      _ ->
        case Protox.decode(binary_body, ProtoPrekeyBundle) do
          {:ok, %ProtoPrekeyBundle{} = bundle} ->
            require_user_and_device(non_empty(header_user), non_empty(header_device), bundle)

          {:error, _} ->
            {:error, :invalid_protobuf}
        end
    end
  end

  defp require_user_and_device(user_id, device_id, bundle) do
    cond do
      is_nil(user_id) -> {:error, :missing_user_id}
      is_nil(device_id) -> {:error, :missing_device_id}
      true -> {:ok, user_id, device_id, bundle}
    end
  end

  defp decode_json_register(params) do
    with {:ok, user_id} <- require_string(params, "user_id"),
         {:ok, device_id} <- require_string(params, "device_id"),
         {:ok, identity_key} <- decode_b64_field(params, "identity_key"),
         {:ok, signed_prekey} <- decode_b64_field(params, "signed_prekey"),
         {:ok, signed_prekey_sig} <- decode_b64_field(params, "signed_prekey_sig"),
         {:ok, one_time_prekeys} <- decode_json_opks(Map.get(params, "one_time_prekeys", [])) do
      {:ok, user_id, device_id,
       %{
         identity_key: identity_key,
         signed_prekey: signed_prekey,
         signed_prekey_sig: signed_prekey_sig,
         one_time_prekeys: one_time_prekeys
       }}
    end
  end

  defp require_string(params, key) do
    case Map.get(params, key) do
      val when is_binary(val) and val != "" -> {:ok, val}
      _ -> {:error, :"missing_#{key}"}
    end
  end

  defp decode_b64_field(params, key) do
    case Map.get(params, key) do
      val when is_binary(val) and val != "" ->
        case Base.decode64(val) do
          {:ok, bin} -> {:ok, bin}
          :error -> {:error, {:invalid_base64, key}}
        end

      _ ->
        {:error, :"missing_#{key}"}
    end
  end

  defp decode_json_opks(opks) when is_list(opks) do
    Enum.reduce_while(opks, {:ok, []}, fn opk, {:ok, acc} ->
      with true <- is_map(opk),
           key_id when is_integer(key_id) <- Map.get(opk, "key_id"),
           pub_b64 when is_binary(pub_b64) <- Map.get(opk, "public_key"),
           {:ok, pub_bin} <- Base.decode64(pub_b64) do
        {:cont, {:ok, [%{key_id: key_id, public_key: pub_bin} | acc]}}
      else
        :error -> {:halt, {:error, {:invalid_base64, "one_time_prekeys.public_key"}}}
        _ -> {:halt, {:error, :invalid_one_time_prekeys}}
      end
    end)
    |> case do
      {:ok, list} -> {:ok, Enum.reverse(list)}
      err -> err
    end
  end

  defp decode_json_opks(_), do: {:error, :invalid_one_time_prekeys}

  defp encode_opk(nil), do: nil

  defp encode_opk(%{key_id: key_id, public_key: public_key}) do
    %{key_id: key_id, public_key: Base.encode64(public_key)}
  end

  defp non_empty(val) when is_binary(val) do
    trimmed = String.trim(val)
    if trimmed == "", do: nil, else: trimmed
  end

  defp non_empty(_), do: nil

  defp format_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
